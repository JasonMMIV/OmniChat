import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/pricing/conversation_cost_summary.dart';
import 'package:OmniChat/features/home/services/context_usage_service.dart';
import 'package:OmniChat/features/home/widgets/context_usage_ring.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    home: Scaffold(body: child),
  );
}

void main() {
  late ValueNotifier<ContextUsageSnapshot?> usage;

  setUp(() {
    usage = ValueNotifier<ContextUsageSnapshot?>(
      const ContextUsageSnapshot(
        usedTokens: 1000,
        maxTokens: 200000,
        measured: true,
        estimated: false,
      ),
    );
  });

  tearDown(() {
    usage.dispose();
  });

  testWidgets('renders nothing extra without a summary', (tester) async {
    await tester.pumpWidget(
      _wrap(
        ContextUsageMenuHeader(listenable: usage, padding: EdgeInsets.zero),
      ),
    );
    expect(find.text('Conversation cost'), findsNothing);
    expect(find.text('Cost unavailable'), findsNothing);
  });

  testWidgets('renders total actual cost', (tester) async {
    final cost = ValueNotifier<ConversationCostSummary?>(
      const ConversationCostSummary(actualUsd: 0.03, actualCount: 2),
    );
    addTearDown(cost.dispose);
    await tester.pumpWidget(
      _wrap(
        ContextUsageMenuHeader(
          listenable: usage,
          conversationCost: cost,
          padding: EdgeInsets.zero,
        ),
      ),
    );
    expect(find.text('Conversation cost'), findsOneWidget);
    expect(find.text(r'$0.03'), findsOneWidget);
  });

  testWidgets('renders estimate with approximate marker and breakdown', (
    tester,
  ) async {
    final cost = ValueNotifier<ConversationCostSummary?>(
      const ConversationCostSummary(
        actualUsd: 0.01,
        actualCount: 1,
        providerEstimateUsd: 0.02,
        providerEstimateCount: 1,
      ),
    );
    addTearDown(cost.dispose);
    await tester.pumpWidget(
      _wrap(
        ContextUsageMenuHeader(
          listenable: usage,
          conversationCost: cost,
          padding: EdgeInsets.zero,
        ),
      ),
    );
    expect(find.text('Estimated conversation cost'), findsOneWidget);
    expect(find.text(r'≈$0.03'), findsOneWidget);
    expect(find.text(r'Actual $0.01 · Estimated ≈$0.02'), findsOneWidget);
  });

  testWidgets('renders incomplete cost with unknown count and BYOK note', (
    tester,
  ) async {
    final cost = ValueNotifier<ConversationCostSummary?>(
      const ConversationCostSummary(
        actualUsd: 0.01,
        actualCount: 1,
        byokFeeUsd: 0.001,
        byokFeeCount: 1,
        unknownCount: 2,
      ),
    );
    addTearDown(cost.dispose);
    await tester.pumpWidget(
      _wrap(
        ContextUsageMenuHeader(
          listenable: usage,
          conversationCost: cost,
          padding: EdgeInsets.zero,
        ),
      ),
    );
    expect(find.text('Conversation cost (incomplete)'), findsOneWidget);
    expect(find.text(r'Priced so far: $0.01'), findsOneWidget);
    expect(find.text('2 messages could not be priced'), findsOneWidget);
    expect(
      find.text(r'OpenRouter BYOK fee $0.001 (upstream billed separately)'),
      findsOneWidget,
    );
  });

  testWidgets('uses singular ICU plural for one unknown message', (
    tester,
  ) async {
    final cost = ValueNotifier<ConversationCostSummary?>(
      const ConversationCostSummary(unknownCount: 1),
    );
    addTearDown(cost.dispose);
    await tester.pumpWidget(
      _wrap(
        ContextUsageMenuHeader(
          listenable: usage,
          conversationCost: cost,
          padding: EdgeInsets.zero,
        ),
      ),
    );
    expect(find.text('Conversation cost (incomplete)'), findsOneWidget);
    expect(find.text('Cost unavailable'), findsOneWidget);
    expect(find.text('1 message could not be priced'), findsOneWidget);
  });

  testWidgets('Go plus BYOK renders partial with both sublines', (
    tester,
  ) async {
    final cost = ValueNotifier<ConversationCostSummary?>(
      const ConversationCostSummary(
        goAllowanceUsd: 0.5,
        goAllowanceCount: 1,
        byokFeeUsd: 0.001,
        byokFeeCount: 1,
      ),
    );
    addTearDown(cost.dispose);
    await tester.pumpWidget(
      _wrap(
        ContextUsageMenuHeader(
          listenable: usage,
          conversationCost: cost,
          padding: EdgeInsets.zero,
        ),
      ),
    );
    expect(find.text('Conversation cost (incomplete)'), findsOneWidget);
    expect(find.text('Cost unavailable'), findsOneWidget);
    expect(
      find.text(r'OpenRouter BYOK fee $0.001 (upstream billed separately)'),
      findsOneWidget,
    );
    expect(find.text(r'Go allowance $0.5'), findsOneWidget);
  });

  testWidgets('renders Go allowance without treating it as USD total', (
    tester,
  ) async {
    final cost = ValueNotifier<ConversationCostSummary?>(
      const ConversationCostSummary(goAllowanceUsd: 0.5, goAllowanceCount: 1),
    );
    addTearDown(cost.dispose);
    await tester.pumpWidget(
      _wrap(
        ContextUsageMenuHeader(
          listenable: usage,
          conversationCost: cost,
          padding: EdgeInsets.zero,
        ),
      ),
    );
    expect(find.text('Go allowance'), findsOneWidget);
    expect(find.text(r'$0.5'), findsOneWidget);
  });

  testWidgets('live updates and hides with absent snapshot', (tester) async {
    final cost = ValueNotifier<ConversationCostSummary?>(
      const ConversationCostSummary(actualUsd: 0.01, actualCount: 1),
    );
    addTearDown(cost.dispose);
    await tester.pumpWidget(
      _wrap(
        ContextUsageMenuHeader(
          listenable: usage,
          conversationCost: cost,
          padding: EdgeInsets.zero,
        ),
      ),
    );
    expect(find.text(r'$0.01'), findsOneWidget);
    cost.value = const ConversationCostSummary(actualUsd: 0.02, actualCount: 2);
    await tester.pump();
    expect(find.text(r'$0.02'), findsOneWidget);

    usage.value = null;
    await tester.pump();
    expect(find.text('Conversation cost'), findsNothing);
  });
}
