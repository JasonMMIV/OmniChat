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
    });

    test('flat nib is narrow along its 45 degree axis', () {
      final angle = SketchGeometry.flatNibAngle;
      expect(
        SketchGeometry.flatNibHalfWidth(100, math.cos(angle), math.sin(angle)),
        closeTo(10, 1e-6),
      );
      expect(
        SketchGeometry.flatNibHalfWidth(100, -math.sin(angle), math.cos(angle)),
        closeTo(50, 1e-6),
      );
    });

    test('flatNibTangentOffset returns exact non-degenerate ellipse tangent for all angles', () {
      final t45 = SketchGeometry.flatNibTangentOffset(100, 1, 1);
      expect(t45.x + t45.y, closeTo(0, 1e-6));
      expect(math.sqrt(t45.x * t45.x + t45.y * t45.y), closeTo(10.0, 1e-6));

      final t135 = SketchGeometry.flatNibTangentOffset(100, -1, 1);
      expect(-t135.x + t135.y, closeTo(0, 1e-6));
      expect(math.sqrt(t135.x * t135.x + t135.y * t135.y), closeTo(50.0, 1e-6));

      final tHoriz = SketchGeometry.flatNibTangentOffset(100, 1, 0);
      expect(
        tHoriz.y.abs(),
        closeTo(SketchGeometry.flatNibHalfWidth(100, 1, 0), 1e-6),
      );

      expect(SketchGeometry.flatNibTangentOffset(100, 0, 0), (x: 0.0, y: 0.0));
      expect(SketchGeometry.flatNibTangentOffset(0, 10, 10), (x: 0.0, y: 0.0));
    });

    test('calligraphy and pen tapers match rikkahub ranges', () {
      expect(SketchGeometry.calligraphyStartFactor(0, 40), closeTo(0.6, 1e-9));
      expect(SketchGeometry.calligraphyStartFactor(40, 40), closeTo(1.0, 1e-9));
      expect(SketchGeometry.calligraphyEndFactor(0, 40), closeTo(0.12, 1e-9));
      expect(SketchGeometry.calligraphyEndFactor(100, 40), closeTo(1.0, 1e-9));
      expect(SketchGeometry.calligraphyPressureFactor(1), closeTo(1.3, 1e-9));
      expect(SketchGeometry.calligraphyPressureFactor(0), closeTo(0.25, 1e-9));
      expect(
        SketchGeometry.penEdgeFactor(
          distanceTraveled: 0,
          distanceRemaining: 100,
          size: 10,
        ),
        closeTo(0.65, 1e-9),
      );
      expect(
        SketchGeometry.penEdgeFactor(
          distanceTraveled: 100,
          distanceRemaining: 0,
          size: 10,
        ),
        closeTo(0.3, 1e-9),
      );
      expect(
        SketchGeometry.penEdgeFactor(
          distanceTraveled: 100,
          distanceRemaining: 100,
          size: 10,
        ),
        closeTo(1.0, 1e-9),
      );
    });

    test('boundsOfPoints includes padding', () {
      const points = <SketchPoint>[SketchPoint(10, 20), SketchPoint(30, 50)];
      final bounds = SketchGeometry.boundsOfPoints(points, padding: 2);
      expect(bounds, const SketchRect(8, 18, 24, 34));
    });

    test('clampCropRect and fitCropRectToAspect stay inside paper bounds', () {
      final clamped = SketchGeometry.clampCropRect(
        const SketchRect(-20, 10, 250, 10),
        paperWidth: 200,
        paperHeight: 150,
        minSize: 30,
      );
      expect(clamped.left, 0);
      expect(clamped.top, 10);
      expect(clamped.width, 200);
      expect(clamped.height, 30);

      final fitted = SketchGeometry.fitCropRectToAspect(
        const SketchRect(20, 10, 160, 120),
        targetAspect: 1.0,
        paperWidth: 200,
        paperHeight: 150,
        minSize: 30,
      );
      expect(fitted.width, closeTo(fitted.height, 1e-6));
      expect(fitted.left >= 0 && fitted.right <= 200, isTrue);
      expect(fitted.top >= 0 && fitted.bottom <= 150, isTrue);
      expect(fitted.centerX, closeTo(100, 1e-6));
      expect(fitted.centerY, closeTo(70, 1e-6));

      expect(
        SketchGeometry.isFullPaperRect(
          const SketchRect(0.2, 0.1, 199.8, 149.9),
          200,
          150,
        ),
        isTrue,
      );
      expect(
        SketchGeometry.isFullPaperRect(
          const SketchRect(10, 0, 190, 150),
          200,
          150,
        ),
        isFalse,
      );

      // Extreme narrow paper (40x400) with 16:9 aspect preserves exact ratio.
      final narrow = SketchGeometry.fitCropRectToAspect(
        const SketchRect(0, 0, 40, 400),
        targetAspect: 16 / 9,
        paperWidth: 40,
        paperHeight: 400,
        minSize: 16,
      );
      expect(narrow.width / narrow.height, closeTo(16 / 9, 1e-6));
      expect(narrow.left >= 0 && narrow.right <= 40, isTrue);
      expect(narrow.top >= 0 && narrow.bottom <= 400, isTrue);
    });
  });
}
