import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../groq/groq_asr.dart';

import 'voice_models.dart';

class ModelsScreen extends StatefulWidget {
  const ModelsScreen({super.key});

  @override
  State<ModelsScreen> createState() => _ModelsScreenState();
}

class _ModelsScreenState extends State<ModelsScreen> {
  final _installed = <VoiceModel>{};
  VoiceModel? _selected, _downloading;
  String? _status;
  int _progress = 0;
  bool _cancelling = false, _groq = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final selected = await VoiceModels.selected();
      final groq = await GroqConfig.isSelected();
      final installed = <VoiceModel>{};
      for (final model in VoiceModel.values) {
        if (await VoiceModels.readyPath(model) != null) installed.add(model);
      }
      if (!mounted) return;
      setState(() {
        _selected = selected;
        _groq = groq;
        _installed
          ..clear()
          ..addAll(installed);
      });
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Could not check installed models.');
      }
    }
  }

  Future<void> _select(VoiceModel model) async {
    try {
      await VoiceModels.select(model);
      await GroqConfig.useLocal();
      if (mounted) {
        setState(() {
          _selected = model;
          _groq = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'Could not switch models.');
    }
  }

  Future<void> _install(VoiceModel model) async {
    setState(() {
      _downloading = model;
      _progress = 0;
      _cancelling = false;
      _status = null;
    });
    try {
      final finished = await VoiceModels.downloader.install(model, (progress) {
        if (mounted && _progress != progress) {
          setState(() => _progress = progress);
        }
      });
      if (!mounted) return;
      if (finished) {
        if (!_groq && !_installed.contains(_selected)) await _select(model);
        if (mounted) setState(() => _installed.add(model));
      } else {
        setState(() => _status = 'Download canceled.');
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _status =
              'Download failed. Check your connection and available storage, then try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _downloading = null);
    }
  }

  @override
  void dispose() {
    if (_downloading != null) VoiceModels.downloader.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Speech recognition')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.cloud_outlined),
              title: const Text('Groq API'),
              subtitle: Text(
                _groq
                    ? 'Active · Audio sent to Groq'
                    : 'Optional online transcription with your key',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: _downloading == null
                  ? () async {
                      await context.push('/groq');
                      if (mounted) await _load();
                    }
                  : null,
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 4, 12),
            child: Text(
              'Download a model once to dictate offline. You can install both and switch anytime. Keep this screen open during downloads.',
            ),
          ),
          for (final model in VoiceModel.values) _modelCard(model),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Semantics(liveRegion: true, child: Text(_status!)),
            ),
        ],
      ),
    );
  }

  Widget _modelCard(VoiceModel model) {
    final installed = _installed.contains(model);
    final active = installed && !_groq && _selected == model;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(model.label, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(model.languages),
            Text(
              '${(model.bytes / 1000000).round()} MB · ${installed
                  ? active
                        ? 'Active'
                        : 'Installed'
                  : 'Available for download'}',
            ),
            const SizedBox(height: 12),
            if (_downloading == model) ...[
              LinearProgressIndicator(
                value: _progress / 100,
                semanticsLabel: 'Model download',
              ),
              const SizedBox(height: 6),
              Text(
                _progress == 100
                    ? 'Verifying files…'
                    : '$_progress% downloaded',
              ),
              TextButton(
                onPressed: _cancelling
                    ? null
                    : () {
                        setState(() => _cancelling = true);
                        VoiceModels.downloader.cancel();
                      },
                child: const Text('Cancel download'),
              ),
            ] else if (!active)
              FilledButton.tonalIcon(
                onPressed: _selected == null || _downloading != null
                    ? null
                    : installed
                    ? () => _select(model)
                    : () => _install(model),
                icon: Icon(
                  installed ? Icons.check_circle_outline : Icons.download,
                ),
                label: Text(installed ? 'Use model' : 'Download model'),
              ),
          ],
        ),
      ),
    );
  }
}
