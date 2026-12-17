import 'dart:math' as math;

import 'sketch_document.dart';

/// Point / box hit testing for sketch elements (no Flutter imports).
class SketchHitTesting {
  SketchHitTesting._();

  static const double defaultTolerance = 6.0;
  static const double textTolerance = 6.0;

  /// Topmost selectable element under (x, y). Eraser elements are skipped.
  static SketchElement? hitTest(
    SketchDocument doc,
    double x,
    double y, {
    double tolerance = defaultTolerance,
  }) {
    for (var i = doc.elements.length - 1; i >= 0; i--) {
      final element = doc.elements[i];
      if (element is EraseElement) continue;
      if (element is StrokeElement) {
        final stroke = element.stroke;
        if (stroke.points.isEmpty) continue;
        final distance = distanceToPolyline(stroke.points, x, y);
        final slop = stroke.width * stroke.brush.widthScale / 2 + tolerance;
        if (distance <= slop) return element;
      } else if (element is TextElement) {
        if (element.text.bounds.expand(textTolerance).contains(x, y)) {
          return element;
        }
      }
    }
    return null;
  }

  /// Selectable elements whose bounds intersect [box]. Erasers are skipped.
  static List<SketchElement> boxSelect(SketchDocument doc, SketchRect box) {
    final result = <SketchElement>[];
    for (final element in doc.elements) {
      if (element is EraseElement) continue;
      if (elementBounds(element).intersects(box)) result.add(element);
    }
    return result;
  }

  static SketchRect elementBounds(SketchElement element) {
    switch (element) {
      case StrokeElement(:final stroke):
        return stroke.points.isEmpty
            ? const SketchRect(0, 0, 0, 0)
            : SketchRect.fromPoints(
                stroke.points,
                padding: stroke.width * stroke.brush.widthScale / 2,
              );
      case EraseElement(:final stroke):
        return stroke.points.isEmpty
            ? const SketchRect(0, 0, 0, 0)
            : SketchRect.fromPoints(stroke.points, padding: stroke.width * 2);
      case TextElement(:final text):
        return text.bounds;
    }
  }

  static double distanceToPolyline(
    List<SketchPoint> points,
    double x,
    double y,
  ) {
    if (points.isEmpty) return double.infinity;
    if (points.length == 1) {
      final dx = points.first.x - x;
      final dy = points.first.y - y;
      return math.sqrt(dx * dx + dy * dy);
    }
    var best = double.infinity;
    for (var i = 0; i < points.length - 1; i++) {
      final d = distanceToSegment(points[i], points[i + 1], x, y);
      if (d < best) best = d;
    }
    return best;
  }

  static double distanceToSegment(
    SketchPoint a,
    SketchPoint b,
    double x,
    double y,
  ) {
    final dx = b.x - a.x;
    final dy = b.y - a.y;
    final lenSq = dx * dx + dy * dy;
    if (lenSq <= 1e-12) {
      final px = a.x - x;
      final py = a.y - y;
      return math.sqrt(px * px + py * py);
    }
    var t = ((x - a.x) * dx + (y - a.y) * dy) / lenSq;
    t = t.clamp(0.0, 1.0);
    final projX = a.x + dx * t;
    final projY = a.y + dy * t;
    final ex = projX - x;
    final ey = projY - y;
    return math.sqrt(ex * ex + ey * ey);
  }
}
