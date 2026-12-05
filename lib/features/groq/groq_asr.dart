import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

enum GroqModel {
  turbo('whisper-large-v3-turbo', 'Whisper Large v3 Turbo'),
  large('whisper-large-v3', 'Whisper Large v3');

  const GroqModel(this.id, this.label);
  final String id, label;
}

class GroqConfig {
  const GroqConfig({
    required this.key,
    required this.model,
    required this.selected,
  });

  final String key;
  final GroqModel model;
  final bool selected;

  static const _storage = FlutterSecureStorage();
  static const _keyId = 'voicepolish_groq_asr_key';
  static const _modelId = 'groq_asr_model';
  static const _selection = 'use_groq_asr';

  static Future<bool> isSelected() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.getBool(_selection) ?? false;
  }

  static Future<GroqConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final model = GroqModel.values.firstWhere(
      (model) => model.id == prefs.getString(_modelId),
      orElse: () => GroqModel.turbo,
    );
    return GroqConfig(
      key: await _storage.read(key: _keyId) ?? '',
      model: model,
      selected: prefs.getBool(_selection) ?? false,
    );
  }

  static Future<GroqConfig?> active() async {
    if (!await isSelected()) return null;
    final config = await load();
    return config.selected ? config : null;
  }

  static Future<void> select({
    required String key,
    required GroqModel model,
  }) async {
    if (key.isEmpty || RegExp(r'\s').hasMatch(key)) {
      throw const FormatException('Enter a valid Groq API key.');
    }
    await _storage.write(key: _keyId, value: key);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_modelId, model.id);
    await prefs.setBool(_selection, true);
  }

  static Future<void> useLocal() async {
    await (await SharedPreferences.getInstance()).setBool(_selection, false);
  }

  static Future<void> removeKey() async {
    await useLocal();
    await _storage.delete(key: _keyId);
  }

  Future<String> transcribe(File audio) async {
    if (key.isEmpty) {
      throw const GroqTranscriptionError(
        'Add your Groq API key in Speech recognition.',
      );
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      return await _upload(client, audio).timeout(const Duration(seconds: 25));
    } on GroqTranscriptionError {
      rethrow;
    } catch (_) {
      throw const GroqTranscriptionError(
        'Could not transcribe with Groq. Check your connection or switch to an on-device model.',
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<String> _upload(HttpClient client, File audio) async {
    final size = await audio.length();
    if (size <= 44) return '';
    final boundary = 'VoicePolish-${const Uuid().v4()}';
    final headers = utf8.encode(
      '--$boundary\r\nContent-Disposition: form-data; name="model"\r\n\r\n${model.id}\r\n'
      '--$boundary\r\nContent-Disposition: form-data; name="response_format"\r\n\r\njson\r\n'
      '--$boundary\r\nContent-Disposition: form-data; name="file"; filename="dictation.wav"\r\n'
      'Content-Type: audio/wav\r\n\r\n',
    );
    final footer = utf8.encode('\r\n--$boundary--\r\n');
    final request = await client.postUrl(
      Uri.https('api.groq.com', '/openai/v1/audio/transcriptions'),
    );
    request.followRedirects = false;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $key');
    request.headers.contentType = ContentType(
      'multipart',
      'form-data',
      parameters: {'boundary': boundary},
    );
    request.contentLength = headers.length + size + footer.length;
    request.add(headers);
    await request.addStream(audio.openRead());
    request.add(footer);

    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw GroqTranscriptionError(switch (response.statusCode) {
        401 ||
        403 => 'Groq rejected your API key. Check Speech recognition settings.',
        429 =>
          'Groq is rate-limited or out of quota. Try again or switch to an on-device model.',
        _ =>
          'Groq could not transcribe this recording. Try again or switch to an on-device model.',
      });
    }
    final body =
        jsonDecode(await utf8.decoder.bind(response).join())
            as Map<String, dynamic>;
    return (body['text'] as String).trim();
  }
}

class GroqTranscriptionError implements Exception {
  const GroqTranscriptionError(this.message);
  final String message;
}
