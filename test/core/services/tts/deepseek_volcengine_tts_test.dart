// DeepSeek `/v1/tools/tts` and Volcengine (Doubao) TTS wire contracts.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:OmniChat/core/services/audio/wav_codec.dart';
import 'package:OmniChat/core/services/tts/network_tts.dart';

DeepSeekTtsOptions _deepSeek() => DeepSeekTtsOptions(
  id: 'ds-1',
  enabled: true,
  name: 'DeepSeek',
  apiKey: 'sk-deepseek',
);

VolcengineTtsOptions _volc(VolcengineTtsModel model) => VolcengineTtsOptions(
  id: 'vol-1',
  enabled: true,
  name: 'Volcengine',
  apiKey: 'vol-key',
  model: model,
);

void main() {
  group('DeepSeekTtsOptions', () {
    test('defaults: base URL, stella voice', () {
      final options = _deepSeek();
      expect(options.baseUrl, 'https://api.deepseek.com/v1');
      expect(options.voiceId, 'stella');
      expect(options.kind, NetworkTtsKind.deepseek);
      expect(networkTtsKindDisplayName(options.kind), 'DeepSeek');
    });

    test('unknown voice falls back to stella', () {
      final options = DeepSeekTtsOptions(
        enabled: true,
        name: 'DS',
        apiKey: 'k',
        voiceId: 'nope',
      );
      expect(options.voiceId, 'stella');
    });

    test('round-trips through JSON', () {
      final restored = TtsServiceOptions.fromJson(
        DeepSeekTtsOptions(
          id: 'ds-2',
          enabled: true,
          name: 'DeepSeek TTS',
          apiKey: 'sk',
          baseUrl: 'https://gateway.example.com/v1',
          voiceId: 'tide',
        ).toJson(),
      );
      expect(restored, isA<DeepSeekTtsOptions>());
      final typed = restored as DeepSeekTtsOptions;
      expect(typed.id, 'ds-2');
      expect(typed.baseUrl, 'https://gateway.example.com/v1');
      expect(typed.voiceId, 'tide');
      expect(restored.toJson()['kind'], 'deepseek');
    });
  });

  test('unknown TTS kind keeps the legacy OpenAI fallback', () {
    final restored = TtsServiceOptions.fromJson(<String, dynamic>{
      'kind': 'mystery',
      'enabled': true,
      'name': 'Unknown',
      'apiKey': 'k',
    });
    expect(restored, isA<OpenAiTtsOptions>());
    expect(restored.toJson()['kind'], 'openai');
  });

  group('DeepSeek TTS synthesis', () {
    test('sends text/voice and converts 24 kHz PCM to WAV', () async {
      http.Request? seen;
      final pcm = <int>[0, 0, 1, 0, 2, 0, 3, 0];
      final client = MockClient((request) async {
        seen = request;
        return http.Response.bytes(
          pcm,
          200,
          headers: const <String, String>{'content-type': 'audio/pcm'},
        );
      });
      final result = await NetworkTtsService.synthesize(
        options: _deepSeek(),
        text: 'hello',
        client: client,
      );

      expect(seen!.url.toString(), 'https://api.deepseek.com/v1/tools/tts');
      expect(seen!.headers['Authorization'], 'Bearer sk-deepseek');
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect(body['text'], 'hello');
      expect(body['voice_id'], 'stella');
      expect(body['format'], 'pcm');
      expect(body['filter_markdown'], isFalse);

      final info = parseWav(result.bytes);
      expect(result.mime, 'audio/wav');
      expect(result.sampleRate, 24000);
      expect(info.sampleRate, 24000);
      expect(info.channels, 1);
      expect(info.audioData(result.bytes), pcm);
    });

    test('base URL without /v1 is normalised before /tools/tts', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response.bytes(
          <int>[0, 0],
          200,
          headers: const <String, String>{'content-type': 'audio/pcm'},
        );
      });
      await NetworkTtsService.synthesize(
        options: DeepSeekTtsOptions(
          enabled: true,
          name: 'DS',
          apiKey: 'k',
          baseUrl: 'https://api.deepseek.com',
        ),
        text: 'hi',
        client: client,
      );
      expect(seen!.url.toString(), 'https://api.deepseek.com/v1/tools/tts');
    });

    test('accepts application/octet-stream PCM', () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          <int>[0, 0, 1, 0],
          200,
          headers: const <String, String>{
            'content-type': 'application/octet-stream',
          },
        ),
      );
      final result = await NetworkTtsService.synthesize(
        options: _deepSeek(),
        text: 'hi',
        client: client,
      );
      expect(result.mime, 'audio/wav');
    });

    test('rejects a non-2xx response', () async {
      final client = MockClient(
        (_) async => http.Response('{"error":"bad key"}', 401),
      );
      await expectLater(
        NetworkTtsService.synthesize(
          options: _deepSeek(),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('rejects an unsupported content type', () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          <int>[0, 0],
          200,
          headers: const <String, String>{'content-type': 'audio/mpeg'},
        ),
      );
      await expectLater(
        NetworkTtsService.synthesize(
          options: _deepSeek(),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects empty or odd-length PCM', () async {
      for (final bytes in <List<int>>[
        <int>[],
        <int>[1, 2, 3],
      ]) {
        final client = MockClient(
          (_) async => http.Response.bytes(
            bytes,
            200,
            headers: const <String, String>{'content-type': 'audio/pcm'},
          ),
        );
        await expectLater(
          NetworkTtsService.synthesize(
            options: _deepSeek(),
            text: 'hi',
            client: client,
          ),
          throwsA(isA<FormatException>()),
        );
      }
    });

    test('honours cancellation', () async {
      final client = MockClient(
        (_) async => http.Response.bytes(
          <int>[0, 0],
          200,
          headers: const <String, String>{'content-type': 'audio/pcm'},
        ),
      );
      await expectLater(
        NetworkTtsService.synthesize(
          options: _deepSeek(),
          text: 'hi',
          client: client,
          cancelled: () => true,
        ),
        throwsA(anything),
      );
    });
  });

  group('VolcengineTtsOptions', () {
    test('v3/v2 hosts and default voices', () {
      expect(VolcengineTtsModel.v3.baseUrl, contains('voice.cn-beijing'));
      expect(VolcengineTtsModel.v2.baseUrl, contains('openspeech'));
      expect(
        VolcengineTtsModel.v3.defaultVoiceId,
        'multi_female_tuanzi_v3_uranus_bigtts',
      );
      expect(
        _volc(VolcengineTtsModel.v2).voiceId,
        'zh_female_vv_uranus_bigtts',
      );
    });

    test('acceptsVoice rejects traversal and the other model voices', () {
      expect(
        VolcengineTtsModel.v3.acceptsVoice(
          'multi_male_marcus_v3_uranus_bigtts',
        ),
        isTrue,
      );
      expect(VolcengineTtsModel.v3.acceptsVoice('..'), isFalse);
      expect(VolcengineTtsModel.v3.acceptsVoice('.'), isFalse);
      expect(
        VolcengineTtsModel.v3.acceptsVoice('zh_female_vv_uranus_bigtts'),
        isFalse,
      );
    });

    test('validBaseUrl rejects userinfo and fragments', () {
      expect(
        VolcengineTtsOptions.validBaseUrl('https://voice.example.com/api/v3'),
        isTrue,
      );
      expect(VolcengineTtsOptions.validBaseUrl('ftp://x'), isFalse);
      expect(
        VolcengineTtsOptions.validBaseUrl('https://u:p@voice.example.com'),
        isFalse,
      );
      expect(
        VolcengineTtsOptions.validBaseUrl('https://voice.example.com/#x'),
        isFalse,
      );
    });

    test('round-trips model and base URL', () {
      final restored = TtsServiceOptions.fromJson(
        VolcengineTtsOptions(
          id: 'v1',
          enabled: true,
          name: 'Doubao',
          apiKey: 'key',
          model: VolcengineTtsModel.v2,
          baseUrl: 'https://proxy.example.com/api/v3',
          voiceId: 'zh_male_m191_uranus_bigtts',
        ).toJson(),
      ) as VolcengineTtsOptions;
      expect(restored.model, VolcengineTtsModel.v2);
      expect(restored.baseUrl, 'https://proxy.example.com/api/v3');
      expect(restored.voiceId, 'zh_male_m191_uranus_bigtts');
      expect(restored.toJson()['kind'], 'volcengine');
    });

    test('unknown model id falls back to v3', () {
      final restored = TtsServiceOptions.fromJson(<String, dynamic>{
        'kind': 'volcengine',
        'enabled': true,
        'name': 'V',
        'apiKey': 'k',
        'model': 'nope',
      }) as VolcengineTtsOptions;
      expect(restored.model, VolcengineTtsModel.v3);
    });
  });

  group('Volcengine TTS v3 (NDJSON)', () {
    http.Client _client(List<String> lines, {void Function(http.Request)? on}) {
      return MockClient((request) async {
        on?.call(request);
        return http.Response(
          lines.join('\n'),
          200,
          headers: const <String, String>{
            'content-type': 'application/x-ndjson',
          },
        );
      });
    }

    test('ignores ready/alignment and accumulates audio until final', () async {
      http.Request? seen;
      final client = _client(<String>[
        '{"event":"ready"}',
        '{"event":"alignment","text":"hi"}',
        '{"event":"audio","audio":"${base64Encode(<int>[1, 2])}"}',
        '{"event":"audio","audio":"${base64Encode(<int>[3, 4])}"}',
        '{"event":"final","reason":"TTS_STREAM_FINAL_REASON_CLOSED"}',
      ], on: (request) => seen = request);

      final result = await NetworkTtsService.synthesize(
        options: _volc(VolcengineTtsModel.v3),
        text: 'hello',
        client: client,
      );

      expect(
        seen!.url.path,
        '/api/v3/text-to-speech/multi_female_tuanzi_v3_uranus_bigtts/streaming',
      );
      expect(seen!.headers['X-Api-Key'], 'vol-key');
      expect(seen!.headers['X-Request-Id'], isNotEmpty);
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect(body['model_id'], 'doubao-seed-tts-3.0');
      expect(body['text'], 'hello');
      expect((body['output_format'] as Map)['format'], 'mp3');
      expect(result.mime, 'audio/mpeg');
      expect(result.bytes, <int>[1, 2, 3, 4]);
    });

    test('error event fails', () async {
      final client = _client(<String>['{"event":"error","code":123}']);
      await expectLater(
        NetworkTtsService.synthesize(
          options: _volc(VolcengineTtsModel.v3),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('unknown event fails', () async {
      final client = _client(<String>['{"event":"mystery"}']);
      await expectLater(
        NetworkTtsService.synthesize(
          options: _volc(VolcengineTtsModel.v3),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<FormatException>()),
      );
    });

    test('unterminated stream fails', () async {
      final client = _client(<String>[
        '{"event":"audio","audio":"${base64Encode(<int>[1, 2])}"}',
      ]);
      await expectLater(
        NetworkTtsService.synthesize(
          options: _volc(VolcengineTtsModel.v3),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('final with an unexpected reason fails', () async {
      final client = _client(<String>[
        '{"event":"audio","audio":"${base64Encode(<int>[1, 2])}"}',
        '{"event":"final","reason":"OTHER"}',
      ]);
      await expectLater(
        NetworkTtsService.synthesize(
          options: _volc(VolcengineTtsModel.v3),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('non-200 fails without leaking the key', () async {
      final client = MockClient((_) async => http.Response('denied', 403));
      try {
        await NetworkTtsService.synthesize(
          options: _volc(VolcengineTtsModel.v3),
          text: 'hi',
          client: client,
        );
        fail('expected failure');
      } catch (e) {
        expect(e.toString(), isNot(contains('vol-key')));
      }
    });

    test('honours cancellation while the response is in flight', () async {
      var cancel = false;
      final client = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return http.Response(
          '{"event":"final","reason":"TTS_STREAM_FINAL_REASON_CLOSED"}',
          200,
        );
      });
      final future = NetworkTtsService.synthesize(
        options: _volc(VolcengineTtsModel.v3),
        text: 'hi',
        client: client,
        cancelled: () => cancel,
      );
      cancel = true;
      await expectLater(future, throwsA(anything));
    });

    test('rejects a voice owned by the other model', () async {
      final options = VolcengineTtsOptions(
        enabled: true,
        name: 'V',
        apiKey: 'k',
        model: VolcengineTtsModel.v3,
        voiceId: 'zh_female_vv_uranus_bigtts',
      );
      await expectLater(
        NetworkTtsService.synthesize(
          options: options,
          text: 'hi',
          client: MockClient((_) async => http.Response('', 200)),
        ),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Volcengine TTS v2 (JSON lines)', () {
    test('accumulates data and finishes on code 20000000', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          <String>[
            '{"code":0,"data":"${base64Encode(<int>[9, 8])}"}',
            '{"code":0,"sentence":"ignored"}',
            '{"code":20000000}',
          ].join('\n'),
          200,
        );
      });

      final result = await NetworkTtsService.synthesize(
        options: _volc(VolcengineTtsModel.v2),
        text: 'hello',
        client: client,
      );

      expect(seen!.url.path, '/api/v3/tts/unidirectional');
      expect(seen!.headers['X-Api-Resource-Id'], 'seed-tts-2.0');
      expect(seen!.headers['X-Api-Request-Id'], isNotEmpty);
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect((body['req_params'] as Map)['speaker'], isNotEmpty);
      expect(result.bytes, <int>[9, 8]);
    });

    test('non-zero code fails', () async {
      final client = MockClient(
        (_) async => http.Response('{"code":45000001}', 200),
      );
      await expectLater(
        NetworkTtsService.synthesize(
          options: _volc(VolcengineTtsModel.v2),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('empty stream fails', () async {
      final client = MockClient((_) async => http.Response('', 200));
      await expectLater(
        NetworkTtsService.synthesize(
          options: _volc(VolcengineTtsModel.v2),
          text: 'hi',
          client: client,
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
