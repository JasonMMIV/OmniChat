import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/features/model/pages/default_model_page.dart';
import 'package:OmniChat/icons/lucide_adapter.dart';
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

Widget _wrap(SettingsProvider sp, {Locale locale = const Locale('en')}) {
  return ChangeNotifierProvider<SettingsProvider>.value(
    value: sp,
    child: MaterialApp(
      locale: locale,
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
    'DefaultModelPage shows Self-Review card, prompt sheet, and thinking toggle',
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
        find.text('Self-Review Model'),
        300,
        scrollable: find.descendant(
          of: listView,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Self-Review Model'), findsOneWidget);
      final reviewCard = find
          .ancestor(
            of: find.text('Self-Review Model'),
            matching: find.byType(Column),
          )
          .first;
      expect(
        find.descendant(of: reviewCard, matching: find.text('Enable thinking')),
        findsOneWidget,
      );
      expect(
        find.textContaining('follows chat model thinking strength'),
        findsNothing,
      );

      // Toggle the Self-Review thinking switch off and back on.
      final thinkingSwitch = find.descendant(
        of: reviewCard,
        matching: find.byType(Switch),
      );
      expect(tester.widget<Switch>(thinkingSwitch).value, isTrue);
      await tester.ensureVisible(thinkingSwitch);
      await tester.tap(thinkingSwitch);
      await tester.pumpAndSettle();
      expect(sp.answerReviewThinkingEnabled, isFalse);

      // Open the custom Self-Review prompt sheet via its Settings icon button.
      final reviewCardTitle = find.text('Self-Review Model');
      final reviewHeaderRow = find.ancestor(
        of: reviewCardTitle,
        matching: find.byType(Row),
      );
      final settingsIcon = find.descendant(
        of: reviewHeaderRow,
        matching: find.byIcon(Lucide.Settings),
      );
      await tester.ensureVisible(settingsIcon);
      await tester.tap(settingsIcon);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Optional variables: {{draft}}, {{tools}}. Reply PASS or REVISE.',
        ),
        findsOneWidget,
      );

      // Edit and save custom prompt.
      await tester.enterText(
        find.byType(TextField),
        'Audit strictly {{draft}}',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(sp.answerReviewPrompt, 'Audit strictly {{draft}}');

      // Re-open and reset to default.
      await tester.tap(settingsIcon);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(sp.answerReviewPrompt, SettingsProvider.defaultAnswerReviewPrompt);
    },
  );

  testWidgets(
    'DefaultModelPage Self-Review card displays 是否開啟思考 without description in zh_Hant',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final sp = await _loadedProvider();
      await tester.pumpWidget(
        _wrap(
          sp,
          locale: const Locale.fromSubtags(
            languageCode: 'zh',
            scriptCode: 'Hant',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final listView = find.byType(ListView);
      await tester.scrollUntilVisible(
        find.text('自我審查模型'),
        300,
        scrollable: find.descendant(
          of: listView,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();

      final reviewCard = find
          .ancestor(of: find.text('自我審查模型'), matching: find.byType(Column))
          .first;
      expect(
        find.descendant(of: reviewCard, matching: find.text('是否開啟思考')),
        findsOneWidget,
      );
      expect(find.textContaining('自我審查時啟用思考'), findsNothing);
      expect(find.textContaining('跟隨對話模型思考強度'), findsNothing);
    },
  );
}
