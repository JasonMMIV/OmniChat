// Gateway `/models` metadata parse/cache/infer regression tests (P2-3).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/model_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/model_catalog/model_catalog_service.dart';
import 'package:OmniChat/core/services/model_list_metadata_cache.dart';

ProviderConfig _cfg({
  String id = 'gw',
  String baseUrl = 'https://gateway.example/v1',
  String apiKey = 'secret-key-1',
  bool? proxyEnabled,
  String? proxyHost,
  String? proxyPort,
  String? proxyUsername,
  String? proxyPassword,
  Map<String, dynamic> modelOverrides = const <String, dynamic>{},
}) => ProviderConfig(
  id: id,
  enabled: true,
  name: id,
  apiKey: apiKey,
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
  proxyEnabled: proxyEnabled,
  proxyHost: proxyHost,
  proxyPort: proxyPort,
  proxyUsername: proxyUsername,
  proxyPassword: proxyPassword,
  modelOverrides: modelOverrides,
);

void main() {
  group('parseModelListMetadata', () {
    test('parses OpenRouter fields', () {
      final metadata = parseModelListMetadata(<String, dynamic>{
        'id': 'openai/gpt-x',
        'context_length': 200000,
        'top_provider': <String, dynamic>{
          'max_completion_tokens': 8192,
          'context_length': 999999,
        },
        'architecture': <String, dynamic>{
          'input_modalities': <String>['text', 'image', 'file'],
          'output_modalities': <String>['text'],
        },
        'supported_parameters': <String>[
          'tools',
          'tool_choice',
          'reasoning',
          'temperature',
        ],
        'pricing': <String, dynamic>{'prompt': '0.000001'},
        'description': 'ignored',
      }, host: 'openrouter.ai');
      expect(metadata, isNotNull);
      expect(metadata!.contextWindow, 200000);
      expect(metadata.maxOutput, 8192);
      expect(metadata.inputModalities, <String>{'text', 'image', 'pdf'});
      expect(metadata.outputModalities, <String>{'text'});
      expect(metadata.toolCall, isTrue);
      expect(metadata.reasoning, isTrue);
    });

    test('parses Vercel/generic fields', () {
      final metadata = parseModelListMetadata(<String, dynamic>{
        'context_window': 128000,
        'max_output_tokens': 16384,
        'modalities': <String, dynamic>{
          'input': <String>['text', 'image'],
          'output': <String>['text'],
        },
        'capabilities': <String, dynamic>{'tool_call': true, 'reasoning': true},
      });
      expect(metadata, isNotNull);
      expect(metadata!.contextWindow, 128000);
      expect(metadata.maxOutput, 16384);
      expect(metadata.inputModalities, <String>{'text', 'image'});
      expect(metadata.outputModalities, <String>{'text'});
      expect(metadata.toolCall, isTrue);
      expect(metadata.reasoning, isTrue);
    });

    test('parses generic token/modal/capability variants', () {
      final metadata = parseModelListMetadata(<String, dynamic>{
        'context_length': 64000,
        'max_completion_tokens': 4096,
        'input_modalities': <String>['text', 'audio'],
        'output_modalities': <String>['text'],
        'capabilities': <String, dynamic>{'tools': false, 'reasoning': false},
      });
      expect(metadata, isNotNull);
      expect(metadata!.contextWindow, 64000);
      expect(metadata.maxOutput, 4096);
      expect(metadata.inputModalities, <String>{'text', 'audio'});
      expect(metadata.toolCall, isFalse);
      expect(metadata.reasoning, isFalse);

      final second = parseModelListMetadata(<String, dynamic>{
        'max_input_tokens': 32000,
        'supported_parameters': <String>['tools'],
        'input_modalities': <String>['text', 'video'],
      });
      expect(second, isNotNull);
      expect(second!.contextWindow, 32000);
      expect(second.toolCall, isTrue);
      expect(second.reasoning, isFalse);
      expect(second.inputModalities, <String>{'text', 'video'});
    });

    test('returns null when no usable metadata exists', () {
      expect(parseModelListMetadata(<String, dynamic>{}), isNull);
      expect(
        parseModelListMetadata(<String, dynamic>{
          'pricing': <String, dynamic>{'prompt': 1},
          'description': 'noise',
        }),
        isNull,
      );
    });

    test(
      'strict types: rejects strings, booleans and malformed modality lists',
      () {
        final metadata = parseModelListMetadata(<String, dynamic>{
          'context_length': '128000',
          'context_window': true,
          'max_output_tokens': '4096',
          'max_completion_tokens': -1,
          'input_modalities': 'text',
          'output_modalities': <dynamic>['text', 42, 'unknown-kind'],
          'capabilities': <String, dynamic>{'tools': 'yes'},
          'supported_parameters': 7,
        });
        // Only valid string modality entries survive; no numeric fields.
        expect(metadata, isNotNull);
        expect(metadata!.contextWindow, isNull);
        expect(metadata.maxOutput, isNull);
        expect(metadata.inputModalities, isNull);
        expect(metadata.outputModalities, <String>{'text'});
        expect(metadata.toolCall, isNull);
        expect(metadata.reasoning, isNull);
      },
    );
  });

  group('ModelListMetadataCache', () {
    late Directory tempDir;
    late ModelListMetadataCache cache;
    late ModelListMetadataCache previous;

    setUp(() async {
      previous = ModelListMetadataCache.instance;
      tempDir = await Directory.systemTemp.createTemp('omnichat-meta-');
      cache = ModelListMetadataCache(cacheDirectoryLoader: () async => tempDir);
      await cache.ensureLoaded();
    });

    tearDown(() async {
      ModelListMetadataCache.instance = previous;
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('persists parsed metadata and reloads it', () async {
      final cfg = _cfg();
      final commit = await cache.startRefresh(cfg);
      await commit(<ModelListRow>[
        ModelListRow(
          id: 'model-a',
          raw: <String, dynamic>{
            'context_length': 128000,
            'top_provider': <String, dynamic>{'max_completion_tokens': 8192},
            'architecture': <String, dynamic>{
              'input_modalities': <String>['text', 'image'],
            },
            'supported_parameters': <String>['tools', 'reasoning'],
          },
        ),
        ModelListRow(
          id: 'model-no-meta',
          raw: <String, dynamic>{'description': 'ignored'},
        ),
      ]);

      final file = File(
        '${tempDir.path}${Platform.pathSeparator}${ModelListMetadataCache.cacheFileName}',
      );
      expect(await file.exists(), isTrue);
      final rawFile = await file.readAsString();
      expect(rawFile.contains('secret-key-1'), isFalse);
      expect(rawFile.contains('gateway.example'), isFalse);

      final reloaded = ModelListMetadataCache(
        cacheDirectoryLoader: () async => tempDir,
      );
      await reloaded.ensureLoaded();
      final meta = reloaded.lookup(cfg, 'model-a');
      expect(meta, isNotNull);
      expect(meta!.contextWindow, 128000);
      expect(meta.maxOutput, 8192);
      expect(meta.inputModalities, <String>{'text', 'image'});
      expect(meta.toolCall, isTrue);
      expect(meta.reasoning, isTrue);
      expect(reloaded.lookup(cfg, 'model-no-meta'), isNull);
    });

    test('scope invalidation: baseUrl/apiKey/proxy changes miss', () async {
      final cfg = _cfg();
      final commit = await cache.startRefresh(cfg);
      await commit(<ModelListRow>[
        ModelListRow(
          id: 'model-a',
          raw: <String, dynamic>{'context_length': 100000},
        ),
      ]);
      expect(cache.lookup(cfg, 'model-a'), isNotNull);

      expect(
        cache.lookup(_cfg(baseUrl: 'https://other.example/v1'), 'model-a'),
        isNull,
      );
      expect(cache.lookup(_cfg(apiKey: 'secret-key-2'), 'model-a'), isNull);
      expect(
        cache.lookup(
          _cfg(proxyEnabled: true, proxyHost: '127.0.0.1', proxyPort: '8080'),
          'model-a',
        ),
        isNull,
      );
      expect(cache.lookup(_cfg(), 'model-a'), isNotNull);
    });

    test('empty rows never clear the previous scope', () async {
      final cfg = _cfg();
      final first = await cache.startRefresh(cfg);
      await first(<ModelListRow>[
        ModelListRow(
          id: 'model-a',
          raw: <String, dynamic>{'context_length': 100000},
        ),
      ]);
      final second = await cache.startRefresh(cfg);
      await second(const <ModelListRow>[]);
      expect(cache.lookup(cfg, 'model-a')?.contextWindow, 100000);

      final third = await cache.startRefresh(cfg);
      await third(<ModelListRow>[
        ModelListRow(
          id: 'model-a',
          raw: <String, dynamic>{'context_length': 200000},
        ),
      ]);
      expect(cache.lookup(cfg, 'model-a')?.contextWindow, 200000);
    });

    test('older in-flight refresh cannot overwrite the latest one', () async {
      final cfg = _cfg();
      final older = await cache.startRefresh(cfg);
      final newer = await cache.startRefresh(cfg);
      await newer(<ModelListRow>[
        ModelListRow(
          id: 'model-a',
          raw: <String, dynamic>{'context_length': 200000},
        ),
      ]);
      await older(<ModelListRow>[
        ModelListRow(
          id: 'model-a',
          raw: <String, dynamic>{'context_length': 100000},
        ),
      ]);
      expect(cache.lookup(cfg, 'model-a')?.contextWindow, 200000);
    });

    test('clearProvider removes entries and persists removal', () async {
      final cfg = _cfg(id: 'p1');
      final other = _cfg(id: 'p2');
      await cache.updateFromConfig(cfg, <ModelListRow>[
        ModelListRow(
          id: 'model-a',
          raw: <String, dynamic>{'context_length': 100000},
        ),
      ]);
      await cache.updateFromConfig(other, <ModelListRow>[
        ModelListRow(
          id: 'model-b',
          raw: <String, dynamic>{'context_length': 200000},
        ),
      ]);
      await cache.clearProvider('p1');
      expect(cache.lookup(cfg, 'model-a'), isNull);
      expect(cache.lookup(other, 'model-b')?.contextWindow, 200000);

      final reloaded = ModelListMetadataCache(
        cacheDirectoryLoader: () async => tempDir,
      );
      await reloaded.ensureLoaded();
      expect(reloaded.lookup(cfg, 'model-a'), isNull);
      expect(reloaded.lookup(other, 'model-b')?.contextWindow, 200000);
    });

    test('corrupt file falls back to an empty cache', () async {
      final file = File(
        '${tempDir.path}${Platform.pathSeparator}${ModelListMetadataCache.cacheFileName}',
      );
      await file.writeAsString('{not valid json');
      final fresh = ModelListMetadataCache(
        cacheDirectoryLoader: () async => tempDir,
      );
      await fresh.ensureLoaded();
      expect(fresh.lookup(_cfg(), 'model-a'), isNull);

      await fresh.updateFromConfig(_cfg(), <ModelListRow>[
        ModelListRow(
          id: 'model-a',
          raw: <String, dynamic>{'context_length': 5555},
        ),
      ]);
      final parsed =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      expect(parsed['version'], ModelListMetadataCache.cacheFormatVersion);
    });
  });

  group('ModelRegistry gateway metadata priority', () {
    late Directory tempDir;
    late ModelListMetadataCache previous;

    setUp(() async {
      previous = ModelListMetadataCache.instance;
      tempDir = await Directory.systemTemp.createTemp('omnichat-infer-');
      final cache = ModelListMetadataCache(
        cacheDirectoryLoader: () async => tempDir,
      );
      await cache.ensureLoaded();
      ModelListMetadataCache.instance = cache;
    });

    tearDown(() async {
      ModelListMetadataCache.instance = previous;
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('gateway metadata overrides regex inference', () async {
      final cfg = _cfg();
      await ModelListMetadataCache.instance.updateFromConfig(
        cfg,
        <ModelListRow>[
          ModelListRow(
            id: 'gpt-4o',
            raw: <String, dynamic>{
              'context_window': 55555,
              'max_output_tokens': 4444,
              'input_modalities': <String>['text'],
              'output_modalities': <String>['text'],
              'capabilities': <String, dynamic>{
                'tools': false,
                'reasoning': false,
              },
            },
          ),
        ],
      );

      final inferred = ModelRegistry.inferForProvider(
        ModelInfo(id: 'gpt-4o', displayName: 'gpt-4o'),
        cfg,
      );
      expect(inferred.contextWindow, 55555);
      expect(inferred.maxOutput, 4444);
      expect(inferred.input, <Modality>[Modality.text]);
      expect(inferred.output, <Modality>[Modality.text]);
      expect(inferred.abilities, isEmpty);
    });

    test('missing gateway fields fall back to regex inference', () async {
      final cfg = _cfg();
      await ModelListMetadataCache.instance.updateFromConfig(
        cfg,
        <ModelListRow>[
          ModelListRow(
            id: 'gpt-4o',
            raw: <String, dynamic>{'context_window': 12345},
          ),
        ],
      );
      final inferred = ModelRegistry.inferForProvider(
        ModelInfo(id: 'gpt-4o', displayName: 'gpt-4o'),
        cfg,
      );
      expect(inferred.contextWindow, 12345);
      expect(inferred.input, contains(Modality.image));
      expect(inferred.abilities, contains(ModelAbility.tool));
    });

    test('user modelOverrides still win over gateway metadata', () async {
      final cfg = _cfg(
        modelOverrides: <String, dynamic>{
          'gpt-4o': <String, dynamic>{
            'contextWindow': 99999,
            'maxOutput': 1111,
            'input': <String>['text'],
            'inputV': ModelRegistry.inputOverrideVersion,
            'abilities': <String>[],
          },
        },
      );
      await ModelListMetadataCache.instance.updateFromConfig(
        cfg,
        <ModelListRow>[
          ModelListRow(
            id: 'gpt-4o',
            raw: <String, dynamic>{
              'context_window': 55555,
              'max_output_tokens': 4444,
              'input_modalities': <String>['text', 'image'],
              'capabilities': <String, dynamic>{
                'tools': true,
                'reasoning': true,
              },
            },
          ),
        ],
      );

      final effective = ModelRegistry.effectiveForModel(cfg, 'gpt-4o');
      expect(effective.contextWindow, 99999);
      expect(effective.maxOutput, 1111);
      expect(effective.input, <Modality>[Modality.text]);
      expect(effective.abilities, isEmpty);
    });

    test('gateway scope changes stop applying cached metadata', () async {
      final cfg = _cfg();
      await ModelListMetadataCache.instance.updateFromConfig(
        cfg,
        <ModelListRow>[
          ModelListRow(
            id: 'mystery-model',
            raw: <String, dynamic>{
              'context_window': 77777,
              'input_modalities': <String>['text', 'image'],
            },
          ),
        ],
      );
      final cached = ModelRegistry.inferForProvider(
        ModelInfo(id: 'mystery-model', displayName: 'mystery-model'),
        cfg,
      );
      expect(cached.contextWindow, 77777);
      expect(cached.input, contains(Modality.image));

      final changedKey = ModelRegistry.inferForProvider(
        ModelInfo(id: 'mystery-model', displayName: 'mystery-model'),
        _cfg(apiKey: 'another-key'),
      );
      expect(changedKey.contextWindow, isNull);
      expect(changedKey.input, <Modality>[Modality.text]);
    });

    test('ProviderManager.listModels commits gateway metadata rows', () async {
      final now = DateTime.now().millisecondsSinceEpoch;
      SharedPreferences.setMockInitialValues(<String, Object>{
        ModelCatalogService.fetchedAtPrefsKey: now,
        ModelCatalogService.openCodeFetchedAtPrefsKey: now,
      });
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((req) async {
        if (req.uri.path.endsWith('/models')) {
          req.response.headers.contentType = ContentType.json;
          req.response.write(
            jsonEncode(<String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'mystery-model',
                  'context_length': 88888,
                  'max_output_tokens': 7777,
                  'architecture': <String, dynamic>{
                    'input_modalities': <String>['text', 'image'],
                    'output_modalities': <String>['text'],
                  },
                  'supported_parameters': <String>['tools', 'reasoning'],
                },
              ],
            }),
          );
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });
      final cfg = _cfg(baseUrl: 'http://127.0.0.1:${server.port}/v1');
      final models = await ProviderManager.listModels(cfg);
      expect(models, hasLength(1));
      final model = models.single;
      expect(model.id, 'mystery-model');
      expect(model.contextWindow, 88888);
      expect(model.maxOutput, 7777);
      expect(model.input, contains(Modality.image));
      expect(
        model.abilities,
        containsAll(<ModelAbility>[ModelAbility.tool, ModelAbility.reasoning]),
      );
      expect(
        ModelListMetadataCache.instance
            .lookup(cfg, 'mystery-model')
            ?.contextWindow,
        88888,
      );
    });
  });
}
