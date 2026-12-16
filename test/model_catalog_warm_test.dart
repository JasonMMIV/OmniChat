import 'dart:async';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/model_catalog/model_catalog.dart';
import 'package:OmniChat/core/services/model_catalog/model_catalog_service.dart';

const String _baseFixture = '''
{
  "openai": {
    "models": {
      "gpt-5.6-luna": {"limit": {"context": 400000}},
      "base-new": {"limit": {"context": 111000}}
    }
  },
  "opencode": {
    "api": "https://opencode.ai/inference/openai/v1",
    "models": {
      "oc-loaded": {"limit": {"context": 100000}}
    }
  }
}
''';

const String _overlayFixture = '''
{
  "opencode": {
    "api": "https://opencode.ai/inference/openai/v1",
    "models": {
      "oc-loaded": {"limit": {"context": 100000}}
    }
  }
}
''';

const String _overlayFetchFixture = '''
{
  "opencode": {
    "models": {
      "oc-new": {"limit": {"context": 222000}}
    }
  }
}
''';

class _RecordingCatalogService extends ModelCatalogService {
  _RecordingCatalogService() : super();

  final List<List<CatalogWarmTarget>> calls = <List<CatalogWarmTarget>>[];

  @override
  Future<void> warmForModels(
    Iterable<CatalogWarmTarget> targets, {
    http.Client? client,
  }) async {
    calls.add(targets.toList());
  }
}

Future<SettingsProvider> _loadedProvider() async {
  final sp = SettingsProvider();
  final done = Completer<void>();
  void listener() {
    if (!done.isCompleted) done.complete();
  }

  sp.addListener(listener);
  await done.future.timeout(const Duration(seconds: 10));
  sp.removeListener(listener);
  return sp;
}

