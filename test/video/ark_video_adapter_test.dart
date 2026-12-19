// Ark / Seedance video protocol adapter tests: request body contract,
// status normalization, error mapping and best-effort remote cancel.
// All HTTP is mocked with `package:http/testing.dart` (no real network).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/video/ark_video_adapter.dart';
import 'package:OmniChat/core/services/video/seedance_models.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';

const List<String> _allVideoModels = <String>[
  'doubao-seedance-2-5-260628',
  'seedance-2-0',
  'seedance-2-5-flash',
  'seedance-2-0-t2v',
  'seedance-2-5-i2v',
  'gpt-4o',
  'my-seedance',
];

ProviderConfig _cfg({
  String id = 'ark',
  String baseUrl = 'https://ark.cn-beijing.volces.com',
  List<String> models = _allVideoModels,
  Map<String, dynamic> overrides = const <String, dynamic>{},
  String apiKey = 'secret-key',
}) => ProviderConfig(
  id: id,
  enabled: true,
  name: 'Ark',
  apiKey: apiKey,
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
  models: models,
  modelOverrides: overrides,
);

ArkVideoAdapter _adapter(
  ProviderConfig cfg,
  http.Client client, {
  Set<http.Client>? activeClients,
  Map<CancelToken, Set<http.Client>>? activeClientsByToken,
  Duration requestTimeout = const Duration(seconds: 5),
  Duration cancelTimeout = const Duration(seconds: 5),
}) => ArkVideoAdapter(
  clientFactory: (_) => client,
  configLookup: (key) => cfg,
  activeClients: activeClients,
  activeClientsByToken: activeClientsByToken,
  requestTimeout: requestTimeout,
  cancelTimeout: cancelTimeout,
);

