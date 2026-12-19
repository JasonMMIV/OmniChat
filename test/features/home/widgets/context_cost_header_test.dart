import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/pricing/conversation_cost_summary.dart';
import 'package:OmniChat/features/home/services/context_usage_service.dart';
import 'package:OmniChat/features/home/widgets/context_usage_ring.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/theme/app_font_weights.dart';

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
    expect(find.text('-'), findsNothing);
  });

  testWidgets('renders bold label and non-bold total actual cost', (
    tester,
  ) async {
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
    final labelWidget = tester.widget<Text>(find.text('Conversation cost'));
    final valueWidget = tester.widget<Text>(find.text(r'$0.03'));
    expect(labelWidget.style?.fontWeight, AppFontWeights.semibold);
    expect(valueWidget.style?.fontWeight, FontWeight.w400);
    expect(find.text('Free'), findsNothing);
  });

  testWidgets(
    'renders estimate with tilde and no breakdown or estimate badge',
    (tester) async {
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
      expect(find.text('Conversation cost'), findsOneWidget);
      expect(find.text(r'~$0.03'), findsOneWidget);
      expect(find.text('Estimated'), findsNothing);
      expect(find.textContaining('Actual'), findsNothing);
    },
  );

  testWidgets(
    'renders partial cost concisely without incomplete badges or sublines',
    (tester) async {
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
      expect(find.text('Conversation cost'), findsOneWidget);
      expect(find.text(r'$0.01'), findsOneWidget);
      expect(find.text('Conversation cost (incomplete)'), findsNothing);
      expect(find.textContaining('could not be priced'), findsNothing);
      expect(find.textContaining('BYOK'), findsNothing);
    },
  );

  testWidgets('renders dash when no messages can be priced', (tester) async {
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
    expect(find.text('Conversation cost'), findsOneWidget);
    expect(find.text('-'), findsOneWidget);
    expect(find.text('Cost unavailable'), findsNothing);
  });

  testWidgets('Go plus BYOK without USD total renders dash', (tester) async {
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
    expect(find.text('Conversation cost'), findsOneWidget);
    expect(find.text('-'), findsOneWidget);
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

  testWidgets('renders Free pill for explicit zero actual cost', (
    tester,
  ) async {
    final cost = ValueNotifier<ConversationCostSummary?>(
      const ConversationCostSummary(actualUsd: 0, actualCount: 2),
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
    expect(find.text('Free'), findsOneWidget);
    expect(find.text(r'$0'), findsOneWidget);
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
