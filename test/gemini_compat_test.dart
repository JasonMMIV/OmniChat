// Gemini compatibility regression tests (P2-2A):
// - built-in tool / functionDeclarations coexistence matrix (Gemini 2.x vs 3+)
// - candidate-level MALFORMED_FUNCTION_CALL / blocked finishReason errors
// - proxy `/models` listing without supportedGenerationMethods
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/model_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/builtin_tools.dart';
import 'package:OmniChat/core/services/api/chat_api_service.dart';
import 'package:OmniChat/core/services/model_catalog/model_catalog_service.dart';
import 'package:OmniChat/core/services/model_list_metadata_cache.dart';

Map<String, dynamic> _geminiTextPayload(String text) => <String, dynamic>{
  'candidates': [
    {
      'content': {
        'role': 'model',
        'parts': [
          {'text': text},
        ],
      },
      'finishReason': 'STOP',
    },
  ],
  'usageMetadata': {
    'promptTokenCount': 1,
    'candidatesTokenCount': 1,
    'totalTokenCount': 2,
  },
};

Map<String, dynamic> _echoTool() => <String, dynamic>{
  'type': 'function',
  'function': <String, dynamic>{
    'name': 'echo',
    'description': 'Echo text',
    'parameters': <String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'text': <String, dynamic>{'type': 'string'},
      },
      'required': <String>['text'],
    },
  },
};

ProviderConfig _googleConfig(
  String baseUrl, {
  Map<String, dynamic>? modelOverrides,
}) => ProviderConfig(
  id: 'google-test',
  enabled: true,
  name: 'Google',
  apiKey: 'test-key',
  baseUrl: baseUrl,
  providerType: ProviderKind.google,
  modelOverrides: modelOverrides ?? const <String, dynamic>{},
);

class _GeminiServer {
  _GeminiServer({
    this.payload = const <String, dynamic>{},
    this.sse = false,
    this.sseFrames,
    this.modelsPayload,
  });

  final Map<String, dynamic> payload;
  final bool sse;
  final List<Map<String, dynamic>>? sseFrames;
  final Map<String, dynamic>? modelsPayload;
  final List<Map<String, dynamic>> bodies = <Map<String, dynamic>>[];
  late HttpServer server;
  late String baseUrl;

  Future<void> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    baseUrl = 'http://127.0.0.1:${server.port}';
    server.listen(_handle);
  }

  Future<void> stop() async {
    await server.close(force: true);
  }

  Future<void> _handle(HttpRequest req) async {
    final raw = await utf8.decoder.bind(req).join();
    Map<String, dynamic>? decoded;
    if (raw.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(raw) as Map<String, dynamic>;
      } catch (_) {}
    }
    if (req.uri.path.endsWith('/models') && modelsPayload != null) {
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(modelsPayload));
      await req.response.close();
      return;
    }
    if (decoded != null) bodies.add(decoded);
    if (sse) {
      req.response.headers.contentType = ContentType.parse('text/event-stream');
      final frames = sseFrames ?? <Map<String, dynamic>>[payload];
      for (final frame in frames) {
        req.response.write('data: ${jsonEncode(frame)}\n\n');
      }
    } else {
      req.response.headers.contentType = ContentType.json;
      req.response.write(jsonEncode(payload));
    }
    await req.response.close();
  }
}

bool _hasTool(Map<String, dynamic> tool, String key) => tool.containsKey(key);