VideoTaskRequest _request({
  String modelId = 'doubao-seedance-2-5-260628',
  String prompt = 'a red fox running in snow',
  VideoGenerationOptions options = const VideoGenerationOptions(
    aspectRatio: '16:9',
    durationSec: 5,
    resolution: '720p',
    mode: 'text',
  ),
  List<VideoGenerationInput> inputs = const <VideoGenerationInput>[],
  VideoModelCapabilities? capabilities,
  String providerKey = 'ark',
}) => VideoTaskRequest(
  providerKey: providerKey,
  modelId: modelId,
  prompt: prompt,
  options: options,
  inputs: inputs,
  capabilities: capabilities,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('omnichat_video_ark_');
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<String> writePng(String name) async {
    final bytes = img.encodePng(img.Image(width: 2, height: 2));
    final file = File('${tempDir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  group('ArkVideoEndpoints', () {
    test('normalizes the base URL to end with /api/v3', () {
      expect(
        ArkVideoEndpoints.tasksUri('https://ark.cn-beijing.volces.com')!
            .toString(),
        'https://ark.cn-beijing.volces.com/api/v3/contents/generations/tasks',
      );
      expect(
        ArkVideoEndpoints.tasksUri('https://ark.cn-beijing.volces.com/api/v3/')!
            .toString(),
        'https://ark.cn-beijing.volces.com/api/v3/contents/generations/tasks',
      );
      expect(
        ArkVideoEndpoints.tasksUri(
          'https://ark.cn-beijing.volces.com/api/v3//',
        )!.toString(),
        'https://ark.cn-beijing.volces.com/api/v3/contents/generations/tasks',
      );
    });

    test('encodes the task id path segment', () {
      final uri = ArkVideoEndpoints.taskUri(
        'https://ark.cn-beijing.volces.com',
        'task/1 2',
      )!;
      expect(uri.path, contains('/contents/generations/tasks/'));
      expect(uri.path, contains('task%2F1%202'));
    });

    test('rejects unusable base URLs', () {
      expect(ArkVideoEndpoints.tasksUri(''), isNull);
      expect(ArkVideoEndpoints.tasksUri('ftp://ark.example.com'), isNull);
      expect(
        ArkVideoEndpoints.tasksUri('https://user:pass@ark.example.com'),
        isNull,
      );
    });
  });

  group('createTask', () {
    test(
      'posts the text-to-video body with auth and normalized options',
      () async {
        http.Request? seen;
        final client = MockClient((request) async {
          seen = request;
          return http.Response(
            jsonEncode(<String, dynamic>{'id': 'task-1'}),
            200,
            headers: <String, String>{'content-type': 'application/json'},
          );
        });
        final adapter = _adapter(_cfg(), client);
        final handle = await adapter.createTask(
          _request(),
          cancelToken: CancelToken(),
        );

        expect(handle.taskId, 'task-1');
        expect(handle.providerKey, 'ark');
        expect(handle.modelId, 'doubao-seedance-2-5-260628');
        expect(seen!.method, 'POST');
        expect(
          seen!.url.toString(),
          'https://ark.cn-beijing.volces.com/api/v3/contents/generations/tasks',
        );
        expect(seen!.headers['authorization'], 'Bearer secret-key');
        expect(seen!.headers['content-type'], startsWith('application/json'));

        final body = jsonDecode(utf8.decode(seen!.bodyBytes)) as Map;
        expect(body['model'], 'doubao-seedance-2-5-260628');
        expect(body['ratio'], '16:9');
        expect(body['resolution'], '720p');
        expect(body['duration'], 5);
        final content = (body['content'] as List).cast<Map>();
        expect(content, hasLength(1));
        expect(content.single['type'], 'text');
        expect(content.single['text'], 'a red fox running in snow');
        // Never sends optional provider fields in v1.
        for (final key in <String>[
          'generate_audio',
          'watermark',
          'seed',
          'callback_url',
          'customBody',
        ]) {
          expect(body.containsKey(key), isFalse, reason: key);
        }
      },
    );

    test('omits auto ratio and applies apiModelId override', () async {
      late Map<String, dynamic> body;
      final client = MockClient((request) async {
        body = (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
            .cast<String, dynamic>();
        return http.Response('{"id":"task-2"}', 200);
      });
      final cfg = _cfg(
        models: const <String>['my-seedance'],
        overrides: const <String, dynamic>{
          'my-seedance': <String, dynamic>{
            'apiModelId': 'doubao-seedance-2-5-260628',
          },
        },
      );
      final adapter = _adapter(cfg, client);
      await adapter.createTask(
        _request(
          modelId: 'my-seedance',
          options: const VideoGenerationOptions(
            aspectRatio: 'auto',
            durationSec: -1,
            mode: 'text',
          ),
        ),
        cancelToken: CancelToken(),
      );
      expect(body['model'], 'doubao-seedance-2-5-260628');
      expect(body.containsKey('ratio'), isFalse);
      expect(body['duration'], -1);
      expect(body.containsKey('resolution'), isFalse);
    });

    test(
      '2.5 with a first frame forces ratio adaptive and orders roles',
      () async {
        late Map<String, dynamic> body;
        final client = MockClient((request) async {
          body = (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
              .cast<String, dynamic>();
          return http.Response('{"id":"task-3"}', 200);
        });
        final adapter = _adapter(_cfg(), client);
        final first = await writePng('first.png');
        final last = await writePng('last.png');
        await adapter.createTask(
          _request(
            options: const VideoGenerationOptions(
              aspectRatio: '9:16',
              durationSec: 10,
              resolution: '1080p',
              mode: 'frames',
            ),
            inputs: <VideoGenerationInput>[
              VideoGenerationInput(role: VideoSourceRole.lastFrame, path: last),
              VideoGenerationInput(
                role: VideoSourceRole.firstFrame,
                path: first,
              ),
            ],
          ),
          cancelToken: CancelToken(),
        );
        expect(body['ratio'], 'adaptive');
        final content = (body['content'] as List).cast<Map>();
        expect(content.map((c) => c['type']), <String>[
          'text',
          'image_url',
          'image_url',
        ]);
        expect(content[1]['role'], 'first_frame');
        expect(content[2]['role'], 'last_frame');
        final firstUrl = ((content[1]['image_url'] as Map)['url'] as String);
        expect(firstUrl, startsWith('data:image/png;base64,'));
        expect(base64Decode(firstUrl.split(',').last), isNotEmpty);
        expect(content[2]['role'], 'last_frame');
      },
    );

    test(
      'reference images keep order and explicit ratio without a frame',
      () async {
        late Map<String, dynamic> body;
        final client = MockClient((request) async {
          body = (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
              .cast<String, dynamic>();
          return http.Response('{"id":"task-4"}', 200);
        });
        final adapter = _adapter(_cfg(), client);
        final a = await writePng('a.png');
        final b = await writePng('b.png');
        await adapter.createTask(
          _request(
            inputs: <VideoGenerationInput>[
              VideoGenerationInput(
                role: VideoSourceRole.referenceImage,
                path: a,
              ),
              VideoGenerationInput(
                role: VideoSourceRole.referenceImage,
                path: b,
              ),
            ],
          ),
          cancelToken: CancelToken(),
        );
        expect(body['ratio'], '16:9');
        final content = (body['content'] as List).cast<Map>();
        expect(content, hasLength(3));
        expect(content[1]['role'], 'reference_image');
        expect(content[2]['role'], 'reference_image');
      },
    );

    test('2.0 model supports 4k and rejects explicit -1 duration', () async {
      late Map<String, dynamic> body;
      final client = MockClient((request) async {
        body = (jsonDecode(utf8.decode(request.bodyBytes)) as Map)
            .cast<String, dynamic>();
        return http.Response('{"id":"task-5"}', 200);
      });
      final cfg = _cfg(models: const <String>['seedance-2-0']);
      final adapter = _adapter(cfg, client);
      await adapter.createTask(
        _request(
          modelId: 'seedance-2-0',
          options: const VideoGenerationOptions(
            aspectRatio: '16:9',
            durationSec: 12,
            resolution: '4k',
            mode: 'text',
          ),
        ),
        cancelToken: CancelToken(),
      );
      expect(body['ratio'], '16:9');
      expect(body['resolution'], '4k');
      expect(body['duration'], 12);

      await expectLater(
        adapter.createTask(
          _request(
            modelId: 'seedance-2-0',
            options: const VideoGenerationOptions(
              aspectRatio: '16:9',
              durationSec: -1,
              mode: 'text',
            ),
          ),
          cancelToken: CancelToken(),
        ),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'option_not_supported',
          ),
        ),
      );
    });

    test(
      'rejects unsupported options and invalid inputs before POST',
      () async {
        var calls = 0;
        final client = MockClient((request) async {
          calls++;
          return http.Response('{"id":"never"}', 200);
        });
        final cfg = _cfg();
        final adapter = _adapter(cfg, client);

        Future<String> codeOf(VideoTaskRequest request) async {
          try {
            await adapter.createTask(request, cancelToken: CancelToken());
            return 'ok';
          } on VideoTaskException catch (e) {
            return e.code;
          }
        }

        expect(
          await codeOf(_request(modelId: 'seedance-2-5-flash', prompt: '   ')),
          'video_invalid_request',
        );
        expect(
          await codeOf(
            _request(
              modelId: 'seedance-2-5-flash',
              prompt: 'x' * (kVideoDefaultMaxPromptChars + 1),
            ),
          ),
          'option_not_supported',
        );
        expect(
          await codeOf(
            _request(
              modelId: 'seedance-2-5-flash',
              options: const VideoGenerationOptions(
                aspectRatio: '16:9',
                durationSec: 5,
                resolution: '1080p',
                mode: 'text',
              ),
            ),
          ),
          'option_not_supported',
        );
        expect(
          await codeOf(
            _request(
              modelId: 'seedance-2-5-flash',
              options: const VideoGenerationOptions(
                aspectRatio: '7:3',
                durationSec: 5,
                mode: 'text',
              ),
            ),
          ),
          'option_not_supported',
        );
        final png = await writePng('img.png');
        expect(
          await codeOf(
            _request(
              modelId: 'seedance-2-0-t2v',
              inputs: <VideoGenerationInput>[
                VideoGenerationInput(
                  role: VideoSourceRole.firstFrame,
                  path: png,
                ),
              ],
            ),
          ),
          'option_not_supported',
        );
        expect(
          await codeOf(
            _request(
              modelId: 'seedance-2-5-i2v',
              options: const VideoGenerationOptions(
                aspectRatio: '16:9',
                durationSec: 5,
                mode: 'frames',
              ),
            ),
          ),
          'video_first_frame_required',
        );
        expect(
          await codeOf(
            _request(
              modelId: 'seedance-2-5-flash',
              inputs: <VideoGenerationInput>[
                VideoGenerationInput(
                  role: VideoSourceRole.firstFrame,
                  path: png,
                ),
                VideoGenerationInput(
                  role: VideoSourceRole.referenceImage,
                  path: png,
                ),
              ],
            ),
          ),
          'option_not_supported',
        );
        expect(
          await codeOf(
            _request(
              modelId: 'seedance-2-5-flash',
              inputs: const <VideoGenerationInput>[
                VideoGenerationInput(
                  role: VideoSourceRole.firstFrame,
                  path: 'https://cdn.example.com/a.png',
                ),
              ],
            ),
          ),
          'video_invalid_request',
        );
        expect(
          await codeOf(
            _request(
              modelId: 'seedance-2-5-flash',
              inputs: <VideoGenerationInput>[
                VideoGenerationInput(
                  role: VideoSourceRole.firstFrame,
                  path: '${tempDir.path}/missing.png',
                ),
              ],
            ),
          ),
          'video_invalid_request',
        );
        final notImage = File('${tempDir.path}/not-image.png');
        await notImage.writeAsString('this is plain text, not an image');
        expect(
          await codeOf(
            _request(
              modelId: 'seedance-2-5-flash',
              inputs: <VideoGenerationInput>[
                VideoGenerationInput(
                  role: VideoSourceRole.firstFrame,
                  path: notImage.path,
                ),
              ],
            ),
          ),
          'video_invalid_request',
        );
        await expectLater(
          adapter.createTask(
            _request(modelId: 'gpt-4o'),
            cancelToken: CancelToken(),
          ),
          throwsA(
            isA<VideoTaskException>().having(
              (e) => e.code,
              'code',
              'option_not_supported',
            ),
          ),
        );
        expect(calls, 0, reason: 'nothing may be posted for rejected requests');
      },
    );

    test('maps oversized source files to video_source_too_large', () async {
      var calls = 0;
      final client = MockClient((request) async {
        calls++;
        return http.Response('{"id":"never"}', 200);
      });
      final adapter = _adapter(_cfg(), client);

      final big = File('${tempDir.path}/big.png');
      final raf = await big.open(mode: FileMode.write);
      await raf.truncate(kVideoSourceMaxSingleBytes + 1);
      await raf.close();
      await expectLater(
        adapter.createTask(
          _request(
            inputs: <VideoGenerationInput>[
              VideoGenerationInput(
                role: VideoSourceRole.firstFrame,
                path: big.path,
              ),
            ],
          ),
          cancelToken: CancelToken(),
        ),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'video_source_too_large',
          ),
        ),
      );

      // Two 10 MiB files plus a tiny third exceed the 20 MiB raw total.
      final a = File('${tempDir.path}/a.png');
      final b = File('${tempDir.path}/b.png');
      final rafA = await a.open(mode: FileMode.write);
      await rafA.truncate(kVideoSourceMaxSingleBytes);
      await rafA.close();
      final rafB = await b.open(mode: FileMode.write);
      await rafB.truncate(kVideoSourceMaxSingleBytes);
      await rafB.close();
      final tiny = await writePng('tiny.png');
      await expectLater(
        adapter.createTask(
          _request(
            inputs: <VideoGenerationInput>[
              VideoGenerationInput(
                role: VideoSourceRole.referenceImage,
                path: a.path,
              ),
              VideoGenerationInput(
                role: VideoSourceRole.referenceImage,
                path: b.path,
              ),
              VideoGenerationInput(
                role: VideoSourceRole.referenceImage,
                path: tiny,
              ),
            ],
          ),
          cancelToken: CancelToken(),
        ),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'video_source_too_large',
          ),
        ),
      );
      expect(calls, 0);
    });

    test(
      'registers the active client while in flight and closes it after',
      () async {
        final active = <http.Client>{};
        final byToken = <CancelToken, Set<http.Client>>{};
        Set<http.Client> activeDuring = <http.Client>{};
        Set<http.Client> tokenDuring = <http.Client>{};
        late http.Client client;
        client = MockClient((request) async {
          activeDuring = Set<http.Client>.of(active);
          tokenDuring = Set<http.Client>.of(byToken.values.expand((s) => s));
          return http.Response('{"id":"task-6"}', 200);
        });
        final adapter = _adapter(
          _cfg(),
          client,
          activeClients: active,
          activeClientsByToken: byToken,
        );
        final token = CancelToken();
        expect(byToken[token], isNull);
        await adapter.createTask(_request(), cancelToken: token);
        expect(activeDuring, contains(client));
        expect(tokenDuring, contains(client));
        expect(active, isEmpty);
        expect(byToken[token]?.isEmpty ?? true, isTrue);
      },
    );

    test('maps create HTTP errors without retrying', () async {
      Future<VideoTaskException> errorFor(
        int status, {
        Map<String, String> headers = const <String, String>{},
        String body = '{"error":{"message":"bad"}}',
      }) async {
        var calls = 0;
        final client = MockClient((request) async {
          calls++;
          return http.Response(body, status, headers: headers);
        });
        final adapter = _adapter(_cfg(), client);
        try {
          await adapter.createTask(_request(), cancelToken: CancelToken());
          fail('expected VideoTaskException');
        } on VideoTaskException catch (e) {
          expect(calls, 1, reason: 'POST must never be auto-retried');
          return e;
        }
      }

      final auth = await errorFor(401);
      expect(auth.code, 'video_auth');
      expect((await errorFor(403)).code, 'video_auth');
      expect((await errorFor(402)).code, 'video_quota');
      final rate = await errorFor(
        429,
        headers: const <String, String>{'retry-after': '12'},
      );
      expect(rate.code, 'video_rate_limit');
      expect(rate.retryAfterSeconds, 12);
      expect((await errorFor(408)).code, 'video_timeout');
      expect((await errorFor(503)).code, 'video_timeout');
      expect((await errorFor(400)).code, 'video_invalid_request');
      expect((await errorFor(422)).code, 'video_invalid_request');
      expect((await errorFor(418)).code, 'video_invalid_request');
    });

    test(
      'non-JSON or id-less responses fail with video_generation_failed',
      () async {
        for (final body in <String>['<html>oops</html>', '[]', '{"id":""}']) {
          final client = MockClient(
            (request) async => http.Response(body, 200),
          );
          final adapter = _adapter(_cfg(), client);
          await expectLater(
            adapter.createTask(_request(), cancelToken: CancelToken()),
            throwsA(
              isA<VideoTaskException>().having(
                (e) => e.code,
                'code',
                'video_generation_failed',
              ),
            ),
          );
        }
      },
    );

    test('network exceptions become video_network_error', () async {
      final client = MockClient((request) async {
        throw http.ClientException('connection reset');
      });
      final adapter = _adapter(_cfg(), client);
      await expectLater(
        adapter.createTask(_request(), cancelToken: CancelToken()),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'video_network_error',
          ),
        ),
      );
    });

    test('request timeout maps to video_timeout', () async {
      final client = MockClient((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return http.Response('{"id":"late"}', 200);
      });
      final adapter = _adapter(
        _cfg(),
        client,
        requestTimeout: const Duration(milliseconds: 30),
      );
      await expectLater(
        adapter.createTask(_request(), cancelToken: CancelToken()),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'video_timeout',
          ),
        ),
      );
    });

    test('missing provider configuration maps to model_unavailable', () async {
      final client = MockClient((request) async => http.Response('{}', 200));
      final adapter = ArkVideoAdapter(
        clientFactory: (_) => client,
        configLookup: (key) => throw StateError('gone'),
      );
      await expectLater(
        adapter.createTask(_request(), cancelToken: CancelToken()),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'model_unavailable',
          ),
        ),
      );
    });
  });

  group('queryTask', () {
    test('normalizes queued, running and succeeded snapshots', () async {
      final responses = <Map<String, dynamic>>[
        <String, dynamic>{'status': 'queued'},
        <String, dynamic>{'status': 'running', 'progress': 42},
        <String, dynamic>{
          'status': 'succeeded',
          'content': <String, dynamic>{
            'video_url': 'https://cdn.example.com/video.mp4',
            'cover_url': 'https://cdn.example.com/cover.jpg',
            'duration': '5',
            'resolution': '1080p',
            'ratio': '16:9',
          },
        },
      ];
      var index = 0;
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(jsonEncode(responses[index++]), 200);
      });
      final cfg = _cfg();
      final adapter = _adapter(cfg, client);
      final handle = VideoTaskHandle(
        providerKey: 'ark',
        modelId: 'doubao-seedance-2-5-260628',
        taskId: 'task/9',
        baseUrl: cfg.baseUrl,
      );

      final queued = await adapter.queryTask(
        handle,
        cancelToken: CancelToken(),
      );
      expect(queued.status, VideoRemoteStatus.queued);
      expect(queued.rawStatus, 'queued');
      expect(seen!.method, 'GET');
      expect(seen!.url.path, contains('/contents/generations/tasks/task%2F9'));
      expect(seen!.headers['authorization'], 'Bearer secret-key');

      final running = await adapter.queryTask(
        handle,
        cancelToken: CancelToken(),
      );
      expect(running.status, VideoRemoteStatus.running);
      expect(running.progress, 42);

      final succeeded = await adapter.queryTask(
        handle,
        cancelToken: CancelToken(),
      );
      expect(succeeded.status, VideoRemoteStatus.succeeded);
      expect(succeeded.videoUrl, 'https://cdn.example.com/video.mp4');
      expect(succeeded.posterUrl, 'https://cdn.example.com/cover.jpg');
      expect(succeeded.durationSec, '5');
      expect(succeeded.resolution, '1080p');
      expect(succeeded.ratio, '16:9');
    });

    test(
      'uses first_frame_url as poster fallback and drops unsafe posters',
      () {
        final firstFrame = ArkVideoAdapter.parseTaskSnapshot(<String, dynamic>{
          'status': 'succeeded',
          'content': <String, dynamic>{
            'video_url': 'https://cdn.example.com/v.mp4',
            'first_frame_url': 'https://cdn.example.com/first.jpg',
          },
        });
        expect(firstFrame.status, VideoRemoteStatus.succeeded);
        expect(firstFrame.posterUrl, 'https://cdn.example.com/first.jpg');

        final unsafe = ArkVideoAdapter.parseTaskSnapshot(<String, dynamic>{
          'status': 'succeeded',
          'content': <String, dynamic>{
            'video_url': 'https://cdn.example.com/v.mp4',
            'cover_url': 'file:///etc/passwd',
            'first_frame_url': 'https://user:pw@cdn.example.com/x.jpg',
          },
        });
        expect(unsafe.posterUrl, isNull);
      },
    );

    test('succeeded without a valid video URL fails', () {
      for (final content in <Object?>[
        null,
        <String, dynamic>{},
        <String, dynamic>{'video_url': ''},
        <String, dynamic>{'video_url': 'ftp://cdn.example.com/v.mp4'},
        <String, dynamic>{'video_url': 'https://u:p@cdn.example.com/v.mp4'},
      ]) {
        final snap = ArkVideoAdapter.parseTaskSnapshot(<String, dynamic>{
          'status': 'succeeded',
          if (content != null) 'content': content,
        });
        expect(snap.status, VideoRemoteStatus.failed);
        expect(snap.errorCode, 'video_generation_failed');
      }
    });

    test('failed, cancelled and expired statuses carry normalized codes', () {
      final failed = ArkVideoAdapter.parseTaskSnapshot(<String, dynamic>{
        'status': 'failed',
        'error': <String, dynamic>{
          'code': 'InputRejected',
          'message': 'policy rejected',
        },
      });
      expect(failed.status, VideoRemoteStatus.failed);
      expect(failed.errorCode, 'video_task_failed');
      expect(failed.errorMessage, 'policy rejected');

      for (final raw in <String>['canceled', 'cancelled']) {
        final snap = ArkVideoAdapter.parseTaskSnapshot(<String, dynamic>{
          'status': raw,
        });
        expect(snap.status, VideoRemoteStatus.cancelled);
        expect(snap.errorCode, 'video_cancelled');
      }

      final expired = ArkVideoAdapter.parseTaskSnapshot(<String, dynamic>{
        'status': 'expired',
      });
      expect(expired.status, VideoRemoteStatus.expired);
      expect(expired.errorCode, 'task_expired');
      expect(expired.errorMessage, isNotEmpty);
    });

    test('unknown statuses and invalid progress keep pending semantics', () {
      final snap = ArkVideoAdapter.parseTaskSnapshot(<String, dynamic>{
        'status': 'warming_up',
        'progress': 150,
      });
      expect(snap.status, VideoRemoteStatus.unknown);
      expect(snap.rawStatus, 'warming_up');
      expect(snap.progress, isNull);

      final progress = ArkVideoAdapter.parseTaskSnapshot(<String, dynamic>{
        'status': 'running',
        'progress': '80',
      });
      expect(progress.progress, isNull);
    });

    test('HTTP errors map like create errors', () async {
      Future<String> codeFor(int status) async {
        final client = MockClient(
          (request) async => http.Response('{"error":{"message":"x"}}', status),
        );
        final adapter = _adapter(_cfg(), client);
        try {
          await adapter.queryTask(
            VideoTaskHandle(
              providerKey: 'ark',
              modelId: 'doubao-seedance-2-5-260628',
              taskId: 't1',
              baseUrl: 'https://ark.cn-beijing.volces.com',
            ),
            cancelToken: CancelToken(),
          );
          return 'ok';
        } on VideoTaskException catch (e) {
          return e.code;
        }
      }

      expect(await codeFor(401), 'video_auth');
      expect(await codeFor(402), 'video_quota');
      expect(await codeFor(429), 'video_rate_limit');
      expect(await codeFor(500), 'video_timeout');
      expect(await codeFor(400), 'video_invalid_request');
    });

    test('query timeout maps to video_timeout', () async {
      final client = MockClient((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return http.Response('{"status":"queued"}', 200);
      });
      final adapter = _adapter(
        _cfg(),
        client,
        requestTimeout: const Duration(milliseconds: 30),
      );
      await expectLater(
        adapter.queryTask(
          VideoTaskHandle(
            providerKey: 'ark',
            modelId: 'doubao-seedance-2-5-260628',
            taskId: 't1',
            baseUrl: 'https://ark.cn-beijing.volces.com',
          ),
          cancelToken: CancelToken(),
        ),
        throwsA(
          isA<VideoTaskException>().having(
            (e) => e.code,
            'code',
            'video_timeout',
          ),
        ),
      );
    });
  });

  group('cancelTask', () {
    test(
      'sends DELETE with redirects disabled and reports remote cancel',
      () async {
        http.Request? seen;
        var factoryCalls = 0;
        final client = MockClient((request) async {
          seen = request;
          return http.Response('', 200);
        });
        final adapter = ArkVideoAdapter(
          clientFactory: (_) {
            factoryCalls++;
            return client;
          },
          configLookup: (key) => _cfg(),
        );
        final result = await adapter.cancelTask(
          const VideoTaskHandle(
            providerKey: 'ark',
            modelId: 'doubao-seedance-2-5-260628',
            taskId: 'task-7',
            baseUrl: 'https://ark.cn-beijing.volces.com',
          ),
        );
        expect(result, VideoCancelResult.cancelledRemote);
        expect(factoryCalls, 1);
        expect(seen!.method, 'DELETE');
        expect(seen!.followRedirects, isFalse);
        expect(
          seen!.url.toString(),
          'https://ark.cn-beijing.volces.com/api/v3/contents/generations/tasks/task-7',
        );
        expect(seen!.headers['authorization'], 'Bearer secret-key');
      },
    );

    test(
      'non-2xx or transport failure reports localOnly, never throws',
      () async {
        final failing = _adapter(
          _cfg(),
          MockClient((request) async => http.Response('nope', 500)),
        );
        expect(
          await failing.cancelTask(
            const VideoTaskHandle(
              providerKey: 'ark',
              modelId: 'm',
              taskId: 't',
              baseUrl: 'https://ark.cn-beijing.volces.com',
            ),
          ),
          VideoCancelResult.localOnly,
        );

        final throwing = _adapter(
          _cfg(),
          MockClient((request) async {
            throw http.ClientException('offline');
          }),
        );
        expect(
          await throwing.cancelTask(
            const VideoTaskHandle(
              providerKey: 'ark',
              modelId: 'm',
              taskId: 't',
              baseUrl: 'https://ark.cn-beijing.volces.com',
            ),
          ),
          VideoCancelResult.localOnly,
        );
      },
    );

    test('timed-out cancel gives up and reports localOnly', () async {
      final client = MockClient((request) async {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        return http.Response('', 200);
      });
      final adapter = _adapter(
        _cfg(),
        client,
        cancelTimeout: const Duration(milliseconds: 20),
      );
      final result = await adapter.cancelTask(
        const VideoTaskHandle(
          providerKey: 'ark',
          modelId: 'm',
          taskId: 't',
          baseUrl: 'https://ark.cn-beijing.volces.com',
        ),
      );
      expect(result, VideoCancelResult.localOnly);
    });

    test('missing config reports failed', () async {
      final adapter = ArkVideoAdapter(
        clientFactory: (_) =>
            MockClient((request) async => http.Response('', 200)),
        configLookup: (key) => throw StateError('gone'),
      );
      final result = await adapter.cancelTask(
        const VideoTaskHandle(
          providerKey: 'ark',
          modelId: 'm',
          taskId: 't',
          baseUrl: 'https://ark.cn-beijing.volces.com',
        ),
      );
      expect(result, VideoCancelResult.failed);
    });
  });
}
