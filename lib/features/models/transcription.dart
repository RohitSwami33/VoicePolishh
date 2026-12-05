import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'voice_models.dart';

const sampleRate = 16000;
const clipLimitSeconds = 30;

Future<String> transcribe(VoiceModel model, String modelPath, String wavPath) =>
    Isolate.run(() => _decode(model, modelPath, wavPath));

String _decode(VoiceModel model, String modelPath, String wavPath) {
  sherpa.initBindings();
  final wave = sherpa.readWave(wavPath);
  if (wave.sampleRate != sampleRate || wave.samples.length < sampleRate ~/ 5) {
    return '';
  }
  var loudest = 0.0;
  for (final sample in wave.samples) {
    loudest = math.max(loudest, sample.abs());
  }
  if (loudest < 0.001) return '';

  final recognizer = sherpa.OfflineRecognizer(
    sherpa.OfflineRecognizerConfig(
      model: sherpa.OfflineModelConfig(
        tokens: model == VoiceModel.parakeet ? '$modelPath/tokens.txt' : '',
        modelType: model == VoiceModel.parakeet ? 'nemo_transducer' : '',
        transducer: model == VoiceModel.parakeet
            ? sherpa.OfflineTransducerModelConfig(
                encoder: '$modelPath/encoder.int8.onnx',
                decoder: '$modelPath/decoder.int8.onnx',
                joiner: '$modelPath/joiner.int8.onnx',
              )
            : const sherpa.OfflineTransducerModelConfig(),
        debug: false,
        numThreads: math.min(4, Platform.numberOfProcessors),
        qwen3Asr: model == VoiceModel.qwen
            ? sherpa.OfflineQwen3AsrModelConfig(
                convFrontend: '$modelPath/conv_frontend.onnx',
                encoder: '$modelPath/encoder.int8.onnx',
                decoder: '$modelPath/decoder.int8.onnx',
                tokenizer: '$modelPath/tokenizer',
                maxNewTokens: 256,
              )
            : const sherpa.OfflineQwen3AsrModelConfig(),
      ),
    ),
  );
  try {
    final stream = recognizer.createStream();
    try {
      stream.acceptWaveform(samples: wave.samples, sampleRate: wave.sampleRate);
      recognizer.decode(stream);
      return recognizer.getResult(stream).text.trim();
    } finally {
      stream.free();
    }
  } finally {
    recognizer.free();
  }
}