void main() {
  setUp(() {
    final now = DateTime.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues(<String, Object>{
      ModelCatalogService.fetchedAtPrefsKey: now,
      ModelCatalogService.openCodeFetchedAtPrefsKey: now,
    });
  });

  group('Gemini built-in tools and function declarations', () {
    for (final stream in <bool>[false, true]) {
      final mode = stream ? 'stream' : 'non-stream';

      test(
        '$mode: Gemini 3+ mixes built-ins with function declarations in VALIDATED mode',
        () async {
          final server = _GeminiServer(
            sse: stream,
            payload: _geminiTextPayload('ok'),
          );
          await server.start();
          addTearDown(server.stop);
          const modelId = 'gemini-3-pro-preview';
          final config = _googleConfig(
            server.baseUrl,
            modelOverrides: <String, dynamic>{
              modelId: <String, dynamic>{
                'builtInTools': <String>[BuiltInToolNames.search],
              },
            },
          );

          final chunks = await ChatApiService.sendMessageStream(
            config: config,
            modelId: modelId,
            messages: const <Map<String, dynamic>>[
              {'role': 'user', 'content': 'hi'},
            ],
            tools: <Map<String, dynamic>>[_echoTool()],
            stream: stream,
            requestId: 'gemini-mixed-3-$mode',
          ).toList();
          expect(chunks, isNotEmpty);
          final body = server.bodies.single;
          final tools = (body['tools'] as List).cast<Map<String, dynamic>>();
          expect(tools.any((t) => _hasTool(t, 'google_search')), isTrue);
          expect(
            tools.any((t) => _hasTool(t, 'function_declarations')),
            isTrue,
          );
          final toolConfig = body['toolConfig'] as Map<String, dynamic>;
          final calling =
              toolConfig['function_calling_config'] as Map<String, dynamic>;
          expect(calling['mode'], 'VALIDATED');
          expect(toolConfig['include_server_side_tool_invocations'], isTrue);
        },
      );

      test(
        '$mode: Gemini 2.x excludes function declarations when built-in search exists',
        () async {
          final server = _GeminiServer(
            sse: stream,
            payload: _geminiTextPayload('ok'),
          );
          await server.start();
          addTearDown(server.stop);
          const modelId = 'gemini-2.5-pro';
          final config = _googleConfig(
            server.baseUrl,
            modelOverrides: <String, dynamic>{
              modelId: <String, dynamic>{
                'builtInTools': <String>[BuiltInToolNames.search],
              },
            },
          );

          await ChatApiService.sendMessageStream(
            config: config,
            modelId: modelId,
            messages: const <Map<String, dynamic>>[
              {'role': 'user', 'content': 'hi'},
            ],
            tools: <Map<String, dynamic>>[_echoTool()],
            stream: stream,
            requestId: 'gemini-mix-2-search-$mode',
          ).toList();
          final body = server.bodies.single;
          final tools = (body['tools'] as List).cast<Map<String, dynamic>>();
          expect(tools, hasLength(1));
          expect(_hasTool(tools.single, 'google_search'), isTrue);
          expect(
            tools.any((t) => _hasTool(t, 'function_declarations')),
            isFalse,
          );
        },
      );
    }

    test('Gemini 2.x code_execution is exclusive', () async {
      final server = _GeminiServer(payload: _geminiTextPayload('ok'));
      await server.start();
      addTearDown(server.stop);
      const modelId = 'gemini-2.5-flash';
      final config = _googleConfig(
        server.baseUrl,
        modelOverrides: <String, dynamic>{
          modelId: <String, dynamic>{
            'builtInTools': <String>[
              BuiltInToolNames.codeExecution,
              BuiltInToolNames.search,
            ],
          },
        },
      );

      await ChatApiService.sendMessageStream(
        config: config,
        modelId: modelId,
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'hi'},
        ],
        tools: <Map<String, dynamic>>[_echoTool()],
        stream: false,
        requestId: 'gemini-code-exec-2',
      ).toList();
      final body = server.bodies.single;
      final tools = (body['tools'] as List).cast<Map<String, dynamic>>();
      expect(tools, hasLength(1));
      expect(_hasTool(tools.single, 'code_execution'), isTrue);
      expect(body['toolConfig'], isNull);
    });

    test(
      'Gemini 3+ code_execution coexists with function declarations',
      () async {
        final server = _GeminiServer(payload: _geminiTextPayload('ok'));
        await server.start();
        addTearDown(server.stop);
        const modelId = 'gemini-3-flash';
        final config = _googleConfig(
          server.baseUrl,
          modelOverrides: <String, dynamic>{
            modelId: <String, dynamic>{
              'builtInTools': <String>[BuiltInToolNames.codeExecution],
            },
          },
        );

        await ChatApiService.sendMessageStream(
          config: config,
          modelId: modelId,
          messages: const <Map<String, dynamic>>[
            {'role': 'user', 'content': 'hi'},
          ],
          tools: <Map<String, dynamic>>[_echoTool()],
          stream: false,
          requestId: 'gemini-code-exec-3',
        ).toList();
        final body = server.bodies.single;
        final tools = (body['tools'] as List).cast<Map<String, dynamic>>();
        expect(tools.any((t) => _hasTool(t, 'code_execution')), isTrue);
        expect(tools.any((t) => _hasTool(t, 'function_declarations')), isTrue);
      },
    );

    test(
      'generateText Gemini built-in assembly follows the same matrix',
      () async {
        final server = _GeminiServer(payload: _geminiTextPayload('summary'));
        await server.start();
        addTearDown(server.stop);
        const modelId = 'gemini-3-pro';
        final config = _googleConfig(
          server.baseUrl,
          modelOverrides: <String, dynamic>{
            modelId: <String, dynamic>{
              'builtInTools': <String>[
                BuiltInToolNames.search,
                BuiltInToolNames.urlContext,
              ],
            },
          },
        );

        final text = await ChatApiService.generateText(
          config: config,
          modelId: modelId,
          prompt: 'summarize',
        );
        expect(text, 'summary');
        final body = server.bodies.single;
        final tools = (body['tools'] as List).cast<Map<String, dynamic>>();
        expect(tools.any((t) => _hasTool(t, 'google_search')), isTrue);
        expect(tools.any((t) => _hasTool(t, 'url_context')), isTrue);
      },
    );
  });

  group('Gemini candidate errors', () {
    for (final stream in <bool>[false, true]) {
      final mode = stream ? 'stream' : 'non-stream';

      test(
        '$mode: MALFORMED_FUNCTION_CALL throws with finishMessage',
        () async {
          final failed = <String, dynamic>{
            'candidates': <Map<String, dynamic>>[
              <String, dynamic>{
                'finishReason': 'MALFORMED_FUNCTION_CALL',
                'finishMessage': 'arguments truncated',
              },
            ],
          };
          final server = _GeminiServer(
            sse: stream,
            payload: failed,
            sseFrames: stream ? <Map<String, dynamic>>[failed] : null,
          );
          await server.start();
          addTearDown(server.stop);

          await expectLater(
            ChatApiService.sendMessageStream(
              config: _googleConfig(server.baseUrl),
              modelId: 'gemini-3-pro',
              messages: const <Map<String, dynamic>>[
                {'role': 'user', 'content': 'hi'},
              ],
              stream: stream,
              requestId: 'gemini-malformed-$mode',
            ).toList(),
            throwsA(
              isA<HttpException>().having(
                (e) => e.message,
                'message',
                allOf(
                  contains('Gemini function call failed'),
                  contains('MALFORMED_FUNCTION_CALL'),
                  contains('arguments truncated'),
                ),
              ),
            ),
          );
        },
      );

      test('$mode: blocked finishReason surfaces Response blocked', () async {
        final blocked = <String, dynamic>{
          'candidates': <Map<String, dynamic>>[
            <String, dynamic>{
              'finishReason': 'SAFETY',
              'finishMessage': 'policy',
            },
          ],
        };
        final server = _GeminiServer(
          sse: stream,
          payload: blocked,
          sseFrames: stream ? <Map<String, dynamic>>[blocked] : null,
        );
        await server.start();
        addTearDown(server.stop);

        await expectLater(
          ChatApiService.sendMessageStream(
            config: _googleConfig(server.baseUrl),
            modelId: 'gemini-3-pro',
            messages: const <Map<String, dynamic>>[
              {'role': 'user', 'content': 'hi'},
            ],
            stream: stream,
            requestId: 'gemini-blocked-$mode',
          ).toList(),
          throwsA(
            isA<HttpException>().having(
              (e) => e.message,
              'message',
              allOf(contains('Response blocked (SAFETY)'), contains('policy')),
            ),
          ),
        );
      });
    }

    test('streaming partial text followed by SAFETY still fails', () async {
      final server = _GeminiServer(
        sse: true,
        sseFrames: <Map<String, dynamic>>[
          <String, dynamic>{
            'candidates': <Map<String, dynamic>>[
              <String, dynamic>{
                'content': <String, dynamic>{
                  'role': 'model',
                  'parts': <Map<String, dynamic>>[
                    <String, dynamic>{'text': 'partial'},
                  ],
                },
              },
            ],
          },
          <String, dynamic>{
            'candidates': <Map<String, dynamic>>[
              <String, dynamic>{'finishReason': 'SAFETY'},
            ],
          },
        ],
      );
      await server.start();
      addTearDown(server.stop);

      await expectLater(
        ChatApiService.sendMessageStream(
          config: _googleConfig(server.baseUrl),
          modelId: 'gemini-3-pro',
          messages: const <Map<String, dynamic>>[
            {'role': 'user', 'content': 'hi'},
          ],
          stream: true,
          requestId: 'gemini-partial-blocked',
        ).toList(),
        throwsA(isA<HttpException>()),
      );
    });

    test('prompt feedback blockReason throws on empty candidates', () async {
      final server = _GeminiServer(
        payload: <String, dynamic>{
          'promptFeedback': <String, dynamic>{
            'blockReason': 'SAFETY',
            'blockReasonMessage': 'blocked prompt',
          },
        },
      );
      await server.start();
      addTearDown(server.stop);

      await expectLater(
        ChatApiService.sendMessageStream(
          config: _googleConfig(server.baseUrl),
          modelId: 'gemini-3-pro',
          messages: const <Map<String, dynamic>>[
            {'role': 'user', 'content': 'hi'},
          ],
          stream: false,
          requestId: 'gemini-prompt-blocked',
        ).toList(),
        throwsA(
          isA<HttpException>().having(
            (e) => e.message,
            'message',
            contains('Prompt blocked (SAFETY)'),
          ),
        ),
      );
    });
  });

  group('Gemini image models', () {
    test('chat path adds imageConfig and NB3 modalities', () async {
      final server = _GeminiServer(payload: _geminiTextPayload('ok'));
      await server.start();
      addTearDown(server.stop);
      const modelId = 'gemini-nano-banana-3';
      final config = _googleConfig(
        server.baseUrl,
        modelOverrides: <String, dynamic>{
          modelId: <String, dynamic>{
            'input': <String>['text', 'image'],
            'output': <String>['image'],
            'imageSize': '4K',
            'imageBackground': 'transparent',
            'imageFormat': 'png',
          },
        },
      );

      await ChatApiService.sendMessageStream(
        config: config,
        modelId: modelId,
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'draw a cat'},
        ],
        imageAspectRatio: '16:9',
        stream: false,
        requestId: 'gemini-image-body',
      ).toList();

      final body = server.bodies.single;
      final gen = body['generationConfig'] as Map<String, dynamic>;
      expect(gen['responseModalities'], <String>['IMAGE']);
      final imageConfig = gen['imageConfig'] as Map<String, dynamic>;
      expect(imageConfig['aspectRatio'], '16:9');
      expect(imageConfig['imageSize'], '4K');
      expect(imageConfig['background'], 'TRANSPARENT');
      expect((gen['responseFormat'] as Map)['image']['mimeType'], 'IMAGE_PNG');
    });

    test('stream path adds imageConfig and saves the inline image', () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'omnichat-gemini-stream-',
      );
      final previousPathProvider = PathProviderPlatform.instance;
      PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
      addTearDown(() async {
        PathProviderPlatform.instance = previousPathProvider;
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });

      final png = img.encodePng(img.Image(width: 2, height: 2));
      final server = _GeminiServer(
        sse: true,
        payload: <String, dynamic>{
          'candidates': <Map<String, dynamic>>[
            <String, dynamic>{
              'content': <String, dynamic>{
                'role': 'model',
                'parts': <Map<String, dynamic>>[
                  <String, dynamic>{
                    'inlineData': <String, dynamic>{
                      'mimeType': 'image/png',
                      'data': base64Encode(png),
                    },
                  },
                ],
              },
              'finishReason': 'STOP',
            },
          ],
        },
      );
      await server.start();
      addTearDown(server.stop);

      const modelId = 'gemini-nano-banana-3';
      final config = _googleConfig(
        server.baseUrl,
        modelOverrides: <String, dynamic>{
          modelId: <String, dynamic>{
            'input': <String>['text', 'image'],
            'output': <String>['image'],
            'imageSize': '2K',
            'imageBackground': 'transparent',
            'imageFormat': 'png',
          },
        },
      );

      final chunks = await ChatApiService.sendMessageStream(
        config: config,
        modelId: modelId,
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'draw a cat'},
        ],
        imageAspectRatio: '1:1',
        stream: true,
        requestId: 'gemini-image-stream',
      ).toList();

      final gen =
          server.bodies.single['generationConfig'] as Map<String, dynamic>;
      expect(gen['responseModalities'], <String>['IMAGE']);
      final imageConfig = gen['imageConfig'] as Map<String, dynamic>;
      expect(imageConfig['aspectRatio'], '1:1');
      expect(imageConfig['imageSize'], '2K');
      expect(imageConfig['background'], 'TRANSPARENT');
      expect((gen['responseFormat'] as Map)['image']['mimeType'], 'IMAGE_PNG');
      expect(chunks.any((c) => c.content.contains('![image](')), isTrue);
    });
  });

  group('Gemini proxy model list', () {
    test('keeps rows without supportedGenerationMethods and embedContent-only rows', () async {
      final server = _GeminiServer(
        modelsPayload: <String, dynamic>{
          'models': <Map<String, dynamic>>[
            <String, dynamic>{
              'name': 'models/proxy-chat',
              'displayName': 'Proxy Chat',
            },
            <String, dynamic>{
              'name': 'models/proxy-embed',
              'displayName': 'Proxy Embed',
              'supportedGenerationMethods': <String>['embedContent'],
            },
            <String, dynamic>{
              'name': 'models/proxy-count-only',
              'displayName': 'Count Only',
              'supportedGenerationMethods': <String>['countTokens'],
            },
            <String, dynamic>{
              'name': 'models/proxy-generate',
              'displayName': 'Proxy Generate',
              'supportedGenerationMethods': <String>[
                'generateContent',
                'embedContent',
              ],
            },
          ],
        },
      );
      await server.start();
      addTearDown(server.stop);

      final previousCache = ModelListMetadataCache.instance;
      final tempDir = await Directory.systemTemp.createTemp(
        'omnichat-gemini-list-',
      );
      addTearDown(() async {
        ModelListMetadataCache.instance = previousCache;
        if (await tempDir.exists()) await tempDir.delete(recursive: true);
      });
      ModelListMetadataCache.instance = ModelListMetadataCache(
        cacheDirectoryLoader: () async => tempDir,
      );
      await ModelListMetadataCache.instance.ensureLoaded();

      final models = await ProviderManager.listModels(
        _googleConfig(server.baseUrl),
      );
      final byId = <String, ModelInfo>{for (final m in models) m.id: m};
      expect(
        byId.keys,
        containsAll(<String>['proxy-chat', 'proxy-embed', 'proxy-generate']),
      );
      expect(byId.containsKey('proxy-count-only'), isFalse);
      expect(byId['proxy-chat']!.displayName, 'Proxy Chat');
      expect(byId['proxy-chat']!.type, ModelType.chat);
      expect(byId['proxy-embed']!.type, ModelType.embedding);
      expect(byId['proxy-generate']!.type, ModelType.chat);
    });
  });

  group('Gemini YouTube file_data', () {
    test('Vertex carries the video mime type', () {
      final parts = ChatApiService.debugGeminiYouTubeFileDataParts(<String>[
        'https://www.youtube.com/watch?v=abc',
      ], vertexAI: true);
      expect(parts, <Map<String, dynamic>>[
        <String, dynamic>{
          'file_data': <String, dynamic>{
            'file_uri': 'https://www.youtube.com/watch?v=abc',
            'mime_type': 'video/*',
          },
        },
      ]);
    });

    test('Developer API keeps the legacy shape and order', () {
      final parts = ChatApiService.debugGeminiYouTubeFileDataParts(<String>[
        'https://youtu.be/a',
        'https://youtu.be/b',
      ], vertexAI: false);
      expect(parts, <Map<String, dynamic>>[
        <String, dynamic>{
          'file_data': <String, dynamic>{'file_uri': 'https://youtu.be/a'},
        },
        <String, dynamic>{
          'file_data': <String, dynamic>{'file_uri': 'https://youtu.be/b'},
        },
      ]);
    });

    // Locks the call site, not just the helper: a regression that drops the
    // YouTube ingestion branch would otherwise keep the two tests above green.
    // (Vertex cannot be exercised end-to-end without a service-account token.)
    test('non-Vertex request body carries the bare file_data part', () async {
      final server = _GeminiServer(payload: _geminiTextPayload('ok'));
      await server.start();
      addTearDown(server.stop);
      const modelId = 'gemini-3-pro';
      final config = _googleConfig(
        server.baseUrl,
        modelOverrides: <String, dynamic>{
          modelId: <String, dynamic>{
            'builtInTools': <String>[BuiltInToolNames.youtube],
          },
        },
      );

      await ChatApiService.sendMessageStream(
        config: config,
        modelId: modelId,
        messages: const <Map<String, dynamic>>[
          {
            'role': 'user',
            'content': 'summarize https://www.youtube.com/watch?v=abc',
          },
        ],
        stream: false,
        requestId: 'gemini-youtube-body',
      ).toList();

      final body = server.bodies.single;
      final contents = (body['contents'] as List).cast<Map<String, dynamic>>();
      final parts = (contents.last['parts'] as List)
          .cast<Map<String, dynamic>>();
      final fileParts = parts.where((p) => p['file_data'] is Map).toList();
      expect(fileParts, hasLength(1));
      final fileData = fileParts.single['file_data'] as Map<String, dynamic>;
      expect(fileData['file_uri'], 'https://www.youtube.com/watch?v=abc');
      expect(fileData.containsKey('mime_type'), isFalse);
    });
  });
}

class _FakePathProviderPlatform extends PathProviderPlatform {
  _FakePathProviderPlatform(this.path);

  final String path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getApplicationCachePath() async => '$path/cache';

  @override
  Future<String?> getTemporaryPath() async => '$path/tmp';
}
