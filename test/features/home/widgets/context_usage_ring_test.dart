// ContextUsageRing / ContextUsageBar / ContextUsageMenuHeader widget tests.
//
// Pins: no from-zero flash on rebuild, animated updates, clamping, the
// 70%/90% color bands, the header's bar-based show/hide/title/pill rules,
// streaming pulse, and the empty-ring fallback while the window is unknown.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/features/home/services/context_usage_service.dart';
import 'package:OmniChat/features/home/widgets/context_usage_ring.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

Widget wrapWidget(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  );
}

double displayedRatio(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(ContextUsageRing),
      matching: find.byType(CustomPaint),
    ),
  );
  return (paint.painter as ContextUsageRingPainter).ratio;
}

double barFillWidth(WidgetTester tester) {
  return tester.getSize(find.byKey(ContextUsageBar.fillKey)).width;
}

void main() {
  testWidgets('first paint shows the target ratio (no from-zero animation)', (
    tester,
  ) async {
    await tester.pumpWidget(wrapWidget(const ContextUsageRing(ratio: 0.2)));
    expect(displayedRatio(tester), closeTo(0.2, 0.0001));
  });

  testWidgets('ratio updates animate from the displayed value, not zero', (
    tester,
  ) async {
    await tester.pumpWidget(wrapWidget(const ContextUsageRing(ratio: 0.2)));
    await tester.pumpAndSettle();

    // Same position + type → State is preserved → didUpdateWidget animates
    // from 0.2 to 0.9 instead of restarting from zero.
    await tester.pumpWidget(wrapWidget(const ContextUsageRing(ratio: 0.9)));
    await tester.pump(const Duration(milliseconds: 100));
    final mid = displayedRatio(tester);
    expect(mid, greaterThan(0.2));
    expect(mid, lessThan(0.9));

    await tester.pumpAndSettle();
    expect(displayedRatio(tester), closeTo(0.9, 0.0001));
  });

  testWidgets('ratio is clamped to 0..1', (tester) async {
    await tester.pumpWidget(wrapWidget(const ContextUsageRing(ratio: 1.5)));
    expect(displayedRatio(tester), 1.0);
  });

  testWidgets('color bands switch at 70% / 90%', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    final cs = Theme.of(ctx).colorScheme;
    expect(contextUsageColorForRatio(ctx, 0.699), cs.primary);
    expect(contextUsageColorForRatio(ctx, 0.70), Colors.orange.shade600);
    expect(contextUsageColorForRatio(ctx, 0.899), Colors.orange.shade600);
    expect(contextUsageColorForRatio(ctx, 0.90), cs.error);
  });

  testWidgets('bar first paint shows target ratio and animates updates', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrapWidget(
        const SizedBox(width: 100, child: ContextUsageBar(ratio: 0.2)),
      ),
    );
    expect(barFillWidth(tester), closeTo(20, 0.01));

    await tester.pumpAndSettle();
    await tester.pumpWidget(
      wrapWidget(
        const SizedBox(width: 100, child: ContextUsageBar(ratio: 0.9)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final mid = barFillWidth(tester);
    expect(mid, greaterThan(20));
    expect(mid, lessThan(90));

    await tester.pumpAndSettle();
    expect(barFillWidth(tester), closeTo(90, 0.01));
  });

  testWidgets('bar keeps a minimum 6px dot for tiny non-zero usage', (
    tester,
  ) async {
    await tester.pumpWidget(
      wrapWidget(
        const SizedBox(width: 100, child: ContextUsageBar(ratio: 0.005)),
      ),
    );
    expect(barFillWidth(tester), 6);
  });

  testWidgets('bar pulses its fill while running', (tester) async {
    await tester.pumpWidget(
      wrapWidget(
        const SizedBox(
          width: 100,
          child: ContextUsageBar(ratio: 0.5, running: true),
        ),
      ),
    );
    final fadeFinder = find.descendant(
      of: find.byType(ContextUsageBar),
      matching: find.byType(FadeTransition),
    );
    final opacity = tester.widget<FadeTransition>(fadeFinder).opacity;
    expect(opacity.value, closeTo(1.0, 0.001));

    await tester.pump(const Duration(milliseconds: 550));
    expect(opacity.value, lessThan(1.0));
    expect(opacity.value, greaterThanOrEqualTo(0.55));
  });

  testWidgets('header hides entirely when there is no snapshot', (
    tester,
  ) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(null);
    await tester.pumpWidget(
      wrapWidget(
        ContextUsageMenuHeader(listenable: notifier, padding: EdgeInsets.zero),
      ),
    );
    expect(find.text('Context'), findsNothing);
    expect(find.byType(ContextUsageBar), findsNothing);
  });

  testWidgets(
    'header shows title + bar + used / ... without a percentage while unknown',
    (tester) async {
      final notifier = ValueNotifier<ContextUsageSnapshot?>(
        const ContextUsageSnapshot(
          usedTokens: 6600,
          maxTokens: null,
          measured: true,
          estimated: true,
        ),
      );
      await tester.pumpWidget(
        wrapWidget(
          ContextUsageMenuHeader(
            listenable: notifier,
            padding: EdgeInsets.zero,
          ),
        ),
      );
      expect(find.text('Context'), findsOneWidget);
      expect(find.byType(ContextUsageBar), findsOneWidget);
      expect(find.byType(ContextUsageRing), findsNothing);
      expect(find.text('6.6k / ...'), findsOneWidget);
      expect(find.text('≈'), findsNothing);
      expect(find.textContaining('%'), findsNothing);
    },
  );

  testWidgets('header localizes the Context title', (tester) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(
      const ContextUsageSnapshot(
        usedTokens: 6600,
        maxTokens: 512000,
        measured: true,
        estimated: false,
      ),
    );
    await tester.pumpWidget(
      wrapWidget(
        ContextUsageMenuHeader(listenable: notifier, padding: EdgeInsets.zero),
        locale: const Locale.fromSubtags(
          languageCode: 'zh',
          scriptCode: 'Hant',
        ),
      ),
    );
    expect(find.text('上下文'), findsOneWidget);
    expect(find.text('6.6k / 512.0k'), findsOneWidget);
  });

  testWidgets('header shows 0.5% below 1% instead of rounding to 0%', (
    tester,
  ) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(
      const ContextUsageSnapshot(
        usedTokens: 4647,
        maxTokens: 1000000,
        measured: true,
        estimated: false,
      ),
    );
    await tester.pumpWidget(
      wrapWidget(
        ContextUsageMenuHeader(listenable: notifier, padding: EdgeInsets.zero),
      ),
    );
    expect(find.text('4.6k / 1.0M'), findsOneWidget);
    expect(find.text('0.5%'), findsOneWidget);
    expect(find.textContaining('tokens'), findsNothing);
  });

  testWidgets('header gives the usage label the full remaining width', (
    tester,
  ) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(
      const ContextUsageSnapshot(
        usedTokens: 6600,
        maxTokens: 512000,
        measured: true,
        estimated: false,
      ),
    );
    await tester.pumpWidget(
      wrapWidget(
        SizedBox(
          width: 240,
          child: ContextUsageMenuHeader(listenable: notifier),
        ),
      ),
    );
    await tester.pump();

    final textFinder = find.text('6.6k / 512.0k');
    expect(textFinder, findsOneWidget);
    expect(find.text('1%'), findsOneWidget);
    // The label must own all remaining width; a Spacer flex sibling would
    // split it in half and ellipsize the denominator on narrow menus.
    expect(
      find.ancestor(of: textFinder, matching: find.byType(Expanded)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(ContextUsageMenuHeader),
        matching: find.byType(Spacer),
      ),
      findsNothing,
    );
    notifier.dispose();
  });

  testWidgets('header shows compact used/max + percent, never a ≈ badge', (
    tester,
  ) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(
      const ContextUsageSnapshot(
        usedTokens: 12345,
        maxTokens: 200000,
        measured: true,
        estimated: false,
      ),
    );
    await tester.pumpWidget(
      wrapWidget(
        ContextUsageMenuHeader(listenable: notifier, padding: EdgeInsets.zero),
      ),
    );
    expect(find.text('12.3k / 200.0k'), findsOneWidget);
    expect(find.text('6%'), findsOneWidget);
    expect(find.textContaining('tokens'), findsNothing);
    expect(find.text('≈'), findsNothing);
  });

  testWidgets(
    'header omits the estimation badge on the over-budget percentage',
    (tester) async {
      final notifier = ValueNotifier<ContextUsageSnapshot?>(
        const ContextUsageSnapshot(
          usedTokens: 250000,
          maxTokens: 200000,
          measured: true,
          estimated: true,
        ),
      );
      await tester.pumpWidget(
        wrapWidget(
          ContextUsageMenuHeader(
            listenable: notifier,
            padding: EdgeInsets.zero,
          ),
        ),
      );
      expect(find.text('250.0k / 200.0k'), findsOneWidget);
      expect(find.text('125%'), findsOneWidget);
      expect(find.text('≈'), findsNothing);
    },
  );

  testWidgets('header forwards running to the bar for streaming pulse', (
    tester,
  ) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(
      const ContextUsageSnapshot(
        usedTokens: 12345,
        maxTokens: 200000,
        measured: true,
        estimated: false,
      ),
    );
    await tester.pumpWidget(
      wrapWidget(
        ContextUsageMenuHeader(
          listenable: notifier,
          padding: EdgeInsets.zero,
          running: true,
        ),
      ),
    );
    final bar = tester.widget<ContextUsageBar>(find.byType(ContextUsageBar));
    expect(bar.running, isTrue);
  });

  testWidgets('header tracks runningListenable after the widget is captured', (
    tester,
  ) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(
      const ContextUsageSnapshot(
        usedTokens: 12345,
        maxTokens: 200000,
        measured: true,
        estimated: false,
      ),
    );
    final running = ValueNotifier<bool>(true);
    addTearDown(running.dispose);
    await tester.pumpWidget(
      wrapWidget(
        ContextUsageMenuHeader(
          listenable: notifier,
          padding: EdgeInsets.zero,
          runningListenable: running,
        ),
      ),
    );
    expect(
      tester.widget<ContextUsageBar>(find.byType(ContextUsageBar)).running,
      isTrue,
    );

    // The desktop menu holds this header instance while the dialog is open;
    // the notifier must still flip the pulse off when streaming ends.
    running.value = false;
    await tester.pump();
    expect(
      tester.widget<ContextUsageBar>(find.byType(ContextUsageBar)).running,
      isFalse,
    );
  });

  testWidgets('header pill follows the warning band at 75%', (tester) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(
      const ContextUsageSnapshot(
        usedTokens: 150000,
        maxTokens: 200000,
        measured: true,
        estimated: false,
      ),
    );
    await tester.pumpWidget(
      wrapWidget(
        ContextUsageMenuHeader(listenable: notifier, padding: EdgeInsets.zero),
      ),
    );
    final pill = tester.widget<Text>(find.text('75%'));
    expect(pill.style?.color, Colors.orange.shade600);
  });

  testWidgets('header updates live when the notifier changes', (tester) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(null);
    await tester.pumpWidget(
      wrapWidget(
        ContextUsageMenuHeader(listenable: notifier, padding: EdgeInsets.zero),
      ),
    );
    expect(find.text('Context'), findsNothing);

    notifier.value = const ContextUsageSnapshot(
      usedTokens: 12345,
      maxTokens: 200000,
      measured: true,
      estimated: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('12.3k / 200.0k'), findsOneWidget);
    expect(find.text('Context'), findsOneWidget);
  });

  testWidgets('context button keeps an empty ring for null/unknown usage', (
    tester,
  ) async {
    final notifier = ValueNotifier<ContextUsageSnapshot?>(null);
    await tester.pumpWidget(
      wrapWidget(
        ContextUsageButtonIcon(
          usage: notifier,
          loading: false,
          color: Colors.black,
        ),
      ),
    );
    expect(find.byType(ContextUsageRing), findsOneWidget);
    expect(displayedRatio(tester), 0.0);

    notifier.value = const ContextUsageSnapshot(
      usedTokens: 6600,
      maxTokens: null,
      measured: true,
      estimated: false,
    );
    await tester.pumpAndSettle();
    expect(find.byType(ContextUsageRing), findsOneWidget);
    expect(displayedRatio(tester), 0.0);
  });
}
