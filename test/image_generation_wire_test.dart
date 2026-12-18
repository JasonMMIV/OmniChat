// Synchronous image wire routing: host whitelist, per-provider request bodies,
// response normalization, tool error mapping and model-id inference.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;

import 'package:OmniChat/core/models/token_usage.dart';
import 'package:OmniChat/core/providers/model_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/api/image_generation_result.dart';
import 'package:OmniChat/core/services/api/image_generation_wire.dart';
import 'package:OmniChat/core/services/api/stream_retry_policy.dart';

ProviderConfig _cfg(
  String baseUrl, {
  Map<String, dynamic> overrides = const <String, dynamic>{},
}) => ProviderConfig(
  id: 'wire-test',
  enabled: true,
  name: 'wire-test',
  apiKey: 'test-key',
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
  modelOverrides: overrides,
);

const Map<String, String> _headers = <String, String>{
  'Authorization': 'Bearer test-key',
  'Content-Type': 'application/json',
};

String _dataUri(String mime, List<int> bytes) =>
    'data:$mime;base64,${base64Encode(bytes)}';

void main() {
  group('resolve (host whitelist only)', () {
    test('official hosts map to their wire', () {
      expect(
        ImageGenerationWire.resolve(
          _cfg('https://openrouter.ai/api/v1'),
          'seedream',
        ),
        ImageWire.openRouter,
      );
      expect(
        ImageGenerationWire.resolve(_cfg('https://api.x.ai/v1'), 'grok'),
        ImageWire.xai,
      );
      expect(
        ImageGenerationWire.resolve(
          _cfg('https://ark.cn-beijing.volces.com/api/v3'),
          'seedream',
        ),
        ImageWire.ark,
      );
      expect(
        ImageGenerationWire.resolve(
          _cfg('https://dashscope.aliyuncs.com/compatible-mode/v1'),
          'qwen-image-2',
        ),
        ImageWire.dashscopeQwen,
      );
      expect(
        ImageGenerationWire.resolve(
          _cfg('https://dashscope-intl.aliyuncs.com/compatible-mode/v1'),
          'qwen-image-2',
        ),
        ImageWire.dashscopeQwen,
      );
    });

    test('relays and look-alike hosts stay on the OpenAI wire', () {
      for (final base in <String>[
        'https://example.com/v1',
        'https://my-x.ai.example.com/v1',
        'https://x.ai.evil.com/v1',
        'https://notx.ai/v1',
        'https://openrouter.ai.example.com/api/v1',
        'https://ark.cn-beijing.volces.com.evil.com/api/v3',
        'http://api.x.ai/v1',
        'http://openrouter.ai/api/v1',
        'http://ark.cn-beijing.volces.com/api/v3',
        'http://dashscope.aliyuncs.com/compatible-mode/v1',
      ]) {
        expect(
          ImageGenerationWire.resolve(_cfg(base), 'grok-imagine-image'),
          ImageWire.openai,
          reason: base,
        );
      }
    });

    test('DashScope needs the compatible-mode / native path and a qwen id', () {
      expect(
        ImageGenerationWire.resolve(
          _cfg('https://dashscope.aliyuncs.com/other/v1'),
          'qwen-image-2',
        ),
        ImageWire.openai,
      );
      expect(
        ImageGenerationWire.resolve(
          _cfg('https://dashscope.aliyuncs.com/compatible-mode/v1'),
          'gpt-image-1',
        ),
        ImageWire.openai,
      );
      // A non-443 port cannot derive the native endpoint; keep OpenAI wire.
      expect(
        ImageGenerationWire.resolve(
          _cfg('https://dashscope.aliyuncs.com:8443/compatible-mode/v1'),
          'qwen-image-2',
        ),
        ImageWire.openai,
      );
      // Credentials in the URL are never an official endpoint.
      expect(
        ImageGenerationWire.resolve(
          _cfg('https://user:pass@api.x.ai/v1'),
          'grok',
        ),
        ImageWire.openai,
      );
    });
  });

  group('endpoints', () {
    test('xAI/OpenRouter join the base without doubling slashes', () {
      expect(
        ImageGenerationWire.endpoint(
          _cfg('https://api.x.ai/v1/'),
          ImageWire.xai,
        ).toString(),
        'https://api.x.ai/v1/images/generations',
      );
      expect(
        ImageGenerationWire.endpoint(
          _cfg('https://openrouter.ai/api/v1'),
          ImageWire.openRouter,
        ).toString(),
        'https://openrouter.ai/api/v1/images',
      );
    });

    test('Ark appends /api/v3 when the base URL omits it', () {
      expect(
        ImageGenerationWire.endpoint(
          _cfg('https://ark.cn-beijing.volces.com'),
          ImageWire.ark,
        ).toString(),
        'https://ark.cn-beijing.volces.com/api/v3/images/generations',
      );
      expect(
        ImageGenerationWire.endpoint(
          _cfg('https://ark.cn-beijing.volces.com/api/v3/'),
          ImageWire.ark,
        ).toString(),
        'https://ark.cn-beijing.volces.com/api/v3/images/generations',
      );
    });

    test(
      'DashScope derives the native multimodal endpoint on the same host',
      () {
        expect(
          ImageGenerationWire.endpoint(
            _cfg('https://dashscope-intl.aliyuncs.com/compatible-mode/v1'),
            ImageWire.dashscopeQwen,
          ).toString(),
          'https://dashscope-intl.aliyuncs.com/api/v1/services/aigc/'
          'multimodal-generation/generation',
        );
        // A custom relay (unsupported host) never derives the endpoint.
        expect(
          ImageGenerationWire.endpoint(
            _cfg('https://dashscope.example.com/compatible-mode/v1'),
            ImageWire.dashscopeQwen,
          ),
          isNull,
        );
      },
    );
  });

  group('request bodies', () {
    test('xAI omits size, sends n:1 and aspect_ratio', () {
      final body = ImageGenerationWire.buildBody(
        _cfg('https://api.x.ai/v1'),
        'grok-imagine-image',
        'a cat',
        wire: ImageWire.xai,
        aspectRatio: '16:9',
      );
      expect(body['model'], 'grok-imagine-image');
      expect(body['prompt'], 'a cat');
      expect(body['n'], 1);
      expect(body['aspect_ratio'], '16:9');
      expect(body.containsKey('size'), isFalse);
    });

    test('xAI edits use a single image_url or an images array', () {
      final single = ImageGenerationWire.buildBody(
        _cfg('https://api.x.ai/v1'),
        'grok-imagine-image',
        'edit',
        wire: ImageWire.xai,
        sources: <ImageWireSource>[
          ImageWireSource(_dataUri('image/png', <int>[1, 2, 3])),
        ],
      );
      expect(single['image'], <String, dynamic>{
        'type': 'image_url',
        'url': _dataUri('image/png', <int>[1, 2, 3]),
      });

      final multiple = ImageGenerationWire.buildBody(
        _cfg('https://api.x.ai/v1'),
        'grok-imagine-image',
        'edit',
        wire: ImageWire.xai,
        sources: <ImageWireSource>[
          ImageWireSource(_dataUri('image/png', <int>[1])),
          ImageWireSource('https://example.com/source.png'),
        ],
      );
      expect((multiple['images'] as List), hasLength(2));
      expect(multiple.containsKey('image'), isFalse);
    });

    test('Ark sends image as a string or array and response_format url', () {
      final single = ImageGenerationWire.buildBody(
        _cfg('https://ark.cn-beijing.volces.com/api/v3'),
        'doubao-seedream-4-0',
        'a cat',
        wire: ImageWire.ark,
        aspectRatio: '1:1',
        sources: <ImageWireSource>[
          ImageWireSource('https://example.com/a.png'),
        ],
      );
      expect(single['response_format'], 'url');
      expect(single['image'], 'https://example.com/a.png');
      expect(single['size'], '2048x2048');

      final multiple = ImageGenerationWire.buildBody(
        _cfg('https://ark.cn-beijing.volces.com/api/v3'),
        'doubao-seedream-4-0',
        'a cat',
        wire: ImageWire.ark,
        aspectRatio: 'auto',
        sources: <ImageWireSource>[
          ImageWireSource('https://example.com/a.png'),
          ImageWireSource('https://example.com/b.png'),
        ],
      );
      expect(multiple['image'], <String>[
        'https://example.com/a.png',
        'https://example.com/b.png',
      ]);
      expect(multiple.containsKey('size'), isFalse);
    });

    test('DashScope wraps images and prompt in input.messages', () {
      final body = ImageGenerationWire.buildBody(
        _cfg('https://dashscope.aliyuncs.com/compatible-mode/v1'),
        'qwen-image-2.0',
        'a cat',
        wire: ImageWire.dashscopeQwen,
        aspectRatio: '1:1',
        sources: <ImageWireSource>[
          ImageWireSource('https://example.com/a.png'),
        ],
      );
      expect(body['model'], 'qwen-image-2.0');
      final input = body['input'] as Map<String, dynamic>;
      final messages = input['messages'] as List;
      final content = (messages.single as Map)['content'] as List;
      expect(content.first, <String, dynamic>{
        'image': 'https://example.com/a.png',
      });
      expect(content.last, <String, dynamic>{'text': 'a cat'});
      expect((body['parameters'] as Map)['n'], 1);
      expect((body['parameters'] as Map)['size'], '1344*1344');
    });

    test('legacy qwen-image keeps the fixed DashScope size table', () {
      final body = ImageGenerationWire.buildBody(
        _cfg('https://dashscope.aliyuncs.com/compatible-mode/v1'),
        'qwen-image',
        'a cat',
        wire: ImageWire.dashscopeQwen,
        aspectRatio: '16:9',
      );
      expect((body['parameters'] as Map)['size'], '1664*928');
    });

    test('modern qwen-image uses the area-preserving imageDimensions', () {
      final body = ImageGenerationWire.buildBody(
        _cfg('https://dashscope.aliyuncs.com/compatible-mode/v1'),
        'qwen-image-2.0',
        'a cat',
        wire: ImageWire.dashscopeQwen,
        aspectRatio: '16:9',
      );
      expect((body['parameters'] as Map)['size'], '1792*1008');
    });

    test('legacy qwen-image does not alias 2:3/3:2 to another ratio', () {
      for (final ratio in <String>['2:3', '3:2']) {
        final body = ImageGenerationWire.buildBody(
          _cfg('https://dashscope.aliyuncs.com/compatible-mode/v1'),
          'qwen-image',
          'a cat',
          wire: ImageWire.dashscopeQwen,
          aspectRatio: ratio,
        );
        expect(
          (body['parameters'] as Map).containsKey('size'),
          isFalse,
          reason: ratio,
        );
      }
    });

    test('OpenRouter uses input_references and never sends resolution', () {
      final body = ImageGenerationWire.buildBody(
        _cfg('https://openrouter.ai/api/v1'),
        'bytedance-seed/seedream-3',
        'a cat',
        wire: ImageWire.openRouter,
        aspectRatio: '3:4',
        sources: <ImageWireSource>[
          ImageWireSource('https://example.com/a.png'),
        ],
      );
      expect(body['response_format'], 'url');
      expect(body['aspect_ratio'], '3:4');
      expect(body.containsKey('resolution'), isFalse);
      expect(body['input_references'], <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'image_url',
          'image_url': <String, dynamic>{'url': 'https://example.com/a.png'},
        },
      ]);
    });

    test('custom body merges last and wins', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response('{"data":[]}', 200);
      });
      final cfg = _cfg(
        'https://api.x.ai/v1',
        overrides: <String, dynamic>{
          'grok-imagine-image': <String, dynamic>{
            'body': <Map<String, String>>[
              <String, String>{'key': 'aspect_ratio', 'value': '9:16'},
              <String, String>{'key': 'custom_flag', 'value': 'true'},
            ],
          },
        },
      );

      await ImageGenerationWire.send(
        client,
        cfg,
        'grok-imagine-image',
        'a cat',
        headers: _headers,
        aspectRatio: '16:9',
      );

      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect(body['aspect_ratio'], '9:16');
      expect(body['custom_flag'], isTrue);
    });
  });

  group('send', () {
    test('xAI posts the native path and returns the decoded body', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <Map<String, dynamic>>[
              <String, dynamic>{'url': 'https://cdn.example.com/a.png'},
            ],
            'usage': <String, dynamic>{'input_tokens': 4, 'output_tokens': 6},
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });

      final response = await ImageGenerationWire.send(
        client,
        _cfg('https://api.x.ai/v1'),
        'grok-imagine-image',
        'a cat',
        headers: _headers,
        aspectRatio: '1:1',
      );

      expect(seen!.method, 'POST');
      expect(seen!.url.toString(), 'https://api.x.ai/v1/images/generations');
      expect(seen!.headers['Authorization'], 'Bearer test-key');
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect(body['model'], 'grok-imagine-image');
      expect(body.containsKey('size'), isFalse);
      expect(response['data'], isNotEmpty);
    });

    test('OpenRouter posts /images with input_references', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          '{"data":[{"url":"data:image/png;base64,AA=="}]}',
          200,
        );
      });

      await ImageGenerationWire.send(
        client,
        _cfg('https://openrouter.ai/api/v1'),
        'x-ai/grok-imagine-image',
        'a cat',
        headers: _headers,
        sources: <ImageWireSource>[
          ImageWireSource('https://example.com/a.png'),
        ],
      );

      expect(seen!.url.toString(), 'https://openrouter.ai/api/v1/images');
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect((body['input_references'] as List), hasLength(1));
    });

    test('DashScope posts the derived multimodal endpoint', () async {
      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          '{"output":{"choices":[{"message":{"content":[{"image":'
          '"https://dashscope-result.oss.example.com/a.png"}]}}]}}',
          200,
        );
      });

      await ImageGenerationWire.send(
        client,
        _cfg('https://dashscope.aliyuncs.com/compatible-mode/v1'),
        'qwen-image-2.0',
        'a cat',
        headers: _headers,
      );

      expect(
        seen!.url.path,
        '/api/v1/services/aigc/multimodal-generation/generation',
      );
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect(body['model'], 'qwen-image-2.0');
    });

    test('DashScope wan* fails fast with a readable code', () async {
      var called = false;
      final client = MockClient((request) async {
        called = true;
        return http.Response('{}', 200);
      });

      await expectLater(
        ImageGenerationWire.send(
          client,
          _cfg('https://dashscope.aliyuncs.com/compatible-mode/v1'),
          'wan2.6-image',
          'a cat',
          headers: _headers,
        ),
        throwsA(
          isA<ImageToolException>().having(
            (error) => error.code,
            'code',
            'image_wire_unsupported',
          ),
        ),
      );
      expect(called, isFalse);
    });

    test('legacy qwen-image rejects an unsupported explicit ratio', () async {
      var called = false;
      final client = MockClient((request) async {
        called = true;
        return http.Response('{}', 200);
      });

      await expectLater(
        ImageGenerationWire.send(
          client,
          _cfg('https://dashscope.aliyuncs.com/compatible-mode/v1'),
          'qwen-image',
          'a cat',
          headers: _headers,
          aspectRatio: '2:3',
        ),
        throwsA(
          isA<ImageToolException>().having(
            (error) => error.code,
            'code',
            'option_not_supported',
          ),
        ),
      );
      expect(called, isFalse);
    });

    test('non-2xx throws ApiHttpException for the L1 policy', () async {
      final client = MockClient((request) async {
        return http.Response('insufficient balance', 402);
      });
      await expectLater(
        ImageGenerationWire.send(
          client,
          _cfg('https://openrouter.ai/api/v1'),
          'bytedance-seed/seedream-3',
          'a cat',
          headers: _headers,
        ),
        throwsA(
          isA<ApiHttpException>().having(
            (error) => error.statusCode,
            'statusCode',
            402,
          ),
        ),
      );
    });
  });

  group('tool error mapping', () {
    test('401/403 become image_auth_expired, 402 image_quota_exhausted', () {
      expect(
        ImageGenerationWire.toolErrorFor(ApiHttpException(401, 'unauthorized'))
            ?.code,
        'image_auth_expired',
      );
      expect(
        ImageGenerationWire.toolErrorFor(ApiHttpException(403, 'forbidden'))
            ?.code,
        'image_auth_expired',
      );
      expect(
        ImageGenerationWire.toolErrorFor(
          ApiHttpException(402, 'insufficient balance'),
        )?.code,
        'image_quota_exhausted',
      );
      expect(
        ImageGenerationWire.toolErrorFor(ApiHttpException(500, 'boom')),
        isNull,
      );
      expect(
        ImageGenerationWire.toolErrorFor(TimeoutException('slow'))?.code,
        'image_task_timeout',
      );
    });
  });

  group('response parsing', () {
    test('data[] base64 and url, with usage', () {
      final parsed = ImageGenerationWire.parse(<String, dynamic>{
        'data': <Map<String, dynamic>>[
          <String, dynamic>{'b64_json': 'AAAA', 'media_type': 'image/webp'},
          <String, dynamic>{'url': 'https://cdn.example.com/b.png'},
        ],
        'usage': <String, dynamic>{
          'prompt_tokens': 3,
          'completion_tokens': 5,
          'total_tokens': 8,
        },
      });
      expect(parsed.items, hasLength(2));
      expect(parsed.items.first.base64Data, 'AAAA');
      expect(parsed.items.first.mime, 'image/webp');
      expect(parsed.items.last.url, 'https://cdn.example.com/b.png');
      expect(parsed.usage?.totalTokens, 8);
    });

    test('SiliconFlow images[].url is accepted', () {
      final parsed = ImageGenerationWire.parse(<String, dynamic>{
        'images': <Map<String, dynamic>>[
          <String, dynamic>{'url': 'https://cdn.example.com/sf.png'},
        ],
      });
      expect(parsed.items.single.url, 'https://cdn.example.com/sf.png');
    });

    test('DashScope output.choices[].message.content[].image', () {
      final parsed = ImageGenerationWire.parse(<String, dynamic>{
        'output': <String, dynamic>{
          'choices': <Map<String, dynamic>>[
            <String, dynamic>{
              'message': <String, dynamic>{
                'content': <Map<String, dynamic>>[
                  <String, dynamic>{'image': 'https://cdn.example.com/q.png'},
                ],
              },
            },
          ],
        },
      });
      expect(parsed.items.single.url, 'https://cdn.example.com/q.png');
    });

    test('DashScope output.results[].url is accepted', () {
      final parsed = ImageGenerationWire.parse(<String, dynamic>{
        'output': <String, dynamic>{
          'results': <Map<String, dynamic>>[
            <String, dynamic>{'url': 'https://cdn.example.com/r.png'},
          ],
        },
      });
      expect(parsed.items.single.url, 'https://cdn.example.com/r.png');
    });

    test('data: URLs are preserved for the fetcher', () {
      final parsed = ImageGenerationWire.parse(<String, dynamic>{
        'data': <Map<String, dynamic>>[
          <String, dynamic>{
            'url': _dataUri('image/png', <int>[1, 2, 3]),
          },
        ],
      });
      expect(parsed.items.single.url, startsWith('data:image/png;base64,'));
    });

    test('unknown shapes yield no items', () {
      expect(
        ImageGenerationWire.parse(<String, dynamic>{'foo': 1}).items,
        isEmpty,
      );
    });

    test('per-item Ark errors are surfaced instead of dropped', () {
      final parsed = ImageGenerationWire.parse(<String, dynamic>{
        'data': <Map<String, dynamic>>[
          <String, dynamic>{
            'error': <String, dynamic>{'message': 'content filtered'},
          },
        ],
      });
      expect(parsed.items.single.error, 'content filtered');
    });

    test('top-level provider errors throw image_task_failed', () {
      for (final body in <Map<String, dynamic>>[
        <String, dynamic>{
          'error': <String, dynamic>{'message': 'content filtered'},
        },
        <String, dynamic>{
          'code': 'DataInspectionFailed',
          'message': 'input rejected by moderation',
        },
      ]) {
        expect(
          () => ImageGenerationWire.parse(body),
          throwsA(
            isA<ImageToolException>()
                .having((e) => e.code, 'code', 'image_task_failed')
                .having((e) => e.detail, 'detail', isNotEmpty),
          ),
          reason: '$body',
        );
      }
    });
  });

  group('model identification', () {
    ModelInfo infer(String id) =>
        ModelRegistry.infer(ModelInfo(id: id, displayName: id));

    test('grok-imagine-image and seedream are image models', () {
      for (final id in <String>[
        'grok-imagine-image',
        'grok-imagine-image-pro',
        'seedream-4-0',
        'doubao-seedream-3-0',
        'qwen-image-2.0',
      ]) {
        final info = infer(id);
        expect(info.output, contains(Modality.image), reason: id);
        expect(info.input, contains(Modality.image), reason: id);
      }
    });

    test('grok-imagine-video is not treated as an image model', () {
      final info = infer('grok-imagine-video-1');
      expect(info.output, isNot(contains(Modality.image)));
    });

    test('isOpenAIImageOutputModel picks the new ids up', () {
      final cfg = _cfg('https://api.x.ai/v1');
      expect(
        ChatApiService.isOpenAIImageOutputModel(cfg, 'grok-imagine-image'),
        isTrue,
      );
      expect(
        ChatApiService.isOpenAIImageOutputModel(cfg, 'seedream-4-0'),
        isTrue,
      );
      expect(
        ChatApiService.isOpenAIImageOutputModel(cfg, 'grok-imagine-video-1'),
        isFalse,
      );
    });
  });

  group('generateImageForTool', () {
    test('text-to-image posts the xAI wire', () async {
      http.Request? seen;
      final png = img.encodePng(img.Image(width: 2, height: 2));
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <Map<String, dynamic>>[
              <String, dynamic>{'b64_json': base64Encode(png)},
            ],
          }),
          200,
        );
      });

      final payload = await ChatApiService.generateImageForTool(
        client,
        _cfg('https://api.x.ai/v1'),
        'grok-imagine-image',
        'a cat',
        aspectRatio: '1:1',
      );

      expect(seen!.url.toString(), 'https://api.x.ai/v1/images/generations');
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      expect(body['model'], 'grok-imagine-image');
      expect(body.containsKey('size'), isFalse);
      expect(payload.bytes, png);
      expect(payload.mime, 'image/png');
    });

    test('edits inline the source image as a Data URI', () async {
      final dir = await Directory.systemTemp.createTemp('omnichat_wire_edit_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });
      final source = File('${dir.path}/source.png');
      final png = img.encodePng(img.Image(width: 2, height: 2));
      await source.writeAsBytes(png);

      http.Request? seen;
      final client = MockClient((request) async {
        seen = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <Map<String, dynamic>>[
              <String, dynamic>{'b64_json': base64Encode(png)},
            ],
          }),
          200,
        );
      });

      final payload = await ChatApiService.generateImageForTool(
        client,
        _cfg('https://api.x.ai/v1'),
        'grok-imagine-image',
        'make it blue',
        imagePaths: <String>[source.path],
        aspectRatio: 'auto',
      );

      expect(seen!.url.toString(), 'https://api.x.ai/v1/images/edits');
      final body = jsonDecode(seen!.body) as Map<String, dynamic>;
      final image = body['image'] as Map<String, dynamic>;
      expect(image['type'], 'image_url');
      expect(image['url'], startsWith('data:image/png;base64,'));
      expect(body.containsKey('aspect_ratio'), isFalse);
      expect(payload.bytes, png);
    });

    test('a 402 maps to image_quota_exhausted', () async {
      final client = MockClient((request) async {
        return http.Response('insufficient balance', 402);
      });
      await expectLater(
        ChatApiService.generateImageForTool(
          client,
          _cfg('https://openrouter.ai/api/v1'),
          'bytedance-seed/seedream-3',
          'a cat',
        ),
        throwsA(
          isA<ImageToolException>().having(
            (error) => error.code,
            'code',
            'image_quota_exhausted',
          ),
        ),
      );
    });

    test('a 200 provider error maps to image_task_failed', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'error': <String, dynamic>{'message': 'content filtered'},
          }),
          200,
        );
      });
      await expectLater(
        ChatApiService.generateImageForTool(
          client,
          _cfg('https://api.x.ai/v1'),
          'grok-imagine-image',
          'a cat',
        ),
        throwsA(
          isA<ImageToolException>()
              .having((e) => e.code, 'code', 'image_task_failed')
              .having((e) => e.detail, 'detail', contains('content filtered')),
        ),
      );
    });

    test(
      'Ark mixed items skip an initial error and use the valid image',
      () async {
        final png = img.encodePng(img.Image(width: 2, height: 2));
        final client = MockClient((request) async {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'error': <String, dynamic>{'message': 'one item filtered'},
                },
                <String, dynamic>{'b64_json': base64Encode(png)},
              ],
            }),
            200,
          );
        });

        final payload = await ChatApiService.generateImageForTool(
          client,
          _cfg('https://ark.cn-beijing.volces.com/api/v3'),
          'doubao-seedream-4-0',
          'a cat',
        );
        expect(payload.bytes, png);
        expect(payload.mime, 'image/png');
      },
    );
  });

  group('usage', () {
    test('OpenAI-style and input/output naming both parse', () {
      expect(
        ImageGenerationWire.parseUsage(<String, dynamic>{
          'input_tokens': 2,
          'output_tokens': 3,
        })?.totalTokens,
        5,
      );
      expect(
        ImageGenerationWire.parseUsage(<String, dynamic>{
          'prompt_tokens': 2,
          'completion_tokens': 3,
          'total_tokens': 5,
        }),
        isA<TokenUsage>(),
      );
      expect(ImageGenerationWire.parseUsage('nope'), isNull);
    });
  });
}
