import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/model_catalog/model_catalog.dart';
import 'package:OmniChat/features/model/widgets/model_detail_sheet.dart';
import 'package:OmniChat/features/provider/pages/provider_detail_page.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

class _FakeSettings extends ChangeNotifier implements SettingsProvider {
  _FakeSettings(this._config);

  ProviderConfig _config;

  @override
  Map<String, ProviderConfig> get providerConfigs => <String, ProviderConfig>{
    _config.id: _config,
  };

  @override
  ProviderConfig getProviderConfig(String key, {String? defaultName}) =>
      _config;

  @override
  Future<void> setProviderConfig(String key, ProviderConfig config) async {
    _config = config;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const String _initialCatalog = '''
{
  "openrouter": {
    "api": "https://openrouter.ai/api/v1",
    "models": {
      "other-model": {"limit": {"context": 123}}
    }
  }
}
''';

const String _updatedCatalog = '''
{
  "openrouter": {
    "api": "https://openrouter.ai/api/v1",
    "models": {
      "other-model": {"limit": {"context": 123}},
      "model": {
        "limit": {"context": 100000, "output": 8000},
        "modalities": {"input": ["text", "image"], "output": ["text"]},
        "tool_call": true,
        "reasoning": true
      },
      "muse-ember-1.1": {
        "limit": {"context": 1000000, "output": 64000},
        "modalities": {"input": ["text", "image"], "output": ["text"]},
        "tool_call": true,
        "reasoning": true
      }
    }
  }
}
''';

ProviderConfig _providerConfig({List<String> models = const ['model']}) =>
    ProviderConfig(
      id: 'provider',
      enabled: true,
      name: 'Provider',
      apiKey: 'k',
      baseUrl: 'https://openrouter.ai/api/v1',
      providerType: ProviderKind.openai,
      models: models,
      modelOverrides: <String, dynamic>{
        'model': <String, dynamic>{
          'apiModelId': 'model',
          'name': 'Custom Name',
          'abilities': const <String>['tool'],
        },
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    ModelCatalog.loadFromJsonString(_initialCatalog);
  });

  tearDown(() {
    ModelCatalog.debugReset();
  });

  testWidgets(
    'detail sheet recomputes untouched base and keeps stored custom values',
    (tester) async {
      tester.view.physicalSize = const Size(400, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final settings = _FakeSettings(_providerConfig());
      await tester.pumpWidget(
        ChangeNotifierProvider<SettingsProvider>.value(
          value: settings,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => showModelDetailSheet(
                      context,
                      providerKey: 'provider',
                      modelId: 'model',
                    ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final ctxBefore = tester.widget<TextField>(
        find.byKey(const ValueKey('model-context-window-field')),
      );
      expect(ctxBefore.decoration!.hintText, isNot('100k'));

      // A background catalog install lands while the sheet is open.
      ModelCatalog.loadFromJsonString(_updatedCatalog);
      await tester.pump();

      final ctxAfter = tester.widget<TextField>(
        find.byKey(const ValueKey('model-context-window-field')),
      );
      final outAfter = tester.widget<TextField>(
        find.byKey(const ValueKey('model-max-output-field')),
      );
      expect(ctxAfter.decoration!.hintText, '100k');
      expect(outAfter.decoration!.hintText, '8k');
      expect(find.text('Custom Name'), findsOneWidget);

      // The stored custom abilities (tool only) must survive the install and
      // the no-op save must keep writing them.
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final saved = settings.getProviderConfig('provider');
      final ov = (saved.modelOverrides['model'] as Map).cast<String, dynamic>();
      expect(ov['name'], 'Custom Name');
      expect(ov['abilities'], <String>['tool']);
    },
  );

  testWidgets('create sheet picks up a catalog install for the typed id', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final settings = _FakeSettings(_providerConfig(models: const <String>[]));
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () =>
                      showCreateModelSheet(context, providerKey: 'provider'),
                  child: const Text('create'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('create'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    await tester.enterText(find.byType(TextField).first, 'Muse Ember 1.1');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    ModelCatalog.loadFromJsonString(_updatedCatalog);
    await tester.pump();

    final ctx = tester.widget<TextField>(
      find.byKey(const ValueKey('model-context-window-field')),
    );
    final out = tester.widget<TextField>(
      find.byKey(const ValueKey('model-max-output-field')),
    );
    expect(ctx.decoration!.hintText, '1M');
    expect(out.decoration!.hintText, '64k');
  });

  testWidgets(
    'provider detail page recomputes model chips on catalog install',
    (tester) async {
      final settings = _FakeSettings(_providerConfig());
      await tester.pumpWidget(
        ChangeNotifierProvider<SettingsProvider>.value(
          value: settings,
          child: const MaterialApp(
            locale: Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ProviderDetailPage(
              keyName: 'provider',
              displayName: 'Provider',
            ),
          ),
        ),
      );
      await tester.tap(find.text('Models'));
      await tester.pumpAndSettle();

      expect(find.text('Custom Name'), findsOneWidget);
      expect(find.text('100k'), findsNothing);

      ModelCatalog.loadFromJsonString(_updatedCatalog);
      await tester.pump();

      expect(find.text('100k'), findsOneWidget);
    },
  );
}
