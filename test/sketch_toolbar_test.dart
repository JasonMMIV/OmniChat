import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/core/services/sketch/sketch_export_policy.dart';
import 'package:OmniChat/features/sketch/controllers/sketch_editor_controller.dart';
import 'package:OmniChat/features/sketch/models/sketch_request.dart';
import 'package:OmniChat/features/sketch/painters/sketch_painter.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_canvas.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_color_picker.dart';
import 'package:OmniChat/features/sketch/widgets/sketch_editor_page.dart';
import 'package:OmniChat/icons/lucide_adapter.dart';
import 'package:OmniChat/l10n/app_localizations.dart';

Future<void> pumpEditor(WidgetTester tester) async {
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
                    builder: (_) => const SketchEditorPage(
                      request: SketchRequest(
                        initialRatio: SketchPaperRatio.square,
                      ),
                      initialPaper: SketchPaper(width: 1000, height: 1000),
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
    expect(find.text('Calligraphy'), findsOneWidget);
    expect(find.text('Highlighter'), findsOneWidget);
    expect(find.text('Dashed'), findsOneWidget);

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

  testWidgets('width options share the tool row and scale to dp width', (
    tester,
  ) async {
    await pumpEditor(tester);
    final width12 = find.byTooltip('Width: 12');
    final brushButton = find.byTooltip('Pen (B)');
    expect(find.byTooltip('Width: 3'), findsOneWidget);
    expect(find.byTooltip('Width: 6'), findsOneWidget);
    expect(width12, findsOneWidget);
    expect(tester.getCenter(width12).dy, tester.getCenter(brushButton).dy);
    final custom = find.byTooltip('Custom color');
    expect(
      tester.getCenter(custom).dy,
      greaterThan(tester.getCenter(brushButton).dy),
    );

    await drawStroke(tester);
    final painter1 = documentPainter(tester);
    final stroke1 = (painter1.document.elements.single as StrokeElement).stroke;
    expect(stroke1.width, closeTo(6 / painter1.displayScale, 1e-6));

    await tester.tap(width12);
    await tester.pump();
    await drawStroke(tester);
    final painter2 = documentPainter(tester);
    final stroke2 = (painter2.document.elements.last as StrokeElement).stroke;
    expect(stroke2.width, closeTo(12 / painter2.displayScale, 1e-6));
  });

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
    expect(SketchBrushKind.marker.widthScale, 1.0);
    expect(SketchBrushKind.flat.widthScale, 2.5);
    expect(SketchBrushKind.calligraphy.widthScale, 2.5);
    expect(SketchBrushKind.highlighter.widthScale, 4.0);
    expect(SketchBrushKind.dashed.widthScale, 1.0);
    expect(SketchBrushKind.highlighter.opacity, 0.4);
    expect(SketchBrushKind.pen.opacity, 1.0);
  });
}