ProviderConfig _cfg({
  String id = 'openai',
  String baseUrl = 'https://api.openai.com/v1',
  List<String> models = const <String>[],
  Map<String, dynamic> modelOverrides = const <String, dynamic>{},
}) => ProviderConfig(
  id: id,
  enabled: true,
  name: id,
  apiKey: 'k',
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
  models: models,
  modelOverrides: modelOverrides,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ModelCatalogService.warmForModels', () {
    late Directory cacheDir;
    late List<String> fetchOrder;
    late int baseFetchCount;
    late int openCodeFetchCount;
    late CatalogHttpResponse Function() nextBase;
    late CatalogHttpResponse Function() nextOpenCode;

    setUp(() async {
      cacheDir = await Directory.systemTemp.createTemp('catalog_warm_test_');
      fetchOrder = <String>[];
      baseFetchCount = 0;
      openCodeFetchCount = 0;
      nextBase = () => const CatalogHttpResponse(
        statusCode: 200,
        body: _baseFixture,
        etag: '"b1"',
      );
      nextOpenCode = () => const CatalogHttpResponse(
        statusCode: 200,
        body: _overlayFetchFixture,
        etag: '"o1"',
      );
      SharedPreferences.setMockInitialValues(<String, Object>{});
      ModelCatalog.debugReset();
    });

    tearDown(() async {
      ModelCatalogService.instance = ModelCatalogService();
      try {
        await cacheDir.delete(recursive: true);
      } catch (_) {}
    });

    ModelCatalogService buildService({
      Future<String> Function()? snapshotLoader,
    }) {
      return ModelCatalogService(
        snapshotLoader: snapshotLoader ?? () async => _baseFixture,
        openCodeSnapshotLoader: () async => _overlayFixture,
        cacheDirectoryLoader: () async => cacheDir,
        prefsLoader: SharedPreferences.getInstance,
        isWeb: false,
        fetcher: (uri, headers) async {
          baseFetchCount++;
          fetchOrder.add('base');
          return nextBase();
        },
        openCodeFetcher: (uri, headers) async {
          openCodeFetchCount++;
          fetchOrder.add('opencode');
          return nextOpenCode();
        },
      );
    }

    test('dedupes targets and refreshes once for unknown models', () async {
      final service = buildService();
      await service.ensureLoaded();

      await service.warmForModels(const <CatalogWarmTarget>[
        CatalogWarmTarget(apiModelId: 'unknown-model'),
        CatalogWarmTarget(apiModelId: 'unknown-model'),
        CatalogWarmTarget(apiModelId: ' UNKNOWN-MODEL '),
      ]);

      expect(baseFetchCount, 1);
    });

    test('catalog hits do not issue a request', () async {
      final service = buildService();
      await service.ensureLoaded();

      await service.warmForModels(const <CatalogWarmTarget>[
        CatalogWarmTarget(apiModelId: 'gpt-5.6-luna'),
      ]);

      expect(baseFetchCount, 0);
    });

    test('never throws on fetch failure', () async {
      final service = buildService();
      await service.ensureLoaded();
      nextBase = () => const CatalogHttpResponse(statusCode: 500);

      await expectLater(
        service.warmForModels(const <CatalogWarmTarget>[
          CatalogWarmTarget(apiModelId: 'brand-new'),
        ]),
        completes,
      );
    });

    test('never throws when the fetcher itself fails', () async {
      final service = ModelCatalogService(
        snapshotLoader: () async => _baseFixture,
        openCodeSnapshotLoader: () async => _overlayFixture,
        cacheDirectoryLoader: () async => cacheDir,
        prefsLoader: SharedPreferences.getInstance,
        isWeb: false,
        fetcher: (uri, headers) async => throw Exception('offline'),
        openCodeFetcher: (uri, headers) async => throw Exception('offline'),
      );
      await service.ensureLoaded();

      await expectLater(
        service.warmForModels(const <CatalogWarmTarget>[
          CatalogWarmTarget(apiModelId: 'brand-new'),
        ]),
        completes,
      );
      expect(ModelCatalog.instance!.hasModel('gpt-5.6-luna'), isTrue);
    });

    test('processes base targets before OpenCode overlay targets', () async {
      final service = buildService();
      await service.ensureLoaded();

      await service.warmForModels(const <CatalogWarmTarget>[
        CatalogWarmTarget(
          apiModelId: 'oc-new',
          providerId: 'opencode',
          host: 'opencode.ai',
          openCode: true,
        ),
        CatalogWarmTarget(apiModelId: 'brand-new-base'),
      ]);

      expect(fetchOrder, <String>['base', 'opencode']);
      expect(openCodeFetchCount, 1);
      expect(
        ModelCatalog.instance!.lookup(
          providerId: 'opencode',
          modelId: 'oc-new',
        ),
        isNotNull,
      );
    });

    test('early-exit: one successful refresh covers later targets', () async {
      final service = buildService();
      await service.ensureLoaded();

      await service.warmForModels(const <CatalogWarmTarget>[
        CatalogWarmTarget(apiModelId: 'brand-new-base'),
        CatalogWarmTarget(apiModelId: 'gpt-5.6-luna'),
      ]);

      expect(baseFetchCount, 1);
    });

    test('fetches a base catalog first when the overlay needs one', () async {
      final service = buildService(snapshotLoader: () async => '');
      await service.ensureLoaded();
      expect(ModelCatalog.instance, isNull);

      await service.warmForModels(const <CatalogWarmTarget>[
        CatalogWarmTarget(
          apiModelId: 'oc-new',
          providerId: 'opencode',
          host: 'opencode.ai',
          openCode: true,
        ),
      ]);

      expect(baseFetchCount, 1);
      expect(openCodeFetchCount, 1);
      expect(fetchOrder, <String>['base', 'opencode']);
    });

    test('does not retry a failed base refresh for overlay targets', () async {
      final service = buildService(snapshotLoader: () async => '');
      await service.ensureLoaded();
      nextBase = () => const CatalogHttpResponse(statusCode: 500);

      await service.warmForModels(const <CatalogWarmTarget>[
        CatalogWarmTarget(apiModelId: 'brand-new-base'),
        CatalogWarmTarget(
          apiModelId: 'oc-new',
          providerId: 'opencode',
          host: 'opencode.ai',
          openCode: true,
        ),
      ]);

      expect(baseFetchCount, 1);
      expect(openCodeFetchCount, 0);
    });
  });

  group('SettingsProvider.setProviderConfig catalog warm', () {
    late _RecordingCatalogService fakeService;
    late ModelCatalogService originalService;

    setUp(() {
      FlutterSecureStorage.setMockInitialValues(<String, String>{});
      SharedPreferences.setMockInitialValues(<String, Object>{});
      ModelCatalog.debugReset();
      originalService = ModelCatalogService.instance;
      fakeService = _RecordingCatalogService();
      ModelCatalogService.instance = fakeService;
    });

    tearDown(() {
      ModelCatalogService.instance = originalService;
    });

    List<CatalogWarmTarget> allTargets() => <CatalogWarmTarget>[
      for (final call in fakeService.calls) ...call,
    ];

    test('old == null warms every model', () async {
      final sp = await _loadedProvider();
      await sp.setProviderConfig('p1', _cfg(models: const <String>['a', 'b']));
      await pumpEventQueue();

      expect(allTargets().map((t) => t.apiModelId).toList(), <String>[
        'a',
        'b',
      ]);
    });

    test('adding a model warms only the new key', () async {
      final sp = await _loadedProvider();
      await sp.setProviderConfig('p1', _cfg(models: const <String>['a']));
      await pumpEventQueue();
      fakeService.calls.clear();

      await sp.setProviderConfig('p1', _cfg(models: const <String>['a', 'b']));
      await pumpEventQueue();

      expect(allTargets().map((t) => t.apiModelId).toList(), <String>['b']);
    });

    test('changing apiModelId warms the new upstream id', () async {
      final sp = await _loadedProvider();
      await sp.setProviderConfig(
        'p1',
        _cfg(
          models: const <String>['a'],
          modelOverrides: <String, dynamic>{
            'a': <String, dynamic>{'apiModelId': 'old-id'},
          },
        ),
      );
      await pumpEventQueue();
      fakeService.calls.clear();

      await sp.setProviderConfig(
        'p1',
        _cfg(
          models: const <String>['a'],
          modelOverrides: <String, dynamic>{
            'a': <String, dynamic>{'apiModelId': 'new-id'},
          },
        ),
      );
      await pumpEventQueue();

      expect(allTargets().map((t) => t.apiModelId).toList(), <String>[
        'new-id',
      ]);
    });

    test('unchanged models and metadata edits do not warm', () async {
      final sp = await _loadedProvider();
      await sp.setProviderConfig(
        'p1',
        _cfg(
          models: const <String>['a'],
          modelOverrides: <String, dynamic>{
            'a': <String, dynamic>{'apiModelId': 'a', 'name': 'A'},
          },
        ),
      );
      await pumpEventQueue();
      fakeService.calls.clear();

      await sp.setProviderConfig(
        'p1',
        _cfg(
          models: const <String>['a'],
          modelOverrides: <String, dynamic>{
            'a': <String, dynamic>{'apiModelId': 'a', 'name': 'Renamed'},
          },
        ),
      );
      await pumpEventQueue();

      expect(fakeService.calls, isEmpty);
    });

    test(
      'OpenCode models are normalized and flagged for overlay warm',
      () async {
        final sp = await _loadedProvider();
        await sp.setProviderConfig(
          'p1',
          _cfg(
            id: 'opencode',
            baseUrl: 'https://opencode.ai/zen/v1',
            models: const <String>['oc-key'],
            modelOverrides: <String, dynamic>{
              'oc-key': <String, dynamic>{'apiModelId': 'opencode/muse'},
            },
          ),
        );
        await pumpEventQueue();

        final targets = allTargets();
        expect(targets, hasLength(1));
        expect(targets.single.apiModelId, 'muse');
        expect(targets.single.openCode, isTrue);
        expect(targets.single.host, 'opencode.ai');
      },
    );
  });
}
