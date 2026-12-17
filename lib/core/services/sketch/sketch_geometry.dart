import 'dart:math' as math;

/// A point in paper logical coordinates.
class SketchPoint {
  const SketchPoint(this.x, this.y, [this.pressure = 1.0]);

  final double x;
  final double y;

  /// 0..1 pressure used by variable-width brushes.
  final double pressure;

  SketchPoint copyWith({double? x, double? y, double? pressure}) =>
      SketchPoint(x ?? this.x, y ?? this.y, pressure ?? this.pressure);

  @override
  String toString() => 'SketchPoint($x, $y, p=$pressure)';
}

/// Axis aligned rectangle in paper logical coordinates.
class SketchRect {
  const SketchRect(this.left, this.top, this.width, this.height);

  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;
  double get centerX => left + width / 2;
  double get centerY => top + height / 2;

  bool get isEmpty => width <= 0 || height <= 0;

  bool contains(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;

  SketchRect expand(double amount) => SketchRect(
    left - amount,
    top - amount,
    width + amount * 2,
    height + amount * 2,
  );

  bool intersects(SketchRect other) =>
      !(right < other.left ||
          other.right < left ||
          bottom < other.top ||
          other.bottom < top);

  SketchRect union(SketchRect other) {
    if (isEmpty) return other;
    if (other.isEmpty) return this;
    final l = math.min(left, other.left);
    final t = math.min(top, other.top);
    final r = math.max(right, other.right);
    final b = math.max(bottom, other.bottom);
    return SketchRect(l, t, r - l, b - t);
  }

  static SketchRect fromPoints(
    Iterable<SketchPoint> points, {
    double padding = 0,
  }) {
    double? minX, minY, maxX, maxY;
    for (final p in points) {
      minX = minX == null ? p.x : math.min(minX, p.x);
      minY = minY == null ? p.y : math.min(minY, p.y);
      maxX = maxX == null ? p.x : math.max(maxX, p.x);
      maxY = maxY == null ? p.y : math.max(maxY, p.y);
    }
    if (minX == null || minY == null || maxX == null || maxY == null) {
      return const SketchRect(0, 0, 0, 0);
    }
    return SketchRect(
      minX - padding,
      minY - padding,
      math.max(0, maxX - minX) + padding * 2,
      math.max(0, maxY - minY) + padding * 2,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SketchRect &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() => 'SketchRect($left, $top, $width, $height)';
}

/// Pure geometry helpers for the sketch editor (no Flutter imports).
class SketchGeometry {
  SketchGeometry._();

  static const double minPointDistanceFloor = 1.2;
  static const double speedPressureMaxSpeed = 1200.0;
  static const double minPressure = 0.25;
  static const double minPenWidthFactor = 0.35;

  /// Minimum logical distance between captured points:
  /// `max(1.2, 1.5 / displayScale)`.
  static double minPointDistance(double displayScale) {
    if (!displayScale.isFinite || displayScale <= 0) {
      return minPointDistanceFloor;
    }
    return math.max(minPointDistanceFloor, 1.5 / displayScale);
  }

  /// Drops points closer than [minDistance] to the last kept point.
  static List<SketchPoint> decimate(
    List<SketchPoint> points,
    double minDistance,
  ) {
    if (points.isEmpty) return const <SketchPoint>[];
    final out = <SketchPoint>[points.first];
    final minDistSq = minDistance * minDistance;
    for (var i = 1; i < points.length; i++) {
      final p = points[i];
      final last = out.last;
      final dx = p.x - last.x;
      final dy = p.y - last.y;
      if (dx * dx + dy * dy >= minDistSq) {
        out.add(p);
      }
    }
    return out;
  }

  /// Chaikin corner cutting. Endpoints are preserved; pressure is interpolated
  /// linearly. The result is capped at [maxPoints] (the final endpoint stays at
  /// the end of the truncated list).
  static List<SketchPoint> chaikin(
    List<SketchPoint> points, {
    int iterations = 2,
    int maxPoints = 32000,
  }) {
    if (points.length < 2 || iterations <= 0) {
      return List<SketchPoint>.of(points);
    }
    var current = List<SketchPoint>.of(points);
    for (var iter = 0; iter < iterations; iter++) {
      if (current.length < 2) break;
      final next = <SketchPoint>[current.first];
      for (var i = 0; i < current.length - 1; i++) {
        final a = current[i];
        final b = current[i + 1];
        next.add(
          SketchPoint(
            a.x * 0.75 + b.x * 0.25,
            a.y * 0.75 + b.y * 0.25,
            a.pressure * 0.75 + b.pressure * 0.25,
          ),
        );
        next.add(
          SketchPoint(
            a.x * 0.25 + b.x * 0.75,
            a.y * 0.25 + b.y * 0.75,
            a.pressure * 0.25 + b.pressure * 0.75,
          ),
        );
      }
      next.add(current.last);
      if (next.length > maxPoints) {
        final truncated = next.sublist(0, maxPoints);
        truncated[maxPoints - 1] = current.last;
        current = truncated;
      } else {
        current = next;
      }
    }
    return current;
  }

  static SketchRect boundsOfPoints(
    Iterable<SketchPoint> points, {
    double padding = 0,
  }) => SketchRect.fromPoints(points, padding: padding);

  /// Builds a closed ribbon polygon around [points].
  ///
  /// [halfWidthAt] returns the half width at point [index] given the unit
  /// travel direction (dirX, dirY). Left side (positive normal) is emitted
  /// first, then the right side reversed.
  static List<SketchPoint> ribbonPolygon(
    List<SketchPoint> points,
    double Function(int index, double dirX, double dirY) halfWidthAt,
  ) {
    if (points.isEmpty) return const <SketchPoint>[];
    if (points.length == 1) {
      final p = points.first;
      final hw = math.max(0.75, halfWidthAt(0, 1, 0));
      return <SketchPoint>[
        SketchPoint(p.x + hw, p.y),
        SketchPoint(p.x, p.y + hw),
        SketchPoint(p.x - hw, p.y),
        SketchPoint(p.x, p.y - hw),
      ];
    }
    final left = <SketchPoint>[];
    final right = <SketchPoint>[];
    for (var i = 0; i < points.length; i++) {
      final prev = i > 0 ? points[i - 1] : points[i];
      final next = i < points.length - 1 ? points[i + 1] : points[i];
      var dx = next.x - prev.x;
      var dy = next.y - prev.y;
      final len = math.sqrt(dx * dx + dy * dy);
      if (len <= 1e-6) {
        dx = 1;
        dy = 0;
      } else {
        dx /= len;
        dy /= len;
      }
      final nx = -dy;
      final ny = dx;
      final hw = math.max(0.75, halfWidthAt(i, dx, dy));
      left.add(SketchPoint(points[i].x + nx * hw, points[i].y + ny * hw));
      right.add(SketchPoint(points[i].x - nx * hw, points[i].y - ny * hw));
    }
    return <SketchPoint>[...left, ...right.reversed];
  }

  /// Maps pressure 0.25..1.0 to 35%..100% pen width.
  static double penWidthFactor(double pressure) {
    final t =
        (pressure.clamp(minPressure, 1.0) - minPressure) / (1.0 - minPressure);
    return minPenWidthFactor + (1.0 - minPenWidthFactor) * t;
  }

  static const double flatNibAngle = math.pi / 4;
  static const double flatNibAspect = 0.2;

  /// Half width of a flat nib (ellipse with aspect [flatNibAspect] rotated
  /// [flatNibAngle]) for a stroke travelling along (dirX, dirY).
  static double flatNibHalfWidth(double size, double dirX, double dirY) {
    final travel = math.atan2(dirY, dirX);
    final diff = flatNibAngle - travel;
    final s = math.sin(diff);
    final c = math.cos(diff);
    return size / 2 * math.sqrt(s * s + flatNibAspect * flatNibAspect * c * c);
  }

  static double _easeOut(double t) {
    final clamped = t.clamp(0.0, 1.0).toDouble();
    final inv = 1.0 - clamped;
    return 1.0 - inv * inv;
  }

  /// Pen ends taper slightly (rikkahub pressurePen): start 65%->100% over
  /// 0.6x size, end 30%->100% over 2x size.
  static double penEdgeFactor({
    required double distanceTraveled,
    required double distanceRemaining,
    required double size,
  }) {
    if (size <= 0) return 1.0;
    final startT = (distanceTraveled / (size * 0.6)).clamp(0.0, 1.0);
    final endT = (distanceRemaining / (size * 2.0)).clamp(0.0, 1.0);
    final start = 0.65 + 0.35 * _easeOut(startT);
    final end = 0.3 + 0.7 * _easeOut(endT);
    return start * end;
  }

  /// Calligraphy start taper: 0.6->1.0 over the first brush size.
  static double calligraphyStartFactor(double distanceTraveled, double size) {
    if (size <= 0) return 1.0;
    final t = (distanceTraveled / size).clamp(0.0, 1.0);
    return 0.6 + 0.4 * _easeOut(t);
  }

  /// Calligraphy end taper: 0.12->1.0 over the last 2.5 brush sizes.
  static double calligraphyEndFactor(double distanceRemaining, double size) {
    if (size <= 0) return 1.0;
    final t = (distanceRemaining / (size * 2.5)).clamp(0.0, 1.0);
    return 0.12 + 0.88 * _easeOut(t);
  }

  /// Pressure multiplies calligraphy width from 0.25x to 1.3x.
  static double calligraphyPressureFactor(double pressure) {
    return 0.25 + 1.05 * pressure.clamp(0.0, 1.0).toDouble();
  }

  /// Speed-synthesized pressure: `clamp(1 - speed / 1200, 0.25, 1.0)`.
  static double pressureFromSpeed(
    double speed, {
    double maxSpeed = speedPressureMaxSpeed,
  }) {
    if (!speed.isFinite || maxSpeed <= 0) return 1.0;
    return (1.0 - speed / maxSpeed).clamp(minPressure, 1.0);
  }

  static SketchPoint lerpPoint(SketchPoint a, SketchPoint b, double t) =>
      SketchPoint(
        a.x + (b.x - a.x) * t,
        a.y + (b.y - a.y) * t,
        a.pressure + (b.pressure - a.pressure) * t,
      );

  /// Splits a polyline into dash segments.
  static List<List<SketchPoint>> dashedSegments(
    List<SketchPoint> points, {
    required double dashLength,
    required double gapLength,
  }) {
    final segments = <List<SketchPoint>>[];
    if (points.length < 2 || dashLength <= 0 || gapLength < 0) {
      return segments;
    }
    var phase = 0.0;
    var drawing = true;
    var current = <SketchPoint>[];

    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i];
      final b = points[i + 1];
      final dx = b.x - a.x;
      final dy = b.y - a.y;
      final segLen = math.sqrt(dx * dx + dy * dy);
      if (segLen <= 1e-9) continue;
      var t = 0.0;
      while (t < segLen - 1e-9) {
        final boundary = drawing ? dashLength : gapLength;
        if (boundary <= 1e-9) {
          if (drawing) {
            if (current.length >= 2) segments.add(current);
            current = <SketchPoint>[];
          }
          drawing = !drawing;
          phase = 0;
          continue;
        }
        final remainingInPhase = boundary - phase;
        final step = math.min(remainingInPhase, segLen - t);
        if (step <= 1e-9) {
          phase += step;
          if (phase >= boundary - 1e-9) {
            if (drawing && current.length >= 2) segments.add(current);
            current = <SketchPoint>[];
            phase = 0;
            drawing = !drawing;
          }
          continue;
        }
        final startT = t / segLen;
        final endT = (t + step) / segLen;
        final pStart = lerpPoint(a, b, startT);
        final pEnd = lerpPoint(a, b, endT);
        if (drawing) {
          if (current.isEmpty) {
            current.add(pStart);
          } else {
            final last = current.last;
            final ddx = pStart.x - last.x;
            final ddy = pStart.y - last.y;
            if (ddx * ddx + ddy * ddy > 1e-12) current.add(pStart);
          }
          current.add(pEnd);
        }
        t += step;
        phase += step;
        if (phase >= boundary - 1e-9) {
          if (drawing) {
            if (current.length >= 2) segments.add(current);
            current = <SketchPoint>[];
          }
          phase = 0;
          drawing = !drawing;
        }
      }
    }
    if (current.length >= 2) segments.add(current);
    return segments;
  }

  /// Clamps [rect] inside `[0, paperWidth] x [0, paperHeight]` while keeping
  /// at least [minSize] (or explicit [minWidth] / [minHeight]) on each axis.
  static SketchRect clampCropRect(
    SketchRect rect, {
    required double paperWidth,
    required double paperHeight,
    required double minSize,
    double? minWidth,
    double? minHeight,
  }) {
    if (paperWidth <= 0 || paperHeight <= 0) {
      return const SketchRect(0, 0, 0, 0);
    }
    final minW = math.min(paperWidth, math.max(1.0, minWidth ?? minSize));
    final minH = math.min(paperHeight, math.max(1.0, minHeight ?? minSize));
    final width = rect.width.clamp(minW, paperWidth).toDouble();
    final height = rect.height.clamp(minH, paperHeight).toDouble();
    final left = rect.left.clamp(0.0, paperWidth - width).toDouble();
    final top = rect.top.clamp(0.0, paperHeight - height).toDouble();
    return SketchRect(left, top, width, height);
  }

  /// Fits a crop rectangle around [current]'s center to [targetAspect] inside
  /// `[0, paperWidth] x [0, paperHeight]`, preserving [targetAspect] even on
  /// small or extreme-aspect papers.
  static SketchRect fitCropRectToAspect(
    SketchRect current, {
    required double targetAspect,
    required double paperWidth,
    required double paperHeight,
    required double minSize,
  }) {
    if (paperWidth <= 0 || paperHeight <= 0) {
      return const SketchRect(0, 0, 0, 0);
    }
    final aspect = targetAspect.isFinite && targetAspect > 0
        ? targetAspect
        : 1.0;
    final clampedCur = clampCropRect(
      current,
      paperWidth: paperWidth,
      paperHeight: paperHeight,
      minSize: minSize,
    );
    final maxBoxW = math.min(paperWidth, paperHeight * aspect);
    final minBoxW = math.min(maxBoxW, math.max(minSize, minSize * aspect));
    var w = clampedCur.width;
    var h = w / aspect;
    if (h > clampedCur.height) {
      h = clampedCur.height;
      w = h * aspect;
    }
    w = w.clamp(math.min(minBoxW, maxBoxW), maxBoxW).toDouble();
    h = w / aspect;
    final left = (clampedCur.centerX - w / 2)
        .clamp(0.0, math.max(0.0, paperWidth - w))
        .toDouble();
    final top = (clampedCur.centerY - h / 2)
        .clamp(0.0, math.max(0.0, paperHeight - h))
        .toDouble();
    return SketchRect(left, top, w, h);
  }

  /// True when [rect] covers the full paper within [epsilon] on every edge.
  static bool isFullPaperRect(
    SketchRect rect,
    double paperWidth,
    double paperHeight, {
    double epsilon = 0.5,
  }) {
    return rect.left.abs() <= epsilon &&
        rect.top.abs() <= epsilon &&
        (rect.width - paperWidth).abs() <= epsilon &&
        (rect.height - paperHeight).abs() <= epsilon;
  }
}
