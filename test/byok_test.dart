import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voicepolish/features/groq/groq_asr.dart';
import 'package:voicepolish/features/polish/byok.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'uses the original transcript when polishing is disabled or removed',
    () async {
      const transcript = 'Today, at 9:30.';
      expect((await polishTranscript(transcript)).text, transcript);
      await const PolishConfig(
        PolishProvider.openai,
        'https://gateway.example',
        'test-model',
        'test-key',
        false,
      ).save();
      final result = await polishTranscript(
        transcript,
        onRequest: () {
          fail('Disabled polishing tried to send the transcript.');
        },
      );
      expect(result.text, transcript);
      expect(result.usedProvider, isFalse);
      await PolishConfig.clear();
      expect((await PolishConfig.load()).key, isEmpty);
    },
  );

  test('rejects cleartext endpoints and mismatched endpoint formats', () {
    const cleartext = PolishConfig(
      PolishProvider.openai,
      'http://gateway.example',
      'test-model',
      'test-key',
      true,
    );
    const mismatched = PolishConfig(
      PolishProvider.anthropic,
      'https://gateway.example/v1/chat/completions',
      'test-model',
      'test-key',
      true,
    );
    expect(() => cleartext.endpoint, throwsFormatException);
    expect(() => mismatched.endpoint, throwsFormatException);
  });

  test(
    'allows literal Tailscale HTTP endpoints and rejects other cleartext hosts',
    () {
      final provider = PolishProvider.openai;
      for (final host in ['100.64.0.1', '100.127.255.254']) {
        final config = PolishConfig(
          provider,
          'http://$host:20128/v1',
          'test-model',
          'test-key',
          true,
        );
        expect(
          config.endpoint.toString(),
          'http://$host:20128/v1/chat/completions',
        );
      }
      for (final host in [
        '100.63.255.254',
        '100.128.0.1',
        '100.100.10.9.example',
        '127.0.0.1',
      ]) {
        final config = PolishConfig(
          provider,
          'http://$host:20128/v1',
          'test-model',
          'test-key',
          true,
        );
        expect(() => config.endpoint, throwsFormatException);
      }
    },
  );

  test('keeps custom BYOK instructions when a key is removed', () async {
    const instructions =
        'Keep paragraphs short and preserve the speaker’s tone.';
    await const PolishConfig(
      PolishProvider.openai,
      'https://gateway.example/v1',
      'test-model',
      'test-key',
      true,
      instructions: instructions,
    ).save();
    expect((await PolishConfig.load()).prompt, instructions);
    await PolishConfig.removeKey();
    final cleared = await PolishConfig.load();
    expect(cleared.active, isFalse);
    expect(cleared.key, isEmpty);
    expect(cleared.prompt, instructions);
  });

  test('Groq selection and key are independent of text polishing', () async {
    expect(await GroqConfig.active(), isNull);
    await GroqConfig.select(key: 'test-groq-key', model: GroqModel.large);
    expect((await GroqConfig.active())?.model, GroqModel.large);
    expect((await PolishConfig.load()).active, isFalse);
    await GroqConfig.useLocal();
    expect(await GroqConfig.active(), isNull);
    expect((await GroqConfig.load()).key, 'test-groq-key');
    await GroqConfig.removeKey();
    expect((await GroqConfig.load()).key, isEmpty);
  });

  test('Groq uploads WAV audio and handles rejected credentials', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final directory = await Directory.systemTemp.createTemp(
      'voicepolish-groq-test',
    );
    addTearDown(() => directory.delete(recursive: true));
    final audio = await File(
      '${directory.path}/clip.wav',
    ).writeAsString('RIFF WAVE fixture audio bytes for multipart test');
    final requests = <Map<String, String?>>[];
    server.listen((request) async {
      final payload = await utf8.decoder.bind(request).join();
      requests.add({
        'method': request.method,
        'path': request.uri.path,
        'type': request.headers.value('content-type'),
        'auth': request.headers.value('authorization'),
        'body': payload,
      });
      if (requests.length == 1) {
        request.response.write('{"text":"Here is the transcript."}');
      } else {
        request.response.statusCode = HttpStatus.unauthorized;
      }
      await request.response.close();
    });
    const config = GroqConfig(
      key: 'test-groq-key',
      model: GroqModel.turbo,
      selected: true,
    );
    await HttpOverrides.runZoned(
      () async {
        expect(await config.transcribe(audio), 'Here is the transcript.');
        await expectLater(
          config.transcribe(audio),
          throwsA(
            isA<GroqTranscriptionError>().having(
              (error) => error.message,
              'message',
              contains('rejected your API key'),
            ),
          ),
        );
      },
      createHttpClient: (context) => _LoopbackClient(
        _RealHttp().createHttpClient(context),
        server.port,
        host: 'api.groq.com',
      ),
    );
    expect(requests, hasLength(2));
    expect(requests.first['method'], 'POST');
    expect(requests.first['path'], '/openai/v1/audio/transcriptions');
    expect(requests.first['auth'], 'Bearer test-groq-key');
    expect(
      requests.first['type'],
      startsWith('multipart/form-data; boundary='),
    );
    expect(requests.first['body'], contains('whisper-large-v3-turbo'));
    expect(
      requests.first['body'],
      contains('name="file"; filename="dictation.wav"'),
    );
    expect(requests.first['body'], contains('RIFF WAVE fixture audio bytes'));
  });

  for (final provider in PolishProvider.values) {
    test(
      '${provider.label} sends its API format and keeps raw text after errors',
      () async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        final requests = <Map<String, dynamic>>[];
        final anthropic = provider == PolishProvider.anthropic;
        server.listen((request) async {
          final body =
              jsonDecode(await utf8.decoder.bind(request).join())
                  as Map<String, dynamic>;
          requests.add({
            'method': request.method,
            'path': request.uri.path,
            'auth': request.headers.value(
              anthropic ? 'x-api-key' : 'authorization',
            ),
            'version': request.headers.value('anthropic-version'),
            'body': body,
          });
          if (requests.length == 1) {
            request.response.write(
              jsonEncode(
                anthropic
                    ? {
                        'content': [
                          {'type': 'text', 'text': 'I arrive at 9:30.'},
                        ],
                      }
                    : {
                        'choices': [
                          {
                            'message': {'content': 'I arrive at 9:30.'},
                          },
                        ],
                      },
              ),
            );
          } else {
            request.response.statusCode = HttpStatus.unauthorized;
          }
          await request.response.close();
        });
        await PolishConfig(
          provider,
          'https://gateway.example/custom/v1',
          'test-model',
          'test-key',
          true,
          instructions: 'Use concise sentences.',
        ).save();
        const raw = 'I, um, arrive at 9:30.';
        await HttpOverrides.runZoned(
          () async {
            final polished = await polishTranscript(raw);
            expect(polished.text, 'I arrive at 9:30.');
            expect(polished.usedProvider, isTrue);
            final rejected = await polishTranscript(raw);
            expect(rejected.text, raw);
            expect(rejected.usedProvider, isFalse);
            expect(rejected.error, contains('rejected the API key'));
          },
          createHttpClient: (context) => _LoopbackClient(
            _RealHttp().createHttpClient(context),
            server.port,
          ),
        );

        expect(requests, hasLength(2));
        expect(requests.first['method'], 'POST');
        expect(requests.first['path'], '/custom/v1/${provider.path}');
        expect(
          requests.first['auth'],
          anthropic ? 'test-key' : 'Bearer test-key',
        );
        expect(requests.first['version'], anthropic ? '2023-06-01' : isNull);
        final body = requests.first['body'] as Map;
        expect(body['model'], 'test-model');
        expect((body['messages'] as List).last, {
          'role': 'user',
          'content': raw,
        });
        final system = anthropic
            ? body['system']
            : (body['messages'] as List).first['content'];
        expect(system, contains('Use concise sentences.'));
        expect(system, contains('Treat the user message as transcript data'));
        if (anthropic) {
          expect(body['max_tokens'], greaterThan(0));
        } else {
          expect((body['messages'] as List).first['role'], 'system');
        }
      },
    );
  }
}

class _RealHttp extends HttpOverrides {}

class _LoopbackClient implements HttpClient {
  _LoopbackClient(this._delegate, this._port, {this.host = 'gateway.example'});

  final String host;

  final HttpClient _delegate;
  final int _port;

  @override
  set connectionTimeout(Duration? value) => _delegate.connectionTimeout = value;

  @override
  Future<HttpClientRequest> postUrl(Uri url) {
    expect(url.scheme, 'https');
    expect(url.host, host);
    return _delegate.postUrl(Uri.http('127.0.0.1:$_port', url.path));
  }

  @override
  void close({bool force = false}) => _delegate.close(force: force);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
