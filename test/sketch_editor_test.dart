import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/core/services/sketch/sketch_export_policy.dart';
import 'package:OmniChat/features/sketch/models/sketch_request.dart';
import 'package:OmniChat/features/sketch/painters/sketch_painter.dart';
import 'package:OmniChat/features/sketch/services/sketch_flow.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_canvas.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_editor_page.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/shared/widgets/snackbar.dart';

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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('blank editor disables undo/redo/clear/insert', (tester) async {
    await pumpEditor(tester);
    expect(find.byType(SketchEditorPage), findsOneWidget);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNull);
    expect(iconButtonByTooltip(tester, 'Redo').onPressed, isNull);
    expect(iconButtonByTooltip(tester, 'Clear').onPressed, isNull);
    expect(find.text('Draw something here'), findsOneWidget);
    final insert = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Insert'),
    );
    expect(insert.onPressed, isNull);
  });

  testWidgets('drawing enables insert and undo/redo work', (tester) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    expect(find.text('Draw something here'), findsNothing);
    expect(iconButtonByTooltip(tester, 'Undo').onPressed, isNotNull);
    expect(iconButtonByTooltip(tester, 'Clear').onPressed, isNotNull);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Insert'))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Insert'))
          .onPressed,
      isNull,
    );
    expect(iconButtonByTooltip(tester, 'Redo').onPressed, isNotNull);
    await tester.tap(find.byTooltip('Redo'));
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Insert'))
          .onPressed,
      isNotNull,
    );
  });

  testWidgets('clear asks for confirmation and is undoable', (tester) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    await tester.tap(find.byTooltip('Clear'));
    await tester.pumpAndSettle();
    expect(find.text('Clear canvas?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Clear'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Insert'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byTooltip('Undo'));
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Insert'))
          .onPressed,
      isNotNull,
    );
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

  testWidgets('cannot close while exporting and pops with saved path', (
    tester,
  ) async {
    final completer = Completer<String>();
    await pumpEditor(tester, saveHandler: (doc, bg) => completer.future);
    await drawStroke(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Insert'));
    await tester.pump();
    expect(find.text('Exporting…'), findsOneWidget);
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
    expect(find.byTooltip('Paper'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Insert'));
    await tester.pump();
    expect(find.text('Exporting…'), findsOneWidget);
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
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Insert'))
          .onPressed,
      isNull,
    );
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
}
