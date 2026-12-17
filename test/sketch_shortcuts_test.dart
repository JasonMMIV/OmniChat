import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/core/services/sketch/sketch_export_policy.dart';
import 'package:OmniChat/features/sketch/models/sketch_request.dart';
import 'package:OmniChat/features/sketch/painters/sketch_painter.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_canvas.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_editor_page.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

Future<void> pumpEditor(
  WidgetTester tester, {
  SketchSaveHandler? saveHandler,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => SketchEditorPage(
                      request: const SketchRequest(
                        initialRatio: SketchPaperRatio.square,
                      ),
                      initialPaper: const SketchPaper(
                        width: 1000,
                        height: 1000,
                      ),
                      saveHandler: saveHandler,
                    ),
                  ),
                );
              },
              child: const Text('open-editor'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open-editor'));
  await tester.pumpAndSettle();
}

IconButton iconButtonByTooltip(WidgetTester tester, String tooltip) {
  return tester
      .widgetList<IconButton>(find.byType(IconButton))
      .firstWhere((b) => b.tooltip == tooltip);
}

Future<void> drawStroke(WidgetTester tester) async {
  final center = tester.getCenter(find.byType(SketchCanvas));
  final gesture = await tester.startGesture(center - const Offset(40, 0));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.up();
  await tester.pump();
}

Future<void> pressWithCtrl(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

SketchDocumentPainter documentPainter(WidgetTester tester) {
  return tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((c) => c.painter)
      .whereType<SketchDocumentPainter>()
      .single;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Ctrl+Z undoes and Ctrl+Shift+Z redoes', (tester) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNotNull);
    await pressWithCtrl(tester, LogicalKeyboardKey.keyZ);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNull);
    expect(iconButtonByTooltip(tester, 'Redo').onPressed, isNotNull);
    await pressWithCtrl(tester, LogicalKeyboardKey.keyZ, shift: true);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNotNull);
    await pressWithCtrl(tester, LogicalKeyboardKey.keyZ);
    await pressWithCtrl(tester, LogicalKeyboardKey.keyY);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNotNull);
  });

  testWidgets('single-letter shortcuts switch tools and digits change color', (
    tester,
  ) async {
    await pumpEditor(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
    await tester.pump();
    // With the eraser, a stroke only adds an EraseElement: undo is enabled but
    // Insert stays disabled because there is no visible mark.
    await drawStroke(tester);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNotNull);
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.pump();
    await drawStroke(tester);
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNotNull);
  });

  testWidgets('F selects the flat brush', (tester) async {
    await pumpEditor(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.pump();
    expect(find.byTooltip('Flat pen (F)'), findsOneWidget);
    await drawStroke(tester);
    final stroke =
        (documentPainter(tester).document.elements.single as StrokeElement)
            .stroke;
    expect(stroke.brush, SketchBrushKind.flat);
  });

  testWidgets('Esc closes the color picker before closing the editor', (
    tester,
  ) async {
    await pumpEditor(tester);
    await tester.tap(find.byTooltip('Custom color'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('sketch-color-hue')),
      findsOneWidget,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('sketch-color-hue')),
      findsNothing,
    );
    expect(find.byType(SketchEditorPage), findsOneWidget);
  });

  testWidgets('Esc clears selection before closing the editor', (tester) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    await tester.tap(find.byTooltip('Select (V)'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pump();
    expect(find.byTooltip('Delete selection'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byTooltip('Delete selection'), findsNothing);
    expect(find.byType(SketchEditorPage), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Discard sketch?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsOneWidget);
  });

  testWidgets('Delete removes the selected element', (tester) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pump();
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNull);
  });

  testWidgets(
    'single keys go to the text field while the text dialog is open',
    (tester) async {
      await pumpEditor(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyT);
      await tester.pump();
      await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      // 'b' must be handled by the dialog (not switch the editor to Pen).
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.pump();
      expect(find.byType(TextField), findsOneWidget);
      // Esc cancels the text dialog.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(SketchEditorPage), findsOneWidget);
      // Tool is still Text: tapping the canvas opens the dialog again.
      await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('Ctrl+Enter inserts and Esc closes', (tester) async {
    var saved = 0;
    await pumpEditor(
      tester,
      saveHandler: (doc, bg) async {
        saved++;
        return '/tmp/sketch_shortcut.png';
      },
    );
    await drawStroke(tester);
    await pressWithCtrl(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(saved, 1);
    expect(find.byType(SketchEditorPage), findsNothing);

    await pumpEditor(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsNothing);
  });

  testWidgets('Ctrl+Enter does not insert a blank canvas', (tester) async {
    var saved = 0;
    await pumpEditor(
      tester,
      saveHandler: (doc, bg) async {
        saved++;
        return '/tmp/none.png';
      },
    );
    await pressWithCtrl(tester, LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(saved, 0);
    expect(find.byType(SketchEditorPage), findsOneWidget);
  });
}
