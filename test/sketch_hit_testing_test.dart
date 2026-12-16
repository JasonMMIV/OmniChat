import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/sketch/sketch_document.dart';
import 'package:OmniChat/core/services/sketch/sketch_hit_testing.dart';

SketchStroke _stroke(
  String id,
  List<SketchPoint> points, {
  SketchBrushKind brush = SketchBrushKind.pen,
  double width = 6,
}) {
  return SketchStroke(
    id: id,
    brush: brush,
    color: 0xFF000000,
    width: width,
    points: points,
  );
}

void main() {
  const paper = SketchPaper(width: 1000, height: 1000);

  test('stroke hit test uses width/2 + tolerance', () {
    final doc = SketchDocument(
      paper: paper,
      elements: [
        StrokeElement(
          _stroke('s1', const [SketchPoint(0, 100), SketchPoint(200, 100)]),
        ),
      ],
    );
    expect(SketchHitTesting.hitTest(doc, 100, 103), isA<StrokeElement>());
    // width/2 + tolerance = 3 + 6 = 9
    expect(SketchHitTesting.hitTest(doc, 100, 108), isNotNull);
    expect(SketchHitTesting.hitTest(doc, 100, 120), isNull);
    expect(SketchHitTesting.hitTest(doc, 250, 100), isNull);
  });

  test('text hit test uses cached bounds expanded by tolerance', () {
    final text = SketchText(
      id: 't1',
      text: 'hi',
      x: 10,
      y: 10,
      maxWidth: 100,
      color: 0xFF000000,
      fontSize: 20,
      bounds: const SketchRect(10, 10, 50, 20),
    );
    final doc = SketchDocument(paper: paper, elements: [TextElement(text)]);
    expect(SketchHitTesting.hitTest(doc, 30, 20), isA<TextElement>());
    expect(SketchHitTesting.hitTest(doc, 65, 20), isA<TextElement>());
    expect(SketchHitTesting.hitTest(doc, 80, 20), isNull);
  });

  test('box select returns intersecting elements', () {
    final stroke = StrokeElement(
      _stroke('s1', const [SketchPoint(0, 0), SketchPoint(100, 100)]),
    );
    final other = StrokeElement(
      _stroke('s2', const [SketchPoint(500, 500), SketchPoint(600, 600)]),
    );
    final doc = SketchDocument(paper: paper, elements: [stroke, other]);
    final hits = SketchHitTesting.boxSelect(
      doc,
      const SketchRect(40, 40, 100, 100),
    );
    expect(hits.map((e) => e.id).toList(), ['s1']);
    final miss = SketchHitTesting.boxSelect(
      doc,
      const SketchRect(200, 200, 50, 50),
    );
    expect(miss, isEmpty);
  });

  test('eraser elements are never selectable', () {
    final stroke = StrokeElement(
      _stroke('s1', const [SketchPoint(0, 100), SketchPoint(200, 100)]),
    );
    final eraser = EraseElement(
      _stroke('e1', const [SketchPoint(0, 100), SketchPoint(200, 100)]),
    );
    final doc = SketchDocument(paper: paper, elements: [stroke, eraser]);
    final hit = SketchHitTesting.hitTest(doc, 100, 100);
    expect(hit, isNotNull);
    expect(hit!.id, 's1');
    expect(hit, isNot(isA<EraseElement>()));
    final box = SketchHitTesting.boxSelect(
      doc,
      const SketchRect(-10, 0, 500, 300),
    );
    expect(box.every((e) => e is! EraseElement), isTrue);
    expect(box.map((e) => e.id).toList(), ['s1']);
  });

  test('distanceToPolyline handles single points and segments', () {
    expect(
      SketchHitTesting.distanceToPolyline(const [SketchPoint(5, 5)], 0, 0),
      closeTo(7.0710678, 1e-4),
    );
    expect(
      SketchHitTesting.distanceToPolyline(
        const [SketchPoint(0, 0), SketchPoint(10, 0)],
        5,
        3,
      ),
      closeTo(3, 1e-9),
    );
  });
}
