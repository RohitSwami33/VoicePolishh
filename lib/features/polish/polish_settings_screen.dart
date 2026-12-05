import 'package:flutter/material.dart';

import 'byok.dart';

class PolishSettingsScreen extends StatefulWidget {
  const PolishSettingsScreen({super.key});

  @override
  State<PolishSettingsScreen> createState() => _PolishSettingsScreenState();
}

class _PolishSettingsScreenState extends State<PolishSettingsScreen> {
  final _base = TextEditingController();
  final _model = TextEditingController();
  final _key = TextEditingController();
  final _instructions = TextEditingController();
  PolishProvider _provider = PolishProvider.openai;
  bool _enabled = false, _busy = true, _ready = false, _hasStoredKey = false;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _showConfig(PolishConfig config) {
    _provider = config.provider;
    _base.text = config.base;
    _model.text = config.model;
    _key.text = config.key;
    _instructions.text = config.prompt;
    _enabled = config.active;
    _hasStoredKey = config.key.isNotEmpty;
  }

  Future<void> _load() async {
    try {
      final config = await PolishConfig.load();
      if (mounted) {
        setState(() {
          _showConfig(config);
          _ready = true;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _status = 'Could not read secure storage.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _base.dispose();
    _model.dispose();
    _key.dispose();
    _instructions.dispose();
    super.dispose();
  }

  PolishConfig _formConfig(bool enabled) => PolishConfig(
    _provider,
    _base.text.trim(),
    _model.text.trim(),
    _key.text.trim(),
    enabled,
    instructions: _instructions.text.trim(),
  );

  Future<void> _testConnection() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _status = 'Testing your provider with a sample transcript…';
    });
    try {
      final config = _formConfig(true);
      if (config.key.isEmpty || config.model.isEmpty) {
        throw const FormatException('Enter a model ID and API key first.');
      }
      final result = await requestPolish(
        config,
        'Um please send the revised notes by Thursday morning',
        'neutral',
        const [],
      );
      if (mounted) {
        setState(
          () => _status = 'Connection successful. Sample result: $result',
        );
      }
    } on PolishProviderError catch (error) {
      if (mounted) setState(() => _status = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _status =
              'Could not reach your provider. Check the URL and connection.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final config = _formConfig(_enabled);
      await config.save();
      if (mounted) {
        setState(() {
          _showConfig(config);
          _status = config.active
              ? 'Text polishing enabled.'
              : 'Saved. Voice dictation only.';
        });
      }
    } on FormatException catch (error) {
      if (mounted) setState(() => _status = error.message);
    } catch (_) {
      if (mounted) setState(() => _status = 'Could not save these settings.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeKey() async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      if (_ready) {
        await PolishConfig.removeKey();
      } else {
        await PolishConfig.clear();
      }
      final config = await PolishConfig.load();
      if (mounted) {
        setState(() {
          _showConfig(config);
          _ready = true;
          _status = 'API key removed. Voice dictation only.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _status = 'Could not remove the key from secure storage.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editable = _ready && !_busy;
    return Scaffold(
      appBar: AppBar(title: const Text('Text polishing')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'If you enable polishing, the transcript and custom dictionary are sent to your provider. Provider charges may apply.',
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<PolishProvider>(
            key: ValueKey(_provider),
            initialValue: _provider,
            decoration: const InputDecoration(
              labelText: 'API format',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final provider in PolishProvider.values)
                DropdownMenuItem(value: provider, child: Text(provider.label)),
            ],
            onChanged: editable
                ? (provider) {
                    if (provider == null || provider == _provider) return;
                    setState(() {
                      _provider = provider;
                      _base.text = provider.base;
                      _model.text = provider.model;
                      _key.clear();
                    });
                  }
                : null,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _base,
            enabled: editable,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'API base URL',
              helperText:
                  'Use HTTPS or HTTP over your trusted Tailscale network.',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _model,
            enabled: editable,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Model ID',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _key,
            enabled: editable,
            obscureText: true,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'API key',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _instructions,
            enabled: editable,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Polishing prompt',
              alignLabelWithHint: true,
              helperText: 'Clear this field to use the default editing prompt.',
              border: OutlineInputBorder(),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Polish dictation automatically'),
            subtitle: const Text('Requires a saved API key'),
            value: _enabled,
            onChanged: editable
                ? (value) => setState(() => _enabled = value)
                : null,
          ),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: editable ? _save : null,
                child: const Text('Save settings'),
              ),
              OutlinedButton(
                onPressed: editable ? _testConnection : null,
                child: const Text('Test connection'),
              ),
              if (_hasStoredKey || !_ready && !_busy)
                OutlinedButton(
                  onPressed: _busy ? null : _removeKey,
                  child: const Text('Remove key'),
                ),
            ],
          ),
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Semantics(liveRegion: true, child: Text(_status!)),
            ),
        ],
      ),
    );
  }
}
