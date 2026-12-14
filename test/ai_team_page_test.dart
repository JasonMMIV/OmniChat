import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:OmniChat/core/providers/ai_team_provider.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/ai_team_store.dart';
import 'package:OmniChat/features/ai_team/pages/ai_team_page.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

void main() {
  setUp(() {
    AiTeamStore.clearCache();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'AiTeamPage renders share tool results switch and persists toggle',
    (WidgetTester tester) async {
      final settings = SettingsProvider();
      final aiTeam = AiTeamProvider();
      await aiTeam.initialize();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            ChangeNotifierProvider<AiTeamProvider>.value(value: aiTeam),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale.fromSubtags(
              languageCode: 'zh',
              scriptCode: 'Hant',
            ),
            home: const AiTeamPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(aiTeam.shareToolResults, isTrue);

      final titleFinder = find.text('共享工具執行結果');
      expect(titleFinder, findsOneWidget);

      await tester.tap(titleFinder);
      await tester.pumpAndSettle();

      expect(aiTeam.shareToolResults, isFalse);

      AiTeamStore.clearCache();
      final reloaded = await AiTeamStore.getConfig();
      expect(reloaded.shareToolResults, isFalse);
    },
  );
}
