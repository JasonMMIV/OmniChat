import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/sketch/sketch_geometry.dart';

void main() {
  group('SketchGeometry', () {
    test('minPointDistance uses max(1.2, 1.5 / scale)', () {
      expect(SketchGeometry.minPointDistance(1.0), 1.5);
      expect(SketchGeometry.minPointDistance(0.24), closeTo(6.25, 1e-9));
      expect(SketchGeometry.minPointDistance(2.0), 1.2);
      expect(SketchGeometry.minPointDistance(0), 1.2);
    });

    test('decimate drops points closer than the threshold', () {
      final points = <SketchPoint>[
        const SketchPoint(0, 0),
        const SketchPoint(1, 0),
        const SketchPoint(5, 0),
        const SketchPoint(5.5, 0),
        const SketchPoint(10, 0),
      ];
      final out = SketchGeometry.decimate(points, 2.0);
      expect(out.map((p) => p.x).toList(), [0, 5, 10]);
    });

    test('chaikin preserves endpoints and interpolates pressure', () {
      const points = <SketchPoint>[
        SketchPoint(0, 0, 0.4),
        SketchPoint(10, 0, 1.0),
      ];
      final out = SketchGeometry.chaikin(points, iterations: 2);
      expect(out.first.x, 0);
      expect(out.first.y, 0);
      expect(out.first.pressure, closeTo(0.4, 1e-9));
      expect(out.last.x, 10);
      expect(out.last.y, 0);
      expect(out.last.pressure, closeTo(1.0, 1e-9));
      expect(out.length, 8);
      expect(out[1].pressure, closeTo(0.4375, 1e-9));
    });

    test('chaikin truncates to maxPoints and keeps the final endpoint', () {
      final points = List.generate(100, (i) => SketchPoint(i.toDouble(), 0));
      final out = SketchGeometry.chaikin(points, iterations: 2, maxPoints: 120);
      expect(out.length, 120);
      expect(out.last.x, 99);
      expect(out.first.x, 0);
    });

    test('ribbonPolygon offsets left and right around a horizontal line', () {
      const points = <SketchPoint>[SketchPoint(0, 0), SketchPoint(10, 0)];
      final polygon = SketchGeometry.ribbonPolygon(points, (i, dx, dy) => 2.0);
      expect(polygon.length, 4);
      expect(polygon[0].x, closeTo(0, 1e-9));
      expect(polygon[0].y, closeTo(2, 1e-9));
      expect(polygon[1].x, closeTo(10, 1e-9));
      expect(polygon[1].y, closeTo(2, 1e-9));
      expect(polygon[2].x, closeTo(10, 1e-9));
      expect(polygon[2].y, closeTo(-2, 1e-9));
      expect(polygon[3].x, closeTo(0, 1e-9));
      expect(polygon[3].y, closeTo(-2, 1e-9));
    });

    test('dashedSegments splits a straight line into dash segments', () {
      const points = <SketchPoint>[SketchPoint(0, 0), SketchPoint(10, 0)];
      final segments = SketchGeometry.dashedSegments(
        points,
        dashLength: 4,
        gapLength: 2,
      );
      expect(segments.length, 2);
      expect(segments[0].first.x, closeTo(0, 1e-9));
      expect(segments[0].last.x, closeTo(4, 1e-9));
      expect(segments[1].first.x, closeTo(6, 1e-9));
      expect(segments[1].last.x, closeTo(10, 1e-9));
    });

    test('pen pressure and speed mappings', () {
      expect(SketchGeometry.penWidthFactor(0.25), closeTo(0.35, 1e-9));
      expect(SketchGeometry.penWidthFactor(1.0), closeTo(1.0, 1e-9));
      expect(SketchGeometry.penWidthFactor(0.0), closeTo(0.35, 1e-9));
      expect(SketchGeometry.pressureFromSpeed(0), 1.0);
      expect(SketchGeometry.pressureFromSpeed(600), closeTo(0.5, 1e-9));
      expect(SketchGeometry.pressureFromSpeed(1200), 0.25);
      expect(SketchGeometry.pressureFromSpeed(9999), 0.25);
      expect(
        SketchGeometry.calligraphyWidthFactor(0),
        closeTo(0.35 + 0.65 * math.sin(math.pi / 4), 1e-6),
      );
    });

    test('boundsOfPoints includes padding', () {
      const points = <SketchPoint>[SketchPoint(10, 20), SketchPoint(30, 50)];
      final bounds = SketchGeometry.boundsOfPoints(points, padding: 2);
      expect(bounds, const SketchRect(8, 18, 24, 34));
    });
  });
}
