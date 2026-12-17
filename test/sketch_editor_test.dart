import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/core/services/sketch/sketch_export_policy.dart';
import 'package:OmniChat/core/services/sketch/sketch_geometry.dart';
import 'package:OmniChat/features/sketch/controllers/sketch_editor_controller.dart';
import 'package:OmniChat/features/sketch/models/sketch_request.dart';
import 'package:OmniChat/features/sketch/painters/sketch_painter.dart';
import 'package:OmniChat/features/sketch/services/sketch_exporter.dart';
import 'package:OmniChat/features/sketch/services/sketch_flow.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_canvas.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_crop_bar.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_crop_overlay.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_editor_page.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_paper_sheet.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_tool_bar.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/shared/widgets/snackbar.dart';

Future<void> pumpEditor(
  WidgetTester tester, {
  SketchSaveHandler? saveHandler,
  SketchRequest request = const SketchRequest(
    initialRatio: SketchPaperRatio.square,
  ),
  SketchPaper paper = const SketchPaper(width: 1000, height: 1000),
  ui.Image? backgroundImage,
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
                      request: request,
                      initialPaper: paper,
                      initialBackgroundImage: backgroundImage,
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
  final canvas = find.byType(SketchCanvas);
  final center = tester.getCenter(canvas);
  final gesture = await tester.startGesture(center - const Offset(40, 0));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.moveBy(const Offset(20, 0));
  await gesture.up();
  await tester.pump();
}

SketchDocumentPainter documentPainter(WidgetTester tester) {
  return tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((c) => c.painter)
      .whereType<SketchDocumentPainter>()
      .single;
}

SketchText singleTextOf(WidgetTester tester) =>
    (documentPainter(tester).document.elements.single as TextElement).text;

Offset screenOfPaper(WidgetTester tester, double x, double y) {
  final canvasFinder = find.byType(SketchCanvas);
  final topLeft = tester.getTopLeft(canvasFinder);
  final canvasSize = tester.getSize(canvasFinder);
  final painter = documentPainter(tester);
  final scale = painter.displayScale;
  final paper = painter.document.paper;
  final origin = Offset(
    (canvasSize.width - paper.width * scale) / 2,
    (canvasSize.height - paper.height * scale) / 2,
  );
  return topLeft + origin + Offset(x * scale, y * scale);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('blank editor disables undo/redo/clear/insert', (tester) async {
    await pumpEditor(tester);
    expect(find.byType(SketchEditorPage), findsOneWidget);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNull);
    expect(iconButtonByTooltip(tester, 'Redo').onPressed, isNull);
    expect(iconButtonByTooltip(tester, 'Clear').onPressed, isNull);
    expect(find.text('Draw something here'), findsOneWidget);
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNull);
  });

  testWidgets('drawing enables insert and undo/redo work', (tester) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    expect(find.text('Draw something here'), findsNothing);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNotNull);
    expect(iconButtonByTooltip(tester, 'Clear').onPressed, isNotNull);
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNotNull);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNull);
    expect(iconButtonByTooltip(tester, 'Redo').onPressed, isNotNull);
    await tester.tap(find.byTooltip('Redo'));
    await tester.pump();
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNotNull);
  });

  testWidgets('clear asks for confirmation and is undoable', (tester) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Clear canvas?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Clear'));
    await tester.pumpAndSettle();
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNull);
    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNotNull);
  });

  testWidgets('text tool opens the text dialog and commits text', (
    tester,
  ) async {
    await pumpEditor(tester);
    await tester.tap(find.byTooltip('Text (T)'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Hi there');
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNotNull);
  });

  testWidgets('text font size follows brush width and display scale', (
    tester,
  ) async {
    await pumpEditor(tester, paper: const SketchPaper(width: 300, height: 300));
    await tester.tap(find.byTooltip('Text (T)'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
    final painter = documentPainter(tester);
    final text = (painter.document.elements.single as TextElement).text;
    expect(text.fontSize, closeTo(6 * 4 / painter.displayScale, 1e-6));
    expect(text.fontSize, lessThan(48));

    final canvasCenter = tester.getCenter(find.byType(SketchCanvas));
    await tester.tap(find.byTooltip('Width: 6'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thick (12)'));
    await tester.pumpAndSettle();
    await tester.tapAt(canvasCenter + const Offset(-80, 60));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Width: 12'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thin (3)'));
    await tester.pumpAndSettle();
    await tester.tapAt(canvasCenter + const Offset(80, 60));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();

    final updatedPainter = documentPainter(tester);
    final texts = updatedPainter.document.elements
        .whereType<TextElement>()
        .map((e) => e.text)
        .toList();
    expect(texts.length, 3);
    final scale = updatedPainter.displayScale;
    expect(texts[1].fontSize, closeTo(12 * 4 / scale, 1e-6));
    expect(texts[2].fontSize, closeTo(3 * 4 / scale, 1e-6));
  });

  testWidgets('double-tapping text with select tool edits it in place', (
    tester,
  ) async {
    await pumpEditor(tester);
    await tester.tap(find.byTooltip('Text (T)'));
    await tester.pump();
    final canvasCenter = tester.getCenter(find.byType(SketchCanvas));
    await tester.tapAt(canvasCenter);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hello');
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
    final originalId = documentPainter(tester).document.elements.single.id;

    TextElement singleText() =>
        documentPainter(tester).document.elements.single as TextElement;

    final initialBounds = singleText().text.bounds;
    final textTapPoint = screenOfPaper(
      tester,
      initialBounds.centerX,
      initialBounds.centerY,
    );
    await tester.tap(find.byTooltip('Select (V)'));
    await tester.pump();
    await tester.tapAt(textTapPoint);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(textTapPoint);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'Hello',
    );
    await tester.enterText(find.byType(TextField), 'Updated');
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
    expect(documentPainter(tester).document.elements.length, 1);
    final updated = singleText().text;
    expect(updated.id, originalId);
    expect(updated.text, 'Updated');
    expect(updated.bounds.width, greaterThan(initialBounds.width));

    // The Text tool also edits existing text instead of stacking a new label.
    await tester.tap(find.byTooltip('Text (T)'));
    await tester.pump();
    final updatedBounds = singleText().text.bounds;
    await tester.tapAt(
      screenOfPaper(tester, updatedBounds.centerX, updatedBounds.centerY),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'Updated',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(documentPainter(tester).document.elements.length, 1);
  });

  testWidgets('cannot close while exporting and pops with saved path', (
    tester,
  ) async {
    final completer = Completer<String>();
    await pumpEditor(tester, saveHandler: (doc, bg) => completer.future);
    await drawStroke(tester);
    await tester.tap(find.byTooltip('Insert'));
    await tester.pump();
    expect(find.byTooltip('Exporting…'), findsOneWidget);
    expect(iconButtonByTooltip(tester, 'Cancel').onPressed, isNull);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(SketchEditorPage), findsOneWidget);
    completer.complete('/tmp/saved_sketch.png');
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsNothing);
    expect(find.text('open-editor'), findsOneWidget);
  });

  testWidgets('top bar fits a 320px phone while idle and exporting', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final completer = Completer<String>();
    await pumpEditor(tester, saveHandler: (doc, bg) => completer.future);
    await drawStroke(tester);
    expect(tester.takeException(), isNull);
    // Compact widths drop the title but keep every action reachable.
    expect(find.text('Sketch'), findsNothing);
    expect(find.byTooltip('Undo'), findsOneWidget);
    expect(find.byTooltip('Canvas'), findsOneWidget);
    // A selection adds the delete button; the narrow top bar must still fit.
    await tester.ensureVisible(find.byTooltip('Select (V)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Select (V)'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pump();
    expect(find.byTooltip('Delete selection'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Insert'));
    await tester.pump();
    expect(find.byTooltip('Exporting…'), findsOneWidget);
    expect(find.byType(SketchEditorPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    completer.complete('/tmp/narrow_sketch.png');
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsNothing);
  });

  testWidgets('pointer cancel discards the partial stroke', (tester) async {
    await pumpEditor(tester);
    final center = tester.getCenter(find.byType(SketchCanvas));
    final gesture = await tester.startGesture(center - const Offset(30, 0));
    await gesture.moveBy(const Offset(20, 0));
    await gesture.moveBy(const Offset(20, 0));
    await gesture.cancel();
    await tester.pump();
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNull);
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNull);
  });

  testWidgets('second pointer is ignored while the first pointer draws', (
    tester,
  ) async {
    await pumpEditor(tester);
    final center = tester.getCenter(find.byType(SketchCanvas));
    final first = await tester.startGesture(center - const Offset(40, 0));
    await first.moveBy(const Offset(10, 0));
    final second = await tester.startGesture(center + const Offset(30, 60));
    await second.moveBy(const Offset(15, 0));
    await second.up();
    await tester.pump();
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNull);
    await first.moveBy(const Offset(20, 0));
    await first.up();
    await tester.pump();
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNotNull);
  });

  testWidgets('closing a dirty editor asks for discard confirmation', (
    tester,
  ) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard sketch?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsNothing);
  });

  testWidgets('closing an untouched editor closes immediately', (tester) async {
    await pumpEditor(tester);
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsNothing);
    expect(find.text('open-editor'), findsOneWidget);
  });

  testWidgets('select tool selects a stroke and shows selection bounds', (
    tester,
  ) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    expect(documentPainter(tester).selectionBounds, isNull);
    await tester.tap(find.byTooltip('Select (V)'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pump();
    expect(documentPainter(tester).selectionBounds, isNotNull);
  });

  testWidgets('dragging a selection handle resizes and commits', (
    tester,
  ) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    await tester.tap(find.byTooltip('Select (V)'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pump();
    final painter = documentPainter(tester);
    final bounds = painter.selectionBounds;
    expect(bounds, isNotNull);
    final before = painter.document.elements.single as StrokeElement;
    final gesture = await tester.startGesture(
      screenOfPaper(tester, bounds!.right, bounds.bottom),
    );
    await gesture.moveBy(const Offset(20, 20));
    await tester.pump();
    await gesture.moveBy(const Offset(20, 20));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    final after =
        documentPainter(tester).document.elements.single as StrokeElement;
    expect(after.stroke.width, greaterThan(before.stroke.width));
  });

  testWidgets('tapping a selected text handle without dragging edits text', (
    tester,
  ) async {
    await pumpEditor(tester);
    await tester.tap(find.byTooltip('Text (T)'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
    final text = singleTextOf(tester);
    await tester.tap(find.byTooltip('Select (V)'));
    await tester.pump();
    await tester.tapAt(
      screenOfPaper(tester, text.bounds.centerX, text.bounds.centerY),
    );
    await tester.pump();
    final bounds = documentPainter(tester).selectionBounds;
    expect(bounds, isNotNull);
    final handleTap = screenOfPaper(tester, bounds!.left, bounds.top);
    final firstTap = await tester.startGesture(handleTap);
    await firstTap.moveBy(const Offset(1, 1));
    await firstTap.up();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(handleTap);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'Hi',
    );
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('tapping empty canvas clears pending text double-tap', (
    tester,
  ) async {
    await pumpEditor(tester);
    await tester.tap(find.byTooltip('Text (T)'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.tap(find.widgetWithText(FilledButton, 'Done'));
    await tester.pumpAndSettle();
    final text = singleTextOf(tester);
    final textTap = screenOfPaper(
      tester,
      text.bounds.centerX,
      text.bounds.centerY,
    );
    final emptyTap = screenOfPaper(tester, 20, 20);
    await tester.tap(find.byTooltip('Select (V)'));
    await tester.pump();
    await tester.tapAt(textTap);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(emptyTap);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(textTap);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('annotate decode failure does not open the editor', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('sketch_flow_test_');
    addTearDown(() {
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (_) {}
    });
    final bad = File('${dir.path}${Platform.pathSeparator}bad.png');
    bad.writeAsBytesSync([1, 2, 3, 4, 5]);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: Text('host')),
      ),
    );
    final context = tester.element(find.byType(Scaffold));
    // Real file I/O + codec futures need the real async zone.
    final result = await tester.runAsync<String?>(
      () => SketchFlow.open(
        context,
        request: SketchRequest(backgroundPath: bad.path),
      ),
    );
    expect(result, isNull);
    await tester.pump();
    expect(find.byType(SketchEditorPage), findsNothing);
    final toasts = AppSnackBarManager().activeToasts;
    expect(
      toasts.any((t) => t.notification.message == "Couldn't load this image."),
      isTrue,
    );
    AppSnackBarManager().dismissAll();
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
  });

  testWidgets('delete selection button removes the selected element', (
    tester,
  ) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    expect(find.byTooltip('Delete selection'), findsNothing);
    await tester.tap(find.byTooltip('Select (V)'));
    await tester.pump();
    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pump();
    expect(find.byTooltip('Delete selection'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete selection'));
    await tester.pump();
    expect(find.byTooltip('Delete selection'), findsNothing);
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNull);
  });

  testWidgets('fit-screen initial paper applies after the first layout', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(
          body: SketchEditorPage(
            request: SketchRequest(),
            initialPaper: SketchPaper(width: 1536, height: 1536),
          ),
        ),
      ),
    );
    expect(find.byType(SketchCanvas), findsNothing);
    await tester.pump();
    expect(find.byType(SketchCanvas), findsOneWidget);
    final paper = documentPainter(tester).document.paper;
    expect(paper.width, 1536);
    expect(paper.height, lessThan(1536));
  });

  testWidgets(
    'annotate editor keeps Insert disabled until something is drawn',
    (tester) async {
      final src = img.Image(width: 100, height: 80);
      img.fill(src, color: img.ColorRgb8(200, 200, 200));
      final png = Uint8List.fromList(img.encodePng(src));
      final bg = (await tester.runAsync(
        () => SketchBackgroundLoader.decodeBytes(png),
      ))!;
      // The editor controller owns and disposes the background image on pop.

      await pumpEditor(
        tester,
        request: const SketchRequest(backgroundPath: 'bg.png'),
        paper: SketchPaper(
          width: bg.width.toDouble(),
          height: bg.height.toDouble(),
          backgroundPath: 'bg.png',
          backgroundPixelWidth: bg.width,
          backgroundPixelHeight: bg.height,
        ),
        backgroundImage: bg,
        saveHandler: (doc, image) async => '/tmp/annotated.png',
      );
      IconButton insertButton() => iconButtonByTooltip(tester, 'Insert');
      expect(insertButton().onPressed, isNull);
      await drawStroke(tester);
      expect(insertButton().onPressed, isNotNull);
      await tester.tap(find.byTooltip('Insert'));
      await tester.pumpAndSettle();
      expect(find.byType(SketchEditorPage), findsNothing);
      expect(find.text('open-editor'), findsOneWidget);
    },
  );

  testWidgets('paper sheet hides ratio choices while a photo underlay is set', (
    tester,
  ) async {
    final blank = SketchEditorController(
      paper: const SketchPaper(width: 1000, height: 1000),
    );
    final annotate = SketchEditorController(
      paper: const SketchPaper(
        width: 1000,
        height: 800,
        backgroundPath: 'bg.png',
        backgroundPixelWidth: 1000,
        backgroundPixelHeight: 800,
      ),
    );
    addTearDown(blank.dispose);
    addTearDown(annotate.dispose);

    Widget host(SketchEditorController controller, SketchPaperRatio? ratio) {
      return MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SketchPaperSheet(
            controller: controller,
            activeRatio: ratio,
            onSelectRatio: (_) {},
            onPickBackground: () {},
            onRemoveBackground: () {},
          ),
        ),
      );
    }

    await tester.pumpWidget(host(blank, SketchPaperRatio.square));
    expect(find.text('Square (1:1)'), findsOneWidget);
    expect(find.text('Use a photo'), findsOneWidget);

    await tester.pumpWidget(host(annotate, null));
    expect(find.text('Canvas'), findsNothing);
    expect(find.text('Square (1:1)'), findsNothing);
    expect(find.text('Use a photo'), findsOneWidget);
    expect(find.text('Remove background'), findsOneWidget);
  });

  testWidgets('crop flow enables Insert/Undo and prompts discard on close', (
    tester,
  ) async {
    final src = img.Image(width: 200, height: 100);
    img.fill(src, color: img.ColorRgb8(200, 200, 200));
    final png = Uint8List.fromList(img.encodePng(src));
    final bg = (await tester.runAsync(
      () => SketchBackgroundLoader.decodeBytes(png),
    ))!;

    await pumpEditor(
      tester,
      request: const SketchRequest(backgroundPath: 'bg.png'),
      paper: SketchPaper(
        width: bg.width.toDouble(),
        height: bg.height.toDouble(),
        backgroundPath: 'bg.png',
        backgroundPixelWidth: bg.width,
        backgroundPixelHeight: bg.height,
      ),
      backgroundImage: bg,
    );

    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNull);
    await tester.tap(find.byTooltip('Crop (X)'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchCropBar), findsOneWidget);
    expect(find.byType(SketchCropOverlay), findsOneWidget);
    expect(find.byType(SketchToolBar), findsNothing);
    expect(find.text('Crop image'), findsOneWidget);

    await tester.tap(find.text('1:1'));
    await tester.pump();
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();

    expect(find.byType(SketchCropBar), findsNothing);
    expect(find.byType(SketchToolBar), findsOneWidget);
    expect(documentPainter(tester).document.isCropped, isTrue);
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNotNull);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNotNull);

    // Closing with only a crop change asks for discard confirmation.
    await tester.tap(find.byTooltip('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Discard sketch?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchEditorPage), findsOneWidget);
  });

  testWidgets('crop overlay smoothly shrinks locked corner and moves box', (
    tester,
  ) async {
    final c = SketchEditorController(
      paper: const SketchPaper(
        width: 200,
        height: 100,
        backgroundPath: 'bg.png',
        backgroundPixelWidth: 200,
        backgroundPixelHeight: 100,
      ),
    );
    addTearDown(c.dispose);
    c.enterCropMode();
    c.setCropRatio(SketchCropRatio.square);
    // Centered 100x100 square -> screen (100, 0, 200, 200) at scale 2.0.
    expect(c.cropRect, const SketchRect(50, 0, 100, 100));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 440,
              height: 240,
              child: ListenableBuilder(
                listenable: c,
                builder: (context, _) => SketchCropOverlay(
                  controller: c,
                  origin: const Offset(20, 20),
                  displayScale: 2.0,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // Drag bottom-right corner (320, 220) left by 40 screen px (dy = 0).
    // Orthogonal projection should shrink the square smoothly instead of stalling.
    final cornerGesture = await tester.startGesture(const Offset(320, 220));
    await cornerGesture.moveBy(const Offset(-40, 0));
    await cornerGesture.up();
    await tester.pump();
    expect(c.cropRect!.width, closeTo(c.cropRect!.height, 1e-6));
    expect(c.cropRect!.width, lessThan(100));

    final beforeLeft = c.cropRect!.left;
    final moveGesture = await tester.startGesture(
      Offset(20 + c.cropRect!.centerX * 2, 20 + c.cropRect!.centerY * 2),
    );
    await moveGesture.moveBy(const Offset(20, 0));
    await moveGesture.up();
    await tester.pump();
    expect(c.cropRect!.left, closeTo(beforeLeft + 10, 1e-6));
  });

  testWidgets('entering crop mode mid-stroke aborts active stroke cleanly', (
    tester,
  ) async {
    final src = img.Image(width: 200, height: 100);
    img.fill(src, color: img.ColorRgb8(200, 200, 200));
    final png = Uint8List.fromList(img.encodePng(src));
    final bg = (await tester.runAsync(
      () => SketchBackgroundLoader.decodeBytes(png),
    ))!;

    await pumpEditor(
      tester,
      request: const SketchRequest(backgroundPath: 'bg.png'),
      paper: SketchPaper(
        width: bg.width.toDouble(),
        height: bg.height.toDouble(),
        backgroundPath: 'bg.png',
        backgroundPixelWidth: bg.width,
        backgroundPixelHeight: bg.height,
      ),
      backgroundImage: bg,
    );

    final center = tester.getCenter(find.byType(SketchCanvas));
    final gesture = await tester.startGesture(center - const Offset(30, 0));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    await tester.pumpAndSettle();
    expect(find.byType(SketchCropBar), findsOneWidget);

    await gesture.up();
    await tester.pump();
    expect(documentPainter(tester).document.elements, isEmpty);
  });

  testWidgets('crop bar fits a 320px narrow phone without overflow', (
    tester,
  ) async {
    final c = SketchEditorController(
      paper: const SketchPaper(
        width: 1920,
        height: 1080,
        backgroundPath: 'bg.png',
        backgroundPixelWidth: 1920,
        backgroundPixelHeight: 1080,
      ),
    );
    addTearDown(c.dispose);
    c.enterCropMode();

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(width: 320, child: SketchCropBar(controller: c)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('1920 × 1080'), findsOneWidget);
  });

  testWidgets(
    'speed-synthesized pen pressure scales in screen dp across paper sizes',
    (tester) async {
      Future<double> swipeEndPressure(SketchPaper paper, ui.Image? bg) async {
        await pumpEditor(
          tester,
          request: paper.hasBackground
              ? SketchRequest(backgroundPath: paper.backgroundPath)
              : const SketchRequest(initialRatio: SketchPaperRatio.square),
          paper: paper,
          backgroundImage: bg,
        );
        final canvas = find.byType(SketchCanvas);
        final center = tester.getCenter(canvas);
        // 16 screen dp per 50ms = 320 dp/s (raw pressure ~0.733).
        var pos = center - const Offset(40, 0);
        var t = Duration.zero;
        final pointer = TestPointer(1, ui.PointerDeviceKind.touch);
        await tester.sendEventToBinding(pointer.down(pos, timeStamp: t));
        await tester.pump();
        for (var i = 0; i < 6; i++) {
          t += const Duration(milliseconds: 50);
          pos += const Offset(16, 0);
          await tester.sendEventToBinding(pointer.move(pos, timeStamp: t));
          await tester.pump();
        }
        await tester.sendEventToBinding(
          pointer.up(timeStamp: t + const Duration(milliseconds: 16)),
        );
        await tester.pump();
        final doc = documentPainter(tester).document;
        final stroke = (doc.elements.last as StrokeElement).stroke;
        final pressures = stroke.points.map((p) => p.pressure).toList();
        expect(
          pressures.every((p) => p > SketchGeometry.minPressure + 0.35),
          isTrue,
        );
        final endP = pressures.last;
        await tester.tap(find.byTooltip('Cancel'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        return endP;
      }

      final blankPressure = await swipeEndPressure(
        const SketchPaper(width: 400, height: 400),
        null,
      );

      final src = img.Image(width: 200, height: 200);
      img.fill(src, color: img.ColorRgb8(220, 220, 220));
      final png = Uint8List.fromList(img.encodePng(src));
      final bg = (await tester.runAsync(
        () => SketchBackgroundLoader.decodeBytes(png),
      ))!;

      final largePaperPressure = await swipeEndPressure(
        const SketchPaper(
          width: 2000,
          height: 2000,
          backgroundPath: 'bg.png',
          backgroundPixelWidth: 200,
          backgroundPixelHeight: 200,
        ),
        bg,
      );

      expect((blankPressure - largePaperPressure).abs(), lessThan(0.05));
    },
  );
}
