import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../shared/services/history_service.dart';
import '../groq/groq_asr.dart';
import '../history/history_provider.dart';
import '../models/transcription.dart';
import '../models/voice_models.dart';
import '../polish/byok.dart';
import 'audio_service.dart';

const androidDictation = MethodChannel('voicepolish/android');

enum _Phase { idle, starting, listening, transcribing, polishing }

class DictationScreen extends ConsumerStatefulWidget {
  const DictationScreen({super.key, this.overlay = false});

  final bool overlay;

  @override
  ConsumerState<DictationScreen> createState() => _DictationScreenState();
}

class _DictationScreenState extends ConsumerState<DictationScreen>
    with WidgetsBindingObserver {
  final _audio = AudioService();
  _Phase _phase = _Phase.idle;
  VoiceModel _model = VoiceModel.parakeet;
  GroqConfig? _groq;
  String? _modelPath, _status, _original, _transcript;
  bool _showOriginal = false;
  bool _closing = false;
  int _remaining = clipLimitSeconds;
  Timer? _timer;
  Future<void>? _operation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.overlay) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _run(_start);
      });
    }
  }

  void _run(Future<void> Function() operation) {
    _operation = operation();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _closing = true;
    _timer?.cancel();
    unawaited(_disposeAudio());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused || _phase != _Phase.listening) return;
    if (widget.overlay) {
      unawaited(_close());
    } else {
      _run(_cancelRecording);
    }
  }

  Future<void> _cancelRecording() async {
    _timer?.cancel();
    setState(() => _phase = _Phase.transcribing);
    try {
      await _audio.cancel();
      await _audio.removeRecording();
    } catch (_) {
      // Continue to reset the UI if Android ended the recording first.
    } finally {
      _finishWithStatus(
        'Recording stopped when VoicePolish went into the background.',
      );
    }
  }

  Future<void> _disposeAudio() async {
    try {
      try {
        await _operation;
      } finally {
        await _audio.dispose();
      }
    } catch (_) {
      // The temporary recording is removed by AudioService even on disposal errors.
    }
  }

  bool get _active => mounted && !_closing;

  Future<void> _start() async {
    setState(() {
      _phase = _Phase.starting;
      _status = null;
    });
    try {
      _groq = await GroqConfig.active();
      if (!_active) return;
      final groq = _groq;
      if (groq != null) {
        if (groq.key.isEmpty) {
          _finishWithStatus('Add your Groq API key in Speech recognition.');
          if (mounted && !widget.overlay) context.push('/groq');
          return;
        }
      } else {
        _model = await VoiceModels.selected();
        _modelPath = await VoiceModels.readyPath(_model);
        if (!_active) return;
        if (_modelPath == null) {
          _finishWithStatus(
            'Install a voice model or set up Groq to start dictating.',
          );
          if (mounted && !widget.overlay) context.push('/models');
          return;
        }
      }
      if (!await _audio.requestPermission()) {
        _finishWithStatus('Allow microphone access to start dictating.');
        return;
      }
      if (!_active) return;
      await _audio.start();
      if (!_active) return;
      setState(() {
        _remaining = clipLimitSeconds;
        _phase = _Phase.listening;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!_active) return;
        setState(() => _remaining--);
        if (_remaining == 0) _run(_stop);
      });
    } catch (_) {
      try {
        await _audio.removeRecording();
      } catch (_) {}
      _finishWithStatus('Could not start the microphone. Try again.');
    }
  }

  Future<void> _stop() async {
    if (_phase != _Phase.listening || !_active) return;
    _timer?.cancel();
    setState(() => _phase = _Phase.transcribing);
    try {
      final String raw;
      try {
        final path = await _audio.stop();
        if (!_active) return;
        final groq = _groq;
        raw = switch ((path, groq)) {
          (null, _) => '',
          (final String path, final GroqConfig groq) => await groq.transcribe(
            File(path),
          ),
          (final String path, null) => await transcribe(
            _model,
            _modelPath!,
            path,
          ),
        };
      } finally {
        await _audio.removeRecording();
      }
      if (!_active) return;
      if (raw.isEmpty) {
        _finishWithStatus(
          'No speech detected. Try speaking closer to the microphone.',
        );
        return;
      }
      final result = await polishTranscript(
        raw,
        onRequest: () {
          if (!_active) return false;
          setState(() => _phase = _Phase.polishing);
          return true;
        },
      );
      if (!_active) return;
      if (widget.overlay) {
        await androidDictation.invokeMethod<void>(
          'finishDictation',
          result.text,
        );
        return;
      }

      setState(() {
        _original = raw;
        _transcript = result.text;
        _showOriginal = false;
        _phase = _Phase.idle;
        _status = result.error;
      });
      try {
        await ref
            .read(historyProvider.notifier)
            .addEntry(
              HistoryEntry(
                id: const Uuid().v4(),
                original: raw,
                polished: result.text,
                command: result.usedProvider ? 'Polished' : 'Dictation',
                timestamp: DateTime.now(),
              ),
            );
      } catch (_) {
        if (_active && _status == null) {
          setState(
            () => _status = 'Transcript ready. Could not save to history.',
          );
        }
      }
    } on GroqTranscriptionError catch (error) {
      _finishWithStatus(error.message);
    } catch (_) {
      _finishWithStatus('Could not transcribe this recording. Try again.');
    }
  }

  void _finishWithStatus(String message) {
    if (!_active) return;
    setState(() {
      _phase = _Phase.idle;
      _status = message;
    });
  }

  Future<void> _close() async {
    if (_closing) return;
    final wasListening = _phase == _Phase.listening;
    setState(() => _closing = true);
    _timer?.cancel();
    try {
      if (wasListening) await _audio.cancel();
    } finally {
      await androidDictation.invokeMethod<void>('closeDictation');
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Transcript copied.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final listening = _phase == _Phase.listening;
    final busy = _phase != _Phase.idle && !listening;
    final phaseText = switch (_phase) {
      _Phase.idle =>
        widget.overlay ? 'Ready to dictate' : 'Tap the mic to dictate',
      _Phase.starting => 'Opening microphone…',
      _Phase.listening => 'Listening · $_remaining s left',
      _Phase.transcribing =>
        _groq == null
            ? 'Transcribing on this device…'
            : 'Transcribing with Groq…',
      _Phase.polishing => 'Polishing with your provider…',
    };
    final buttonLabel = listening ? 'Stop recording' : 'Start recording';
    final recordButton = FilledButton.icon(
      onPressed: busy || _closing
          ? null
          : () => _run(listening ? _stop : _start),
      icon: Icon(listening ? Icons.stop_rounded : Icons.mic_none_rounded),
      label: Text(buttonLabel),
    );

    final recordControl = busy
        ? const SizedBox(
            height: 48,
            child: Center(child: LinearProgressIndicator()),
          )
        : recordButton;

    if (widget.overlay) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_close());
        },
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            minimum: const EdgeInsets.all(12),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Card(
                color: colors.surface,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'VoicePolish',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Semantics(
                        liveRegion: !listening,
                        child: Text(_status ?? phaseText),
                      ),
                      const SizedBox(height: 14),
                      recordControl,
                      TextButton(
                        onPressed: _closing ? null : _close,
                        child: const Text('Cancel'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final text = _showOriginal ? _original : _transcript;
    return Scaffold(
      appBar: AppBar(title: const Text('VoicePolish')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Card(
              color: colors.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Dictation',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Semantics(liveRegion: !listening, child: Text(phaseText)),
                    const SizedBox(height: 18),
                    recordControl,
                  ],
                ),
              ),
            ),
            if (_status != null)
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 4,
                ),
                child: Semantics(liveRegion: true, child: Text(_status!)),
              ),
            if (text != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _showOriginal ? 'Original transcript' : 'Transcript',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 10),
                      SelectableText(text),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.copy_outlined),
                            label: const Text('Copy text'),
                            onPressed: () => _copy(text),
                          ),
                          if (_original != _transcript)
                            TextButton(
                              onPressed: () => setState(
                                () => _showOriginal = !_showOriginal,
                              ),
                              child: Text(
                                _showOriginal
                                    ? 'Show polished'
                                    : 'Show original',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Icon(Icons.graphic_eq),
              title: const Text('Speech recognition'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _phase == _Phase.idle
                  ? () => context.push('/models')
                  : null,
            ),
            ListTile(
              leading: const Icon(Icons.auto_fix_high),
              title: const Text('Optional text polishing'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _phase == _Phase.idle
                  ? () => context.push('/polishing')
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
