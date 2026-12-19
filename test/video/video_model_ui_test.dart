// Model-facing video UI: the `Video` badge replaces the contradictory chat
// tag, and the Advanced "Video protocol" dropdown persists `videoProtocol`
// without losing the override on unrelated saves.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:OmniChat/core/providers/model_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/model_catalog/model_catalog.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/core/services/video/video_model_registry.dart';
import 'package:OmniChat/features/model/widgets/model_detail_sheet.dart';
import 'package:OmniChat/features/model/widgets/model_tag_wrap.dart';
import 'package:OmniChat/icons/lucide_adapter.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

class _FakeSettings extends ChangeNotifier implements SettingsProvider {
  _FakeSettings(this._config);

  ProviderConfig _config;

  @override
  bool get hapticsIosSwitch => false;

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

ProviderConfig _config({
  String id = 'provider',
  String baseUrl = 'https://relay.example/v1',
  List<String> models = const <String>['model'],
  Map<String, dynamic> override = const <String, dynamic>{},
}) => ProviderConfig(
  id: id,
  enabled: true,
  name: 'Provider',
  apiKey: 'k',
  baseUrl: baseUrl,
  providerType: ProviderKind.openai,
  models: models,
  modelOverrides: <String, dynamic>{
    models.first: <String, dynamic>{
      'apiModelId': models.first,
      'name': 'Model',
      'type': 'chat',
      ...override,
    },
  },
);

Future<void> _pumpSheet(
  WidgetTester tester,
  _FakeSettings settings,
  String modelId,
) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<SettingsProvider>.value(
      value: settings,
      child: MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(0.6)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showModelDetailSheet(
                  context,
                  providerKey: 'provider',
                  modelId: modelId,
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
}

Future<void> _openAdvanced(WidgetTester tester) async {
  await tester.tap(find.text('Advanced'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Map<String, dynamic> _savedOverride(_FakeSettings settings) {
  final saved = settings.getProviderConfig('provider');
  return (saved.modelOverrides['model'] ??
          saved.modelOverrides['seedance-2-5'] as Map)
      .cast<String, dynamic>();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(ModelCatalog.debugReset);
  tearDown(ModelCatalog.debugReset);

  testWidgets(
    'video model tag shows Video badge and video icon, hiding chat/context/abilities',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => modelTagWrap(
                context,
                ModelInfo(
                  id: 'seedance-2-5',
                  displayName: 'Seedance 2.5',
                  input: const <Modality>[Modality.text, Modality.image],
                  output: const <Modality>[Modality.image],
                  abilities: const <ModelAbility>[
                    ModelAbility.tool,
                    ModelAbility.reasoning,
                  ],
                  contextWindow: 128000,
                ),
                isVideoOutput: true,
              ),
            ),
          ),
        ),
      );
      expect(find.text('Video'), findsOneWidget);
      expect(find.text('Chat'), findsNothing);
      expect(find.byIcon(Lucide.Video), findsOneWidget);
      expect(find.byIcon(Lucide.Eye), findsOneWidget);
      expect(find.byIcon(Lucide.Hammer), findsNothing);
      expect(find.textContaining('128'), findsNothing);

      // Regular chat model keeps the chat tag and abilities.
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => modelTagWrap(
                context,
                ModelInfo(
                  id: 'gpt-4o',
                  displayName: 'GPT-4o',
                  input: const <Modality>[Modality.text],
                  output: const <Modality>[Modality.text],
                  abilities: const <ModelAbility>[ModelAbility.tool],
                  contextWindow: 128000,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('Video'), findsNothing);
      expect(find.byIcon(Lucide.Hammer), findsOneWidget);
    },
  );

  testWidgets(
    'selecting Ark Video in Advanced saves the override and enables the model',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final settings = _FakeSettings(
        _config(
          models: const <String>['seedance-2-5'],
          override: const <String, dynamic>{'name': 'Seedance 2.5'},
        ),
      );
      await _pumpSheet(tester, settings, 'seedance-2-5');
      await _openAdvanced(tester);

      expect(find.text('Video protocol'), findsOneWidget);
      // Relay host + Seedance name without override shows the hint.
      expect(
        find.text(
          'This model may be on a self-hosted relay. To use the Ark video protocol, choose Ark Video in Advanced settings.',
        ),
        findsOneWidget,
      );
      expect(
        VideoModelRegistry.isVideoOutputModel(
          settings.getProviderConfig('provider'),
          'seedance-2-5',
        ),
        isFalse,
      );

      await tester.tap(find.byType(DropdownButton<String>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ark Video').last);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This model may be on a self-hosted relay. To use the Ark video protocol, choose Ark Video in Advanced settings.',
        ),
        findsNothing,
      );

      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final ov = _savedOverride(settings);
      expect(ov[kVideoProtocolOverrideKey], kVideoProtocolArk);
      expect(
        VideoModelRegistry.isVideoOutputModel(
          settings.getProviderConfig('provider'),
          'seedance-2-5',
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'saving unrelated fields keeps an existing videoProtocol override',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final settings = _FakeSettings(
        _config(
          models: const <String>['model'],
          override: const <String, dynamic>{
            kVideoProtocolOverrideKey: kVideoProtocolArk,
            'name': 'Model',
          },
        ),
      );
      await _pumpSheet(tester, settings, 'model');
      await _openAdvanced(tester);
      // No relay hint once an explicit protocol exists.
      expect(
        find.text(
          'This model may be on a self-hosted relay. To use the Ark video protocol, choose Ark Video in Advanced settings.',
        ),
        findsNothing,
      );
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(
        _savedOverride(settings)[kVideoProtocolOverrideKey],
        kVideoProtocolArk,
      );
    },
  );

  testWidgets('choosing Auto clears the stored videoProtocol override', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = _FakeSettings(
      _config(
        models: const <String>['model'],
        override: const <String, dynamic>{
          kVideoProtocolOverrideKey: kVideoProtocolArk,
        },
      ),
    );
    await _pumpSheet(tester, settings, 'model');
    await _openAdvanced(tester);
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auto').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      _savedOverride(settings).containsKey(kVideoProtocolOverrideKey),
      isFalse,
    );
  });

  testWidgets('Ark host Seedance model shows no relay hint', (tester) async {
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final settings = _FakeSettings(
      _config(
        baseUrl: 'https://ark.cn-beijing.volces.com',
        models: const <String>['seedance-2-5'],
        override: const <String, dynamic>{'name': 'Seedance 2.5'},
      ),
    );
    await _pumpSheet(tester, settings, 'seedance-2-5');
    await _openAdvanced(tester);
    expect(find.text('Video protocol'), findsOneWidget);
    expect(
      find.text(
        'This model may be on a self-hosted relay. To use the Ark video protocol, choose Ark Video in Advanced settings.',
      ),
      findsNothing,
    );
  });
}
