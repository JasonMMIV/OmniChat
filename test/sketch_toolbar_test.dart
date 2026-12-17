import 'dart:math' as math;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/core/services/sketch/sketch_export_policy.dart';
import 'package:OmniChat/features/sketch/controllers/sketch_editor_controller.dart';
import 'package:OmniChat/features/sketch/models/sketch_request.dart';
import 'package:OmniChat/features/sketch/painters/sketch_painter.dart';
import 'package:OmniChat/features/sketch/services/sketch_exporter.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_canvas.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_color_picker.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_editor_page.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_tool_bar.dart';
import 'package:OmniChat/icons/lucide_adapter.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

Future<void> pumpEditor(
  WidgetTester tester, {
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

  testWidgets('canvas uses full fit scale without an extra inset', (
    tester,
  ) async {
    await pumpEditor(tester);
    final size = tester.getSize(find.byType(SketchCanvas));
    final painter = documentPainter(tester);
    final expected = math.min(size.width / 1000, size.height / 1000);
    expect(painter.displayScale, closeTo(expected, 1e-6));
  });

  testWidgets('paper shadow has no shifted white backing rect', (tester) async {
    await pumpEditor(tester);
    final shadowBox = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey<String>('sketch-paper-shadow')),
    );
    final decoration = shadowBox.decoration as BoxDecoration;
    expect(decoration.color, isNull);
    expect(decoration.boxShadow, isNotEmpty);
    expect(
      find.byKey(const ValueKey<String>('sketch-paper-shadow-clip')),
      findsOneWidget,
    );
  });

  testWidgets('top bar uses ratio paper icon and circular check insert', (
    tester,
  ) async {
    await pumpEditor(tester);
    expect(find.byIcon(Lucide.Ratio), findsOneWidget);
    expect(find.byIcon(Lucide.Square), findsNothing);
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNull);
    expect(
      find.descendant(
        of: find.byTooltip('Insert'),
        matching: find.byIcon(Lucide.Check),
      ),
      findsOneWidget,
    );
    await drawStroke(tester);
    expect(iconButtonByTooltip(tester, 'Insert').onPressed, isNotNull);
  });

  testWidgets('brushes collapse into one menu button', (tester) async {
    await pumpEditor(tester);
    expect(find.byTooltip('Pen (B)'), findsOneWidget);
    expect(find.byTooltip('Marker (M)'), findsNothing);
    expect(find.text('Marker'), findsNothing);

    await tester.tap(find.byTooltip('Pen (B)'));
    await tester.pumpAndSettle();
    expect(find.text('Marker'), findsOneWidget);
    expect(find.text('Flat pen'), findsOneWidget);
    expect(find.text('Calligraphy brush'), findsOneWidget);
    expect(find.text('Highlighter'), findsOneWidget);
    expect(find.text('Dashed'), findsOneWidget);
    expect(find.byIcon(Lucide.Brush), findsOneWidget);
    expect(find.byIcon(Lucide.Paintbrush), findsNothing);
    expect(find.byIcon(Lucide.SquareDashed), findsNothing);

    await tester.tap(find.text('Marker'));
    await tester.pumpAndSettle();
    expect(find.text('Marker'), findsNothing);
    expect(find.byTooltip('Marker (M)'), findsOneWidget);

    await drawStroke(tester);
    final painter = documentPainter(tester);
    final stroke = (painter.document.elements.single as StrokeElement).stroke;
    expect(stroke.brush, SketchBrushKind.marker);
    expect(stroke.width, closeTo(6 / painter.displayScale, 1e-6));
  });

  testWidgets('brush button returns to the last brush from another tool', (
    tester,
  ) async {
    await pumpEditor(tester);
    await tester.tap(find.byTooltip('Select (V)'));
    await tester.pump();
    expect(find.byTooltip('Pen (B)'), findsOneWidget);

    await tester.tap(find.byTooltip('Pen (B)'));
    await tester.pumpAndSettle();
    expect(find.text('Marker'), findsNothing);
    await drawStroke(tester);
    final stroke =
        (documentPainter(tester).document.elements.single as StrokeElement)
            .stroke;
    expect(stroke.brush, SketchBrushKind.pen);
  });

  testWidgets('tapping the canvas closes the color picker', (tester) async {
    await pumpEditor(tester);
    await tester.tap(find.byTooltip('Custom color'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchColorPicker), findsOneWidget);

    await tester.tapAt(tester.getCenter(find.byType(SketchCanvas)));
    await tester.pump();
    expect(find.byType(SketchColorPicker), findsNothing);
  });

  testWidgets('eraser clears ink live while dragging', (tester) async {
    await pumpEditor(tester);
    await drawStroke(tester);
    await tester.tap(find.byTooltip('Eraser (E)'));
    await tester.pump();
    final canvas = find.byType(SketchCanvas);
    final gesture = await tester.startGesture(tester.getCenter(canvas));
    await gesture.moveBy(const Offset(20, 0));
    await tester.pump();
    final painter = documentPainter(tester);
    expect(painter.activeEraser, isNotNull);
    expect(painter.document.elements.whereType<EraseElement>(), isEmpty);
    final overlay = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<SketchOverlayPainter>()
        .single;
    expect(overlay.activeStroke, isNull);
    await gesture.up();
    await tester.pump();
    final after = documentPainter(tester);
    expect(after.activeEraser, isNull);
    expect(after.document.elements.whereType<EraseElement>(), isNotEmpty);
  });

  testWidgets('width collapses into one menu button and scales to dp width', (
    tester,
  ) async {
    await pumpEditor(tester);
    final widthButton = find.byTooltip('Width: 6');
    final brushButton = find.byTooltip('Pen (B)');
    expect(widthButton, findsOneWidget);
    expect(find.byTooltip('Width: 3'), findsNothing);
    expect(find.byTooltip('Width: 12'), findsNothing);
    expect(tester.getCenter(widthButton).dy, tester.getCenter(brushButton).dy);
    expect(
      find.descendant(
        of: find.byType(SketchToolBar),
        matching: find.byType(Spacer),
      ),
      findsNothing,
    );
    final toolRow = tester.widget<Row>(
      find
          .descendant(
            of: find.byType(SketchToolBar),
            matching: find.byType(Row),
          )
          .first,
    );
    expect(toolRow.mainAxisAlignment, MainAxisAlignment.center);
    expect(
      find.descendant(of: widthButton, matching: find.byType(CustomPaint)),
      findsNothing,
    );
    final custom = find.byTooltip('Custom color');
    expect(
      tester.getCenter(custom).dy,
      greaterThan(tester.getCenter(brushButton).dy),
    );

    await drawStroke(tester);
    final painter1 = documentPainter(tester);
    final stroke1 = (painter1.document.elements.single as StrokeElement).stroke;
    expect(stroke1.width, closeTo(6 / painter1.displayScale, 1e-6));

    await tester.tap(widthButton);
    await tester.pumpAndSettle();
    expect(find.text('Thin (3)'), findsOneWidget);
    expect(find.text('Medium (6)'), findsOneWidget);
    expect(find.text('Thick (12)'), findsOneWidget);

    await tester.tap(find.text('Thick (12)'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Width: 12'), findsOneWidget);
    await drawStroke(tester);
    final painter2 = documentPainter(tester);
    final stroke2 = (painter2.document.elements.last as StrokeElement).stroke;
    expect(stroke2.width, closeTo(12 / painter2.displayScale, 1e-6));
  });

  testWidgets(
    'crop button is hidden on blank paper and at right end with background',
    (tester) async {
      await pumpEditor(tester);
      expect(find.byTooltip('Crop (X)'), findsNothing);
      expect(find.byIcon(Lucide.Crop), findsNothing);
      await tester.tap(find.byTooltip('Cancel'));
      await tester.pumpAndSettle();

      final src = img.Image(width: 120, height: 90);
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
      final cropButton = find.byTooltip('Crop (X)');
      final eraserButton = find.byTooltip('Eraser (E)');
      expect(cropButton, findsOneWidget);
      expect(
        tester.getCenter(cropButton).dx,
        greaterThan(tester.getCenter(eraserButton).dx),
      );
    },
  );

  testWidgets('custom color opens a gradient picker without HSV labels', (
    tester,
  ) async {
    await pumpEditor(tester);
    await tester.tap(find.byTooltip('Custom color'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchColorPicker), findsOneWidget);
    expect(find.text('H'), findsNothing);
    expect(find.text('S'), findsNothing);
    expect(find.text('V'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('sketch-color-hue')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('sketch-color-saturation')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('sketch-color-value')),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Custom color'));
    await tester.pumpAndSettle();
    expect(find.byType(SketchColorPicker), findsNothing);
  });

  testWidgets('color picker sliders update custom color live', (tester) async {
    final controller = SketchEditorController(
      paper: const SketchPaper(width: 1000, height: 1000),
    );
    addTearDown(controller.dispose);
    controller.onCustomColorTap();
    expect(controller.usingCustomColor, isTrue);
    expect(controller.pickingColor, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: SketchColorPicker(controller: controller),
            ),
          ),
        ),
      ),
    );

    final hue = find.byKey(const ValueKey<String>('sketch-color-hue'));
    final rect = tester.getRect(hue);
    final initial = HSVColor.fromColor(Color(controller.customColor!));
    final expected =
        HSVColor.fromAHSV(
          1,
          0,
          initial.saturation,
          initial.value,
        ).toColor().toARGB32() |
        0xFF000000;
    await tester.tapAt(Offset(rect.left + 14, rect.center.dy));
    await tester.pump();
    expect(controller.color, expected);
    expect(controller.customColor, expected);
    expect(controller.usingCustomColor, isTrue);
    expect(controller.pickingColor, isTrue);
  });

  test('brushes carry distinct width scales and opacity', () {
    expect(SketchBrushKind.pen.widthScale, 1.0);
    expect(SketchBrushKind.marker.widthScale, 1.6);
    expect(SketchBrushKind.flat.widthScale, 2.5);
    expect(SketchBrushKind.calligraphy.widthScale, 2.5);
    expect(SketchBrushKind.highlighter.widthScale, 4.0);
    expect(SketchBrushKind.dashed.widthScale, 1.0);
    expect(SketchBrushKind.highlighter.opacity, 0.4);
    expect(SketchBrushKind.pen.opacity, 1.0);
  });

  testWidgets(
    'toolbar with crop fits 320px phone without overflow and centers on 1200px desktop',
    (tester) async {
      final controller = SketchEditorController(
        paper: const SketchPaper(
          width: 1200,
          height: 800,
          backgroundPath: 'bg.png',
          backgroundPixelWidth: 1200,
          backgroundPixelHeight: 800,
        ),
      );
      addTearDown(controller.dispose);
      expect(controller.canCrop, isTrue);

      Widget host(double width) => MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: width,
              child: SketchToolBar(controller: controller),
            ),
          ),
        ),
      );

      await tester.pumpWidget(host(320));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Crop (X)'), findsOneWidget);

      await tester.pumpWidget(host(1200));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final widthBtn = find.byTooltip('Width: 6');
      final cropBtn = find.byTooltip('Crop (X)');
      final leftEdge = tester.getTopLeft(widthBtn).dx;
      final rightEdge = tester.getTopRight(cropBtn).dx;
      final groupMidX = (leftEdge + rightEdge) / 2;
      final barCenterX = tester.getCenter(find.byType(SketchToolBar)).dx;
      expect(groupMidX, closeTo(barCenterX, 1.0));
      // 6 buttons * 40px + 5 gaps * 10px = 290px total span.
      expect(rightEdge - leftEdge, closeTo(290.0, 1.0));
    },
  );
}
