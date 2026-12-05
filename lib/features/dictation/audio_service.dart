import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import '../models/transcription.dart';

class AudioService {
  final _recorder = AudioRecorder();
  Directory? _directory;

  Future<bool> requestPermission() => _recorder.hasPermission();

  Future<void> start() async {
    final directory = await (await getTemporaryDirectory()).createTemp(
      'voicepolish-',
    );
    _directory = directory;
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: sampleRate,
        numChannels: 1,
        autoGain: false,
        echoCancel: false,
        noiseSuppress: false,
      ),
      path: '${directory.path}/dictation.wav',
    );
  }

  Future<String?> stop() => _recorder.stop();

  Future<void> cancel() => _recorder.cancel();

  Future<void> removeRecording() async {
    final directory = _directory;
    _directory = null;
    if (directory != null && await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }

  Future<void> dispose() async {
    try {
      await _recorder.dispose();
    } finally {
      await removeRecording();
    }
  }
}
