// DeepSeek `/v1/tools/asr` batch transcription contract.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:OmniChat/core/services/audio/wav_codec.dart';
import 'package:OmniChat/core/services/stt/cloud_stt_service.dart';
import 'package:OmniChat/core/services/stt/network_stt.dart';
import 'package:OmniChat/core/services/stt/stt_endpoint.dart';
import 'package:OmniChat/core/services/stt/stt_request.dart';

DeepSeekSttOptions _options({
  String baseUrl = kDefaultDeepSeekSttEndpoint,
  int sampleRate = 16000,
}) => DeepSeekSttOptions(
  id: 'ds-stt',
  enabled: true,
  name: 'DeepSeek',
  apiKey: 'sk-deepseek',
  baseUrl: baseUrl,
  sampleRate: sampleRate,
);

void main() {
  group('DeepSeekSttOptions', () {
    test('defaults and display name', () {
      final options = _options();
      expect(options.kind, NetworkSttKind.deepSeek);
      expect(networkSttKindDisplayName(options.kind), 'DeepSeek');
      expect(options.configuredEndpoint, kDefaultDeepSeekSttEndpoint);
      expect(options.model, isEmpty);
      expect(defaultSttModel(NetworkSttKind.deepSeek), isEmpty);
      expect(
        defaultSttEndpoint(NetworkSttKind.deepSeek),
        kDefaultDeepSeekSttEndpoint,
      );
      expect(isSttServiceAvailable(options), isTrue);
    });

    test('sample rate whitelist falls back to 16 kHz', () {
      expect(_options(sampleRate: 24000).sampleRate, 24000);
      expect(_options(sampleRate: 12345).sampleRate, 16000);
    });

    test('segment duration defaults to 30s and is capped at 120s', () {
      expect(_options().segmentDurationSec, kDefaultSttSegmentDurationSec);
      final options = DeepSeekSttOptions(
        enabled: true,
        name: 'DS',
        apiKey: 'k',
        segmentDurationSec: 300,
      );
      expect(options.segmentDurationSec, 120);
    });

    test('round-trips through JSON without a model field', () {
      final restored = SttServiceOptions.tryFromJson(
        _options(
          baseUrl: 'https://proxy.example.com/v1',
          sampleRate: 24000,
        ).toJson(),
      );
      expect(restored, isA<DeepSeekSttOptions>());
      final typed = restored as DeepSeekSttOptions;
      expect(typed.apiKey, 'sk-deepseek');
      expect(typed.baseUrl, 'https://proxy.example.com/v1');
      expect(typed.sampleRate, 24000);
      expect(typed.toJson().containsKey('model'), isFalse);
    });

    test('unknown kind stays null (no silent OpenAI fallback)', () {
      expect(
        SttServiceOptions.tryFromJson(<String, dynamic>{
          'kind': 'deepseek-v2',
          'enabled': true,
          'apiKey': 'k',
        }),
        isNull,
      );
    });
  });

  group('resolveSttEndpoint', () {
    test('keeps a full endpoint', () {
      expect(
        resolveSttEndpoint(
          raw: kDefaultDeepSeekSttEndpoint,
          kind: NetworkSttKind.deepSeek,
        ).toString(),
        kDefaultDeepSeekSttEndpoint,
      );
    });

    test('appends the path to a host or /v1 base', () {
      expect(
        resolveSttEndpoint(
          raw: 'https://api.deepseek.com',
          kind: NetworkSttKind.deepSeek,
        ).toString(),
        'https://api.deepseek.com/v1/tools/asr',
      );
      expect(
        resolveSttEndpoint(
          raw: 'https://api.deepseek.com/v1/',
          kind: NetworkSttKind.deepSeek,
        ).toString(),
        'https://api.deepseek.com/v1/tools/asr',
      );
    });

    test('proxy prefix is preserved', () {
      expect(
        resolveSttEndpoint(
          raw: 'https://gateway.example.com/deepseek',
          kind: NetworkSttKind.deepSeek,
        ).toString(),
        'https://gateway.example.com/deepseek/v1/tools/asr',
      );
    });
  });

  group('buildSttTranscriptionRequest', () {
    test('multipart file, bearer auth, no model/language fields', () {
      final wav = pcm16MonoToWav(
        Uint8List.fromList(<int>[0, 0, 1, 0]),
        sampleRate: 16000,
      );
      final request = buildSttTranscriptionRequest(
        service: _options(),
        wav: wav,
        sampleRate: 16000,
      );
      expect(request, isA<http.MultipartRequest>());
      final multipart = request as http.MultipartRequest;
      expect(multipart.method, 'POST');
      expect(multipart.url.toString(), 'https://api.deepseek.com/v1/tools/asr');
      expect(multipart.headers['Authorization'], 'Bearer sk-deepseek');
      expect(multipart.fields.containsKey('model'), isFalse);
      expect(multipart.fields.containsKey('language'), isFalse);
      expect(multipart.files.single.field, 'file');
      expect(multipart.files.single.filename, 'audio.wav');
    });
  });

  group('parseSttTranscriptionBody', () {
    test('reads the text field', () {
      expect(
        parseSttTranscriptionBody(
          NetworkSttKind.deepSeek,
          jsonEncode(<String, dynamic>{
            'request_id': 'r1',
            'text': ' hello ',
            'duration_ms': 1200,
          }),
        ),
        'hello',
      );
    });

    test('missing text is empty (BatchSttSession turns it into an error)', () {
      expect(
        parseSttTranscriptionBody(
          NetworkSttKind.deepSeek,
          '{"request_id":"r1"}',
        ),
        isEmpty,
      );
    });
  });

  group('per-kind timeouts', () {
    test('DeepSeek allows 10m30s; other providers stay at 60/90s', () {
      expect(
        defaultSttRequestTimeout(NetworkSttKind.deepSeek),
        const Duration(minutes: 10, seconds: 30),
      );
      expect(
        defaultSttFinishTimeout(NetworkSttKind.deepSeek),
        const Duration(minutes: 11),
      );
      expect(
        defaultSttRequestTimeout(NetworkSttKind.openaiWhisper),
        const Duration(seconds: 60),
      );
      expect(
        defaultSttFinishTimeout(NetworkSttKind.openaiWhisper),
        const Duration(seconds: 90),
      );
    });
  });

  group('BatchSttSession DeepSeek', () {
    test('an empty transcript is reported as an error, not success', () async {
      final client = MockClient(
        (_) async => http.Response('{"request_id":"r1"}', 200),
      );
      final session = BatchSttSession(service: _options(), client: client);
      final errors = <SttTranscriptionException>[];
      final sub = session.errors.listen(errors.add);
      addTearDown(sub.cancel);

      final pcm = Uint8List(3200); // 100 ms @ 16 kHz mono
      await session.addPcm16(pcm);
      await session.finish();
      await Future<void>.delayed(Duration.zero);

      expect(errors, isNotEmpty);
      expect(errors.single.message, contains('without text'));
    });

    test('a transcript is emitted and joined', () async {
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode(<String, dynamic>{'text': 'hello world'}),
          200,
        ),
      );
      final session = BatchSttSession(service: _options(), client: client);
      await session.addPcm16(Uint8List(3200));
      expect(await session.finish(), 'hello world');
    });
  });
}
