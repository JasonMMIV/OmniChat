import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/shared/widgets/markdown_with_highlight.dart';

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

Future<void> _mouseDragSelect(
  WidgetTester tester,
  Offset start,
  Offset end,
) async {
  final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await gesture.addPointer(location: start);
  try {
    await tester.pump();
    await gesture.down(start);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveTo(end, timeStamp: const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.up();
    await tester.pumpAndSettle();
  } finally {
    await gesture.removePointer();
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  const richDoc = '''
# Heading One

Intro with `inlineCode` and [a link](https://example.com) and tail words.

- first bullet
- second bullet

> quoted sentence

```dart
void main() {}
```

| Name | Role |
| --- | --- |
| Alice | Engineer |
''';

  testWidgets(
    'Windows single-click drag selects across headings, inline code, links, lists, code, and tables',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final sp = await _loadedProvider();
        String? selectedText;

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: sp,
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.windows),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: SelectionArea(
                    onSelectionChanged: (content) {
                      selectedText = content?.plainText;
                    },
                    child: const MarkdownWithCodeHighlight(
                      text: richDoc,
                      isStreaming: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1) Drag from heading into paragraph containing inline code & link.
        final headingRect = tester.getRect(
          find.textContaining('Heading One', findRichText: true).first,
        );
        final introRect = tester.getRect(
          find.textContaining('tail words', findRichText: true).first,
        );
        await _mouseDragSelect(
          tester,
          Offset(headingRect.left + 2, headingRect.center.dy),
          Offset(introRect.right - 2, introRect.center.dy),
        );
        expect(selectedText, isNotNull);
        expect(selectedText, contains('Heading One'));
        expect(selectedText, contains('inlineCode'));
        expect(selectedText, contains('a link'));
        expect(selectedText, contains('\n'));

        // 2) Drag across bullet items.
        final bullet1 = tester.getRect(
          find.textContaining('first bullet', findRichText: true).first,
        );
        final bullet2 = tester.getRect(
          find.textContaining('second bullet', findRichText: true).first,
        );
        await _mouseDragSelect(
          tester,
          Offset(bullet1.left + 2, bullet1.center.dy),
          Offset(bullet2.right - 2, bullet2.center.dy),
        );
        expect(selectedText, contains('first bullet'));
        expect(selectedText, contains('second bullet'));

        // 3) Drag inside code block (uses Text.rich inside SelectionArea).
        final codeRect = tester.getRect(
          find.textContaining('void main()', findRichText: true).first,
        );
        await _mouseDragSelect(
          tester,
          Offset(codeRect.left + 2, codeRect.center.dy),
          Offset(codeRect.right - 2, codeRect.center.dy),
        );
        expect(selectedText, contains('void main()'));

        // 4) Drag across table row (Alice -> Engineer) joins cells with tab.
        final aliceRect = tester.getRect(
          find.textContaining('Alice', findRichText: true).first,
        );
        final engineerRect = tester.getRect(
          find.textContaining('Engineer', findRichText: true).first,
        );
        await _mouseDragSelect(
          tester,
          Offset(aliceRect.left + 2, aliceRect.center.dy),
          Offset(engineerRect.right - 2, engineerRect.center.dy),
        );
        expect(selectedText, contains('\t'));
        expect(
          selectedText?.trim().replaceAll(RegExp(r'\s*\t\s*'), '\t'),
          'Alice\tEngineer',
        );
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'Windows text selection survives unrelated parent rebuilds',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        tester.view.physicalSize = const Size(1200, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final sp = await _loadedProvider();
        String? selectedText;
        late StateSetter rebuildParent;
        var counter = 0;
        final tappedCitations = <String>[];

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: sp,
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.windows),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: StatefulBuilder(
                  builder: (context, setState) {
                    rebuildParent = setState;
                    final tickSnapshot = counter;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('tick=$counter'),
                        SelectionArea(
                          onSelectionChanged: (content) {
                            selectedText = content?.plainText;
                          },
                          child: MarkdownWithCodeHighlight(
                            text: '## Rebuild Title\n\nSelectable `snippet` here [citation](1:c1).',
                            isStreaming: false,
                            onCitationTap: (id) => tappedCitations.add('v$tickSnapshot:$id'),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final titleRect = tester.getRect(
          find.textContaining('Rebuild Title', findRichText: true).first,
        );
        await _mouseDragSelect(
          tester,
          Offset(titleRect.left + 2, titleRect.center.dy),
          Offset(titleRect.right - 2, titleRect.center.dy),
        );
        expect(selectedText, contains('Rebuild Title'));

        // Simulate scroll nav button hide timer triggering parent rebuild with a new inline closure.
        rebuildParent(() => counter++);
        await tester.pump();
        expect(find.text('tick=1'), findsOneWidget);
        expect(selectedText, contains('Rebuild Title'));

        // Cached subtree must still invoke the updated inline closure, not v0.
        await tester.tap(find.text('1'));
        await tester.pump();
        expect(tappedCitations, ['v1:c1']);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'Windows table tall-row top line in right column selects on first drag',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      try {
        tester.view.physicalSize = const Size(900, 700);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final sp = await _loadedProvider();
        String? selectedText;

        const tallRowTable = '''
| Key | Description |
| --- | --- |
| A | Alpha top line words followed by many extra words that force this right column cell to wrap across multiple lines cleanly inside the viewport. |
''';

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: sp,
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.windows),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(24),
                  child: SizedBox(
                    width: 420,
                    child: SelectionArea(
                      onSelectionChanged: (content) {
                        selectedText = content?.plainText;
                      },
                      child: const MarkdownWithCodeHighlight(
                        text: tallRowTable,
                        isStreaming: false,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final rightCellRect = tester.getRect(
          find.textContaining('Alpha top line words', findRichText: true).first,
        );
        // Drag specifically along the very top line of the wrapped right cell.
        final topLineY = rightCellRect.top + 8;
        await _mouseDragSelect(
          tester,
          Offset(rightCellRect.left + 2, topLineY),
          Offset(rightCellRect.right - 4, topLineY),
        );
        expect(selectedText, isNotNull);
        expect(selectedText, contains('Alpha'));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );

  testWidgets(
    'Android tables are selectable via long press and remain horizontally scrollable',
    (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      try {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final sp = await _loadedProvider();
        String? selectedText;

        const wideTable = '''
| ColumnAlpha | ColumnBeta | ColumnGamma | ColumnDelta |
| --- | --- | --- | --- |
| AlphaCell123 | BetaCell456 | GammaCell789 | DeltaCell000 |
''';

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: sp,
            child: MaterialApp(
              theme: ThemeData(platform: TargetPlatform.android),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SelectionArea(
                    onSelectionChanged: (content) {
                      selectedText = content?.plainText;
                    },
                    child: const MarkdownWithCodeHighlight(
                      text: wideTable,
                      isStreaming: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Mobile table must NOT be wrapped in SelectionContainer.disabled.
        final disabledAncestor = find.ancestor(
          of: find.byType(Table),
          matching: find.byWidgetPredicate(
            (w) => w is SelectionContainer && w.delegate == null,
          ),
        );
        expect(disabledAncestor, findsNothing);

        // Horizontal scroll inside the table wrapper works (check before opening
        // the selection toolbar via longPress so toolbar items don't cover the drag).
        final scrollerFinder = find.ancestor(
          of: find.byType(Table),
          matching: find.byType(SingleChildScrollView),
        );
        expect(scrollerFinder, findsOneWidget);
        final scrollable = tester.widget<SingleChildScrollView>(scrollerFinder);
        expect(scrollable.scrollDirection, Axis.horizontal);
        await tester.drag(scrollerFinder, const Offset(-120, 0));
        await tester.pumpAndSettle();
        final scrollableState = tester.state<ScrollableState>(
          find.descendant(of: scrollerFinder, matching: find.byType(Scrollable)),
        );
        expect(scrollableState.position.pixels, greaterThan(0));
        scrollableState.position.jumpTo(0);
        await tester.pumpAndSettle();

        // Long-press on a cell selects cell text.
        await tester.longPress(
          find.textContaining('AlphaCell123', findRichText: true).first,
        );
        await tester.pumpAndSettle();
        expect(selectedText, isNotNull);
        expect(selectedText, isNotEmpty);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
}
