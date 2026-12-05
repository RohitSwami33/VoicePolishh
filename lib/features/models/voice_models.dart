import 'dart:io';
import 'dart:isolate';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum VoiceModel {
  parakeet(
    'parakeet-v3',
    'NVIDIA Parakeet v3',
    'English and 24 European languages',
    'csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8/resolve/ed5d745623472f97cfc2e6c2916ee248798fc5a8',
  ),
  qwen(
    'qwen3-asr',
    'Qwen3-ASR 0.6B',
    'Multilingual, including Hindi and English',
    'csukuangfj2/sherpa-onnx-qwen3-asr-0.6B-int8-2026-03-25/resolve/68818b2313fe77bd06f6a7c5068ff3ef59d02b8a',
  );

  const VoiceModel(this.id, this.label, this.languages, this.source);
  final String id, label, languages, source;
  List<_ModelFile> get _files => this == parakeet ? _parakeet : _qwen;
  int get bytes => _files.fold(0, (total, file) => total + file.bytes);
}

class _ModelFile {
  const _ModelFile(this.path, this.bytes, this.hash);
  final String path, hash;
  final int bytes;
}

const _parakeet = [
  _ModelFile(
    'encoder.int8.onnx',
    652282294,
    '1afbe69c1ffdabee94755f42e4daf1d93549131a3da11356bda84fcef0f2c479',
  ),
  _ModelFile(
    'decoder.int8.onnx',
    11845274,
    '0222a86147299d4dee90edf95b6d13827edb42ad8b7c9cf0b2582f030937c0b5',
  ),
  _ModelFile(
    'joiner.int8.onnx',
    6355277,
    'cbd02f3696e9944970111fb439d9c3fd365a80374565f13f2b9c7007d253fc98',
  ),
  _ModelFile(
    'tokens.txt',
    93939,
    'd58544679ea4bc6ac563d1f545eb7d474bd6cfa467f0a6e2c1dc1c7d37e3c35d',
  ),
];
const _qwen = [
  _ModelFile(
    'conv_frontend.onnx',
    44148281,
    'd22dc4423e0940e49884e903d2ea2f7e5567c14fc1aed97e4e26d6b8f208ef9e',
  ),
  _ModelFile(
    'encoder.int8.onnx',
    182491662,
    '60748d3e6744a57c9c91e1b17424a6c2990567e8adceb0783940c03ed98fa9d9',
  ),
  _ModelFile(
    'decoder.int8.onnx',
    755914231,
    '4f6885be5959ae26af3089d38ee7972c5fafbeeb1cf8d5e76eab6d8b61ca5771',
  ),
  _ModelFile(
    'tokenizer/merges.txt',
    1671853,
    '8831e4f1a044471340f7c0a83d7bd71306a5b867e95fd870f74d0c5308a904d5',
  ),
  _ModelFile(
    'tokenizer/tokenizer_config.json',
    12487,
    '4942d005604266809309cabc9f4e9cb89ce855d59b14681fdc0e1cc62ea26c4c',
  ),
  _ModelFile(
    'tokenizer/vocab.json',
    2776833,
    'ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910',
  ),
];

class VoiceModels {
  static final downloader = VoiceModels();

  static const _selection = 'voice_model';
  static const _timeout = Duration(seconds: 45);
  HttpClient? _client;
  bool _cancelled = false;

  static Future<VoiceModel> selected() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    return VoiceModel.values.firstWhere(
      (m) => m.id == prefs.getString(_selection),
      orElse: () => VoiceModel.parakeet,
    );
  }

  static Future<void> select(VoiceModel model) async {
    await (await SharedPreferences.getInstance()).setString(
      _selection,
      model.id,
    );
  }

  static Future<Directory> _directory(VoiceModel model) async => Directory(
    '${(await getApplicationSupportDirectory()).path}/voice-models/${model.id}',
  );

  static Future<String?> readyPath(VoiceModel model) async {
    final directory = await _directory(model);
    if (!await File('${directory.path}/.ready').exists()) return null;
    for (final entry in model._files) {
      final stat = await File('${directory.path}/${entry.path}').stat();
      if (stat.type != FileSystemEntityType.file || stat.size != entry.bytes) {
        return null;
      }
    }
    return directory.path;
  }

  Future<bool> install(VoiceModel model, void Function(int) onProgress) async {
    if (_client != null) throw StateError('Another download is in progress.');
    final client = HttpClient()..connectionTimeout = _timeout;
    _client = client;
    _cancelled = false;
    try {
      final directory = await _directory(model);
      await directory.create(recursive: true);
      final marker = File('${directory.path}/.ready');
      if (await marker.exists()) await marker.delete();
      var total = 0;
      for (final entry in model._files) {
        if (_cancelled) return false;
        final finalFile = File('${directory.path}/${entry.path}');
        if (!await finalFile.exists() ||
            await finalFile.length() != entry.bytes) {
          final update = total;
          await _download(client, model, entry, finalFile, (bytes) {
            if (!_cancelled) onProgress((update + bytes) * 100 ~/ model.bytes);
          });
        }
        total += entry.bytes;
        if (!_cancelled) onProgress(total * 100 ~/ model.bytes);
      }
      if (_cancelled) return false;
      await marker.writeAsString('1', flush: true);
      return true;
    } catch (_) {
      if (_cancelled) return false;
      rethrow;
    } finally {
      client.close(force: true);
      _client = null;
    }
  }

  void cancel() {
    _cancelled = true;
    _client?.close(force: true);
  }

  Future<void> _download(
    HttpClient client,
    VoiceModel model,
    _ModelFile entry,
    File destination,
    void Function(int) progress,
  ) async {
    await destination.parent.create(recursive: true);
    final partial = File('${destination.path}.part');
    try {
      final request = await client.getUrl(
        Uri.https('huggingface.co', '${model.source}/${entry.path}', {
          'download': 'true',
        }),
      );
      final response = await request.close().timeout(_timeout);
      if (response.statusCode != HttpStatus.ok) {
        throw const HttpException('Model download unavailable.');
      }
      final sink = partial.openWrite();
      var count = 0;
      try {
        await sink.addStream(
          response.timeout(_timeout).map((chunk) {
            count += chunk.length;
            if (count > entry.bytes) {
              throw const FormatException('Unexpected model size.');
            }
            progress(count);
            return chunk;
          }),
        );
      } finally {
        await sink.close();
      }
      if (_cancelled) return;
      if (count != entry.bytes ||
          await _verifyModelFile(partial.path) != entry.hash) {
        throw const FormatException(
          'The downloaded model could not be verified.',
        );
      }
      if (_cancelled) return;
      final verifiedFile = await partial.open(mode: FileMode.append);
      try {
        await verifiedFile.flush();
      } finally {
        await verifiedFile.close();
      }
      if (!_cancelled) await partial.rename(destination.path);
    } finally {
      if (await partial.exists()) await partial.delete();
    }
  }
}

Future<String> _verifyModelFile(String path) => Isolate.run(
  () async => (await sha256.bind(File(path).openRead()).first).toString(),
);
