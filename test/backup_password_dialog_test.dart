import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/shared/widgets/backup_password_dialog.dart';

void main() {
  testWidgets('required password dialog shows a dedicated empty error', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => const BackupPasswordDialog(
                    title: 'Encrypted backup',
                    hint: 'Enter the backup password to restore',
                    requirePassword: true,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('Enter the backup password'), findsOneWidget);
    expect(find.text('Enter the backup password to restore'), findsNothing);
  });
}
