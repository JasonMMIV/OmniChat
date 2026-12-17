import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:OmniChat/core/services/audio/wav_codec.dart';
import 'package:OmniChat/core/services/tts/network_tts.dart';

GeminiTtsOptions _options({String? baseUrl, String? model}) => GeminiTtsOptions(
  enabled: true,
  name: 'Gemini',
  apiKey: 'test-key',
  baseUrl: baseUrl ?? 'https://example.com/v1beta',
  model: model ?? 'custom-tts',
  voiceName: 'Kore',
);

http.Client _geminiClient({
  required String mimeType,
  required List<int> audioBytes,
  void Function(http.Request request)? onRequest,
}) {
  return MockClient((request) async {
    onRequest?.call(request);
    return http.Response(
      jsonEncode(<String, dynamic>{
        'candidates': <Map<String, dynamic>>[
          <String, dynamic>{
            'content': <String, dynamic>{
              'parts': <Map<String, dynamic>>[
                <String, dynamic>{
                  'inlineData': <String, dynamic>{
                    'mimeType': mimeType,
                    'data': base64Encode(audioBytes),
                  },
                },
              ],
            },
          },
        ],
      }),
      200,
      headers: const <String, String>{'content-type': 'application/json'},
    );
  });
}

void main() {
  group('GeminiTtsOptions defaults and migration', () {
    test('missing model and baseUrl use the new defaults', () {
      final options = TtsServiceOptions.fromJson(<String, dynamic>{
        'kind': 'gemini',
        'enabled': true,
        'name': 'Gemini',
        'apiKey': 'k',
      }) as GeminiTtsOptions;
      expect(options.model, GeminiTtsOptions.defaultModel);
      expect(options.model, 'gemini-3.8-flash-lite-tts');
      expect(options.baseUrl, GeminiTtsOptions.defaultBaseUrl);
      expect(options.voiceName, 'Kore');
    });

    test('retired models on the official endpoint migrate', () {
      for (final model in const [
        'gemini-3.1-flash-tts-preview',
        'gemini-2.5-flash-preview-tts',
        'gemini-2.5-pro-preview-tts',
      ]) {
        for (final baseUrl in const [
          'https://generativelanguage.googleapis.com/v1beta',
          'https://generativelanguage.googleapis.com/v1beta/',
        ]) {
          final options = GeminiTtsOptions(
            enabled: true,
            name: 'Gemini',
            apiKey: 'k',
            baseUrl: baseUrl,
            model: model,
            voiceName: 'Kore',
          );
          expect(
            options.model,
            GeminiTtsOptions.defaultModel,
            reason: '$model @ $baseUrl',
          );
        }
      }
    });

    test('custom gateway keeps its retired-looking model alias', () {
      final options = GeminiTtsOptions(
        enabled: true,
        name: 'Relay',
        apiKey: 'k',
        baseUrl: 'https://gateway.example.com/v1beta',
        model: 'gemini-2.5-flash-preview-tts',
        voiceName: 'Kore',
      );
      expect(options.model, 'gemini-2.5-flash-preview-tts');
      expect(options.baseUrl, 'https://gateway.example.com/v1beta');
    });
  });

  group('Gemini TTS response parsing', () {
    test('request carries model, key and audio config', () async {
      http.Request? seen;
      final pcm = <int>[0, 0, 1, 0];
      final client = _geminiClient(
        mimeType: 'audio/l16;codecs=pcm;rate=24000',
        audioBytes: pcm,
        onRequest: (request) => seen = request,
      );
      await NetworkTtsService.synthesize(
        options: _options(),
        text: 'hello',
        client: client,
      );
      expect(seen!.url.path, '/v1beta/models/custom-tts:generateContent');
      expect(seen!.headers['x-goog-api-key'], 'test-key');
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect(body['model'], 'custom-tts');
      expect((body['generationConfig'] as Map)['responseModalities'], <String>[
        'AUDIO',
      ]);
    });

    test(
      'WAV header passthrough validates and returns the same bytes',
      () async {
        final wav = pcm16MonoToWav(
          Uint8List.fromList(<int>[0, 0, 1, 0, 2, 0, 3, 0]),
          sampleRate: 16000,
        );
        final client = _geminiClient(mimeType: '', audioBytes: wav);
        final result = await NetworkTtsService.synthesize(
          options: _options(),
          text: 'hi',
          client: client,
        );
        expect(result.mime, 'audio/wav');
        expect(result.sampleRate, 16000);
        expect(result.bytes, wav);
      },
    );

    test('audio/wav mime with invalid header throws FormatException', () async {
      final client = _geminiClient(
        mimeType: 'audio/wav',
        audioBytes: <int>[1, 2, 3, 4],
      );
      await expectLater(
        NetworkTtsService.synthesize(
          options: _options(),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('audio/l16 with codecs parses rate and converts to WAV', () async {
      final pcm = <int>[0, 0, 1, 0, 2, 0, 3, 0];
      final client = _geminiClient(
        mimeType: 'audio/l16;codecs=pcm;rate=24000',
        audioBytes: pcm,
      );
      final result = await NetworkTtsService.synthesize(
        options: _options(),
        text: 'hi',
        client: client,
      );
      final info = parseWav(result.bytes);
      expect(result.mime, 'audio/wav');
      expect(result.sampleRate, 24000);
      expect(info.sampleRate, 24000);
      expect(info.channels, 1);
      expect(info.bitsPerSample, 16);
      expect(info.audioData(result.bytes), pcm);
    });

    test('audio/L16 honours rate and channels parameters', () async {
      final pcm = <int>[0, 0, 1, 0, 2, 0, 3, 0, 4, 0, 5, 0, 6, 0, 7, 0];
      final client = _geminiClient(
        mimeType: 'audio/L16; rate=16000; channels=2',
        audioBytes: pcm,
      );
      final result = await NetworkTtsService.synthesize(
        options: _options(),
        text: 'hi',
        client: client,
      );
      final info = parseWav(result.bytes);
      expect(result.sampleRate, 16000);
      expect(info.sampleRate, 16000);
      expect(info.channels, 2);
      expect(info.audioData(result.bytes), pcm);
    });

    test('application/octet-stream defaults to 24kHz mono PCM', () async {
      final pcm = <int>[0, 0, 1, 0, 2, 0, 3, 0];
      final client = _geminiClient(
        mimeType: 'application/octet-stream',
        audioBytes: pcm,
      );
      final result = await NetworkTtsService.synthesize(
        options: _options(),
        text: 'hi',
        client: client,
      );
      final info = parseWav(result.bytes);
      expect(result.sampleRate, 24000);
      expect(info.sampleRate, 24000);
      expect(info.channels, 1);
    });

    test('unsupported mime throws FormatException', () async {
      final client = _geminiClient(
        mimeType: 'audio/mpeg',
        audioBytes: <int>[1, 2, 3, 4],
      );
      await expectLater(
        NetworkTtsService.synthesize(
          options: _options(),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('truncated PCM throws FormatException', () async {
      for (final mime in const [
        'audio/l16;rate=24000',
        'audio/L16;rate=16000;channels=2',
        'audio/l16;rate=0',
      ]) {
        final client = _geminiClient(
          mimeType: mime,
          audioBytes: <int>[1, 2, 3],
        );
        await expectLater(
          NetworkTtsService.synthesize(
            options: _options(),
            text: 'hi',
            client: client,
          ),
          throwsA(isA<FormatException>()),
          reason: mime,
        );
      }
    });

    test('oversized response body is rejected', () async {
      final client = MockClient(
        (_) async => http.Response('x' * (10 * 1024 * 1024 + 1), 200),
      );
      await expectLater(
        NetworkTtsService.synthesize(
          options: _options(),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
