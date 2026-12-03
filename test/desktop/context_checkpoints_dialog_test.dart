import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/context_checkpoint.dart';
import 'package:OmniChat/desktop/context_checkpoints_dialog.dart';
import 'package:OmniChat/icons/lucide_adapter.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

ContextCheckpoint _checkpoint({
  required String id,
  required String summary,
  ContextCheckpointStatus status = ContextCheckpointStatus.active,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return ContextCheckpoint(
    id: id,
    conversationId: 'c1',
    summary: summary,
    originalSummary: summary,
    sourceStartGroupId: 'g1',
    sourceEndGroupId: 'g2',
    sourceFingerprint: 'fp',
    templateId: 'general',
    status: status,
    sourceTokens: 1000,
    summaryTokens: 100,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  testWidgets('desktop checkpoint dialog renders and refreshes live', (
    tester,
  ) async {
    final checkpoints = ValueNotifier<List<ContextCheckpoint>>(
      <ContextCheckpoint>[_checkpoint(id: 'cp1', summary: 'first summary')],
    );
    addTearDown(checkpoints.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDesktopContextCheckpointsDialog(
                context,
                listenable: checkpoints,
                checkpoints: () => checkpoints.value,
                onEdit: (_) {},
                onRestoreOriginal: (_) {},
                onRecompress: (_) {},
                onRevoke: (_) {},
                onRestore: (_) {},
                onDelete: (_) {},
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Context checkpoints'), findsOneWidget);
    expect(find.text('Context checkpoint'), findsOneWidget);

    await tester.tap(find.text('Context checkpoint'));
    await tester.pumpAndSettle();
    expect(find.text('first summary'), findsOneWidget);

    checkpoints.value = <ContextCheckpoint>[
      _checkpoint(id: 'cp1', summary: 'second summary'),
    ];
    await tester.pumpAndSettle();
    expect(find.text('second summary'), findsOneWidget);

    await tester.tap(find.byIcon(Lucide.X));
    await tester.pumpAndSettle();
    expect(find.text('Context checkpoints'), findsNothing);
  });
}
