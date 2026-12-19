// Model detail sheet: native video override visibility, read-modify-write and
// untouched-value behaviour (OmniChat plan §5.6.4 / §5.8.1).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/model_catalog/model_catalog.dart';
import 'package:OmniChat/features/model/widgets/model_detail_sheet.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/shared/widgets/ios_switch.dart';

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

ProviderConfig _config(
  Map<String, dynamic> override, {
  String id = 'provider',
  String baseUrl = 'https://relay.example/v1',
  ProviderKind providerType = ProviderKind.google,
  bool useResponseApi = false,
  String apiModelId = 'gemini-2.5-flash',
}) => ProviderConfig(
  id: id,
  enabled: true,
  name: 'Provider',
  apiKey: 'k',
  baseUrl: baseUrl,
  providerType: providerType,
  useResponseApi: useResponseApi,
  models: const <String>['model'],
  modelOverrides: <String, dynamic>{
    'model': <String, dynamic>{
      'apiModelId': apiModelId,
      'name': 'Model',
      'type': 'chat',
      'output': const <String>['text'],
      ...override,
    },
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(ModelCatalog.debugReset);
  tearDown(ModelCatalog.debugReset);

  Future<void> pumpSheet(WidgetTester tester, _FakeSettings settings) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: settings,
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(0.5)),
            child: child!,
          ),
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
  }

  Future<void> openAdvanced(WidgetTester tester) async {
    await tester.tap(find.text('Advanced'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  Map<String, dynamic> savedOverride(_FakeSettings settings) {
    final saved = settings.getProviderConfig('provider');
    return (saved.modelOverrides['model'] as Map).cast<String, dynamic>();
  }

  testWidgets('toggling native video writes the override on save', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final settings = _FakeSettings(
      _config(const <String, dynamic>{
        'input': ['text', 'audio', 'video', 'pdf'],
        'inputV': 2,
      }),
    );
    await pumpSheet(tester, settings);
    await openAdvanced(tester);

    expect(find.text('Native video override'), findsOneWidget);
    final tile = find.ancestor(
      of: find.text('Native video override'),
      matching: find.byType(Material),
    );
    final toggle = find.descendant(
      of: tile.first,
      matching: find.byType(IosSwitch),
    );
    await tester.ensureVisible(toggle);
    await tester.pump();
    await tester.tap(toggle);
    await tester.pump();

    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(savedOverride(settings)['nativeVideo'], isTrue);
  });

  testWidgets('untouched native video is not written to the override', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final settings = _FakeSettings(
      _config(const <String, dynamic>{
        'input': ['text', 'audio', 'video', 'pdf'],
        'inputV': 2,
      }),
    );
    await pumpSheet(tester, settings);
    await openAdvanced(tester);
    expect(find.text('Native video override'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(savedOverride(settings).containsKey('nativeVideo'), isFalse);
  });

  testWidgets(
    'existing nativeVideo round-trips through the read-modify-write',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      final settings = _FakeSettings(
        _config(const <String, dynamic>{
          'input': ['text', 'audio', 'video', 'pdf'],
          'inputV': 2,
          'nativeVideo': false,
        }),
      );
      await pumpSheet(tester, settings);
      await openAdvanced(tester);
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(savedOverride(settings)['nativeVideo'], isFalse);
    },
  );

  testWidgets('native video tile hidden when model input has no video', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final settings = _FakeSettings(
      _config(const <String, dynamic>{
        'input': ['text', 'audio', 'pdf'],
        'inputV': 2,
      }),
    );
    await pumpSheet(tester, settings);
    await openAdvanced(tester);
    expect(find.text('Native video override'), findsNothing);
    expect(find.text('Native audio override'), findsOneWidget);
  });

  testWidgets('native video tile hidden when transport cannot carry video', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    // Official OpenAI chat-completions: video may be listed on the model, but
    // the host rejects video_url, so no override can enable native video.
    final settings = _FakeSettings(
      _config(
        const <String, dynamic>{
          'input': ['text', 'audio', 'video', 'pdf'],
          'inputV': 2,
        },
        id: 'openai-chat',
        baseUrl: 'https://api.openai.com/v1',
        providerType: ProviderKind.openai,
        useResponseApi: false,
        apiModelId: 'gpt-5.2',
      ),
    );
    await pumpSheet(tester, settings);
    await openAdvanced(tester);
    expect(find.text('Native video override'), findsNothing);
    expect(find.text('Native audio override'), findsOneWidget);
  });

  testWidgets('native video tile hidden on Claude even with video modality', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final settings = _FakeSettings(
      _config(
        const <String, dynamic>{
          'input': ['text', 'audio', 'video', 'pdf'],
          'inputV': 2,
        },
        id: 'claude',
        baseUrl: 'https://api.anthropic.com/v1',
        providerType: ProviderKind.claude,
        useResponseApi: false,
        apiModelId: 'claude-sonnet-4-5',
      ),
    );
    await pumpSheet(tester, settings);
    await openAdvanced(tester);
    expect(find.text('Native video override'), findsNothing);
  });

  testWidgets('native video tile shown on Gemini relay (override possible)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final settings = _FakeSettings(
      _config(
        const <String, dynamic>{
          'input': ['text', 'audio', 'video', 'pdf'],
          'inputV': 2,
        },
        id: 'gemini-relay',
        baseUrl: 'https://relay.example/v1',
        providerType: ProviderKind.google,
        useResponseApi: false,
        apiModelId: 'gemini-2.5-flash',
      ),
    );
    await pumpSheet(tester, settings);
    await openAdvanced(tester);
    expect(find.text('Native video override'), findsOneWidget);
  });

  testWidgets('hidden native video toggle drops a stale stored override', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final settings = _FakeSettings(
      _config(
        const <String, dynamic>{
          'input': ['text', 'audio', 'video', 'pdf'],
          'inputV': 2,
          'nativeVideo': true,
        },
        id: 'claude',
        baseUrl: 'https://api.anthropic.com/v1',
        providerType: ProviderKind.claude,
        useResponseApi: false,
        apiModelId: 'claude-sonnet-4-5',
      ),
    );
    await pumpSheet(tester, settings);
    await openAdvanced(tester);
    expect(find.text('Native video override'), findsNothing);

    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(savedOverride(settings).containsKey('nativeVideo'), isFalse);
  });
}
