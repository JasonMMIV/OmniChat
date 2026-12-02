// ContextManagementSheet labels follow the isolation state passed by the page
// (label + description + icon), so the mobile sheet cannot claim 「隔離上下文」
// while the boundary is already at the tail.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/features/chat/widgets/context_management_sheet.dart';
import 'package:OmniChat/icons/lucide_adapter.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

/// IosCardPress reads the haptics preference on tap; a minimal double keeps the
/// test independent of the full settings load.
class _FakeSettings extends ChangeNotifier implements SettingsProvider {
  @override
  bool get hapticsOnCardTap => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _sheet({
  required bool isolated,
}) {
  return ChangeNotifierProvider<SettingsProvider>.value(
    value: _FakeSettings(),
    child: MaterialApp(
      locale: const Locale('zh', 'TW'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ContextManagementSheet(
          onCompress: () {},
          onClear: () {},
          clearLabel: isolated ? '解除隔離' : '隔離上下文',
          clearDescription: isolated ? 'restore-desc' : 'isolate-desc',
          clearIcon: isolated ? Lucide.RotateCcw : Lucide.SeparatorHorizontal,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('not isolated shows the isolate row', (tester) async {
    await tester.pumpWidget(_sheet(isolated: false));

    expect(find.text('隔離上下文'), findsOneWidget);
    expect(find.text('解除隔離'), findsNothing);
    expect(find.text('isolate-desc'), findsOneWidget);
    expect(find.byIcon(Lucide.SeparatorHorizontal), findsOneWidget);
    expect(find.byIcon(Lucide.Eraser), findsNothing);
  });

  testWidgets('isolated shows the restore row', (tester) async {
    await tester.pumpWidget(_sheet(isolated: true));

    expect(find.text('解除隔離'), findsOneWidget);
    expect(find.text('隔離上下文'), findsNothing);
    expect(find.text('restore-desc'), findsOneWidget);
    expect(find.byIcon(Lucide.RotateCcw), findsOneWidget);
    expect(find.byIcon(Lucide.Eraser), findsNothing);
  });

  testWidgets('null props fall back to the not-isolated copy', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<SettingsProvider>.value(
        value: _FakeSettings(),
        child: MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: ContextManagementSheet(
              onCompress: null,
              onClear: null,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Isolate Context'), findsOneWidget);
    expect(find.textContaining('Mark a context boundary'), findsOneWidget);
    expect(find.byIcon(Lucide.SeparatorHorizontal), findsOneWidget);
  });
}