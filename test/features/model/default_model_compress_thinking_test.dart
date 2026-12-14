import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/features/model/pages/default_model_page.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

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

Widget _wrap(SettingsProvider sp) {
  return ChangeNotifierProvider<SettingsProvider>.value(
    value: sp,
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const DefaultModelPage(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });

  testWidgets(
    'compress thinking is enabled by default and has no description',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final sp = await _loadedProvider();
      await tester.pumpWidget(_wrap(sp));
      await tester.pumpAndSettle();

      final listView = find.byType(ListView);
      await tester.scrollUntilVisible(
        find.text('Compress Model'),
        300,
        scrollable: find.descendant(
          of: listView,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Compress Model'), findsOneWidget);
      // The Self-Review card reuses the same "Enable thinking" label, so
      // scope the assertions to the Compress Model card.
      final compressCard = find
          .ancestor(
            of: find.text('Compress Model'),
            matching: find.byType(Column),
          )
          .first;
      expect(
        find.descendant(
          of: compressCard,
          matching: find.text('Enable thinking'),
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Off by default. Some third-party gateways reject thinking parameters on utility calls.',
        ),
        findsNothing,
      );

      final thinkingSwitch = find.descendant(
        of: compressCard,
        matching: find.byType(Switch),
      );
      expect(tester.widget<Switch>(thinkingSwitch).value, isTrue);

      await tester.ensureVisible(thinkingSwitch);
      await tester.tap(thinkingSwitch);
      await tester.pumpAndSettle();

      expect(sp.compressGenerationThinkingEnabled, isFalse);
    },
  );
}
