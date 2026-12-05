import 'package:flutter/material.dart';

import 'groq_asr.dart';

class GroqSettingsScreen extends StatefulWidget {
  const GroqSettingsScreen({super.key});

  @override
  State<GroqSettingsScreen> createState() => _GroqSettingsScreenState();
}

class _GroqSettingsScreenState extends State<GroqSettingsScreen> {
  final _key = TextEditingController();
  GroqModel _model = GroqModel.turbo;
  bool _busy = true, _selected = false, _hasKey = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _apply(GroqConfig config) {
    _key.text = config.key;
    _model = config.model;
    _selected = config.selected;
    _hasKey = config.key.isNotEmpty;
  }

  Future<void> _load() async {
    try {
      final config = await GroqConfig.load();
      if (mounted) setState(() => _apply(config));
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Could not read your saved Groq settings.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change(Future<void> Function() update, String success) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await update();
      final config = await GroqConfig.load();
      if (mounted) {
        setState(() {
          _apply(config);
          _status = success;
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _status = 'Could not save your Groq settings.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Groq speech recognition')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'When Groq is selected, VoicePolish uploads your recordings to Groq for transcription. An internet connection and your own Groq API key are required. Provider charges may apply.',
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<GroqModel>(
            key: ValueKey(_model),
            initialValue: _model,
            decoration: const InputDecoration(
              labelText: 'Speech model',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final model in GroqModel.values)
                DropdownMenuItem(value: model, child: Text(model.label)),
            ],
            onChanged: _busy
                ? null
                : (model) {
                    if (model != null) setState(() => _model = model);
                  },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _key,
            enabled: !_busy,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Groq API key',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton(
                onPressed: _busy
                    ? null
                    : () => _change(
                        () => GroqConfig.select(
                          key: _key.text.trim(),
                          model: _model,
                        ),
                        'Groq is the active speech recognizer.',
                      ),
                child: const Text('Save and use Groq'),
              ),
              if (_selected)
                OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () => _change(
                          GroqConfig.useLocal,
                          'Using on-device speech recognition.',
                        ),
                  child: const Text('Use on-device models'),
                ),
              if (_hasKey)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => _change(
                          GroqConfig.removeKey,
                          'Groq key removed. Using on-device speech recognition.',
                        ),
                  child: const Text('Remove Groq key'),
                ),
            ],
          ),
          if (_selected || _status != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(
                liveRegion: true,
                child: Text(_status ?? 'Groq is active.'),
              ),
            ),
        ],
      ),
    );
  }
}
