import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../../../core/services/sketch/sketch_document.dart';
import '../../../core/services/sketch/sketch_geometry.dart';
import '../models/sketch_tool.dart';

const Color _kPaperColor = Color(0xFFFFFFFF);

TextStyle sketchTextStyle({required double fontSize, required int color}) {
  return TextStyle(fontSize: fontSize, color: Color(color), height: 1.2);
}

/// Measures text bounds with the same TextPainter settings used for painting
/// (fixed LTR, no text scaling) so screen, export and hit tests agree.
SketchRect measureSketchTextBounds({
  required String text,
  required double fontSize,
  required double maxWidth,
  required double x,
  required double y,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: sketchTextStyle(fontSize: fontSize, color: 0xFF000000),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
    maxLines: null,
  )..layout(maxWidth: math.max(1.0, maxWidth));
  return SketchRect(x, y, painter.width, painter.height);
}

/// Paints paper, underlay image, ink layer and (optionally) the selection box.
///
/// Shared between the on-screen painter and the exporter.
void paintSketchScene(
  Canvas canvas,
  SketchDocument doc,
  ui.Image? backgroundImage, {
  bool showSelection = false,
  SketchRect? selectionBounds,
  double selectionScale = 1.0,
  Color selectionColor = const Color(0xFF1E88E5),
  SketchTransformPreview? transformPreview,
  SketchStroke? activeEraser,
}) {
  final paperRect = Rect.fromLTWH(0, 0, doc.paper.width, doc.paper.height);
  canvas.save();
  canvas.clipRect(paperRect);

  // 1. White paper.
  canvas.drawRect(paperRect, Paint()..color = _kPaperColor);

  // 2. Background image (outside the ink layer, so the eraser cannot touch it).
  if (backgroundImage != null) {
    final bgSrc = doc.paper.backgroundSrcRect;
    final srcRect = bgSrc != null
        ? Rect.fromLTWH(bgSrc.left, bgSrc.top, bgSrc.width, bgSrc.height)
        : Rect.fromLTWH(
            0,
            0,
            backgroundImage.width.toDouble(),
            backgroundImage.height.toDouble(),
          );
    canvas.drawImageRect(
      backgroundImage,
      srcRect,
      paperRect,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  // 3. Ink layer: elements in time order, eraser uses BlendMode.clear.
  canvas.saveLayer(paperRect, Paint());
  for (final element in doc.elements) {
    final preview = transformPreview;
    if (preview != null && preview.ids.contains(element.id)) {
      canvas.save();
      canvas.translate(
        preview.pivotX + preview.dx,
        preview.pivotY + preview.dy,
      );
      canvas.scale(preview.scale);
      canvas.translate(-preview.pivotX, -preview.pivotY);
      _paintElement(canvas, element);
      canvas.restore();
    } else {
      _paintElement(canvas, element);
    }
  }
  if (activeEraser != null) {
    _paintEraser(canvas, activeEraser);
  }
  canvas.restore();

  // 4. Selection overlay (screen only; never part of exports).
  if (showSelection && selectionBounds != null) {
    paintSketchSelection(
      canvas,
      selectionBounds,
      selectionScale,
      selectionColor,
    );
  }
  canvas.restore();
}

void _paintElement(Canvas canvas, SketchElement element) {
  switch (element) {
    case StrokeElement(:final stroke):
      paintSketchStroke(canvas, stroke);
    case EraseElement(:final stroke):
      _paintEraser(canvas, stroke);
    case TextElement(:final text):
      _paintText(canvas, text);
  }
}

List<double> _cumulativeDistances(List<SketchPoint> points) {
  final out = List<double>.filled(points.length, 0.0);
  for (var i = 1; i < points.length; i++) {
    final dx = points[i].x - points[i - 1].x;
    final dy = points[i].y - points[i - 1].y;
    out[i] = out[i - 1] + math.sqrt(dx * dx + dy * dy);
  }
  return out;
}

/// Subdivides long segments so distance-based tapers stay local to the ends
/// even when a stroke has only a few sampled points.
List<SketchPoint> _densifyForTaper(List<SketchPoint> points, double maxStep) {
  if (points.length < 2) return points;
  final step = math.max(0.5, maxStep);
  final out = <SketchPoint>[points.first];
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1];
    final b = points[i];
    final dx = b.x - a.x;
    final dy = b.y - a.y;
    final len = math.sqrt(dx * dx + dy * dy);
    final steps = math.max(1, (len / step).ceil());
    for (var s = 1; s <= steps; s++) {
      if (s == steps) {
        out.add(b);
      } else {
        out.add(SketchGeometry.lerpPoint(a, b, s / steps));
      }
    }
  }
  return out;
}

/// Paints a stroke with the brush's rikkahub width scale and opacity.
/// Shared between the document layer and the active-stroke preview layer.
void paintSketchStroke(Canvas canvas, SketchStroke stroke) {
  if (stroke.points.isEmpty) return;
  final brush = stroke.brush;
  final size = stroke.width * brush.widthScale;
  final color = Color(stroke.color).withValues(alpha: brush.opacity);
  switch (brush) {
    case SketchBrushKind.pen:
      _paintPenRibbon(canvas, stroke, color);
    case SketchBrushKind.calligraphy:
      _paintCalligraphyRibbon(canvas, stroke, color, size);
    case SketchBrushKind.marker:
      _paintFixedStroke(
        canvas,
        stroke,
        color,
        stroke.width,
        cap: StrokeCap.round,
        join: StrokeJoin.round,
      );
    case SketchBrushKind.flat:
      _paintFlatRibbon(canvas, stroke, color, size);
    case SketchBrushKind.highlighter:
      _paintFixedStroke(
        canvas,
        stroke,
        color,
        size,
        cap: StrokeCap.round,
        join: StrokeJoin.round,
      );
    case SketchBrushKind.dashed:
      _paintDashed(canvas, stroke, color, stroke.width);
  }
}

void _paintPenRibbon(Canvas canvas, SketchStroke stroke, Color color) {
  final points = stroke.points;
  if (points.length == 1) {
    final p = points.first;
    final radius = math.max(
      0.75,
      stroke.width * SketchGeometry.penWidthFactor(p.pressure) / 2,
    );
    canvas.drawCircle(Offset(p.x, p.y), radius, Paint()..color = color);
    return;
  }
  final dense = _densifyForTaper(points, stroke.width * 0.5);
  final distances = _cumulativeDistances(dense);
  final total = distances.last;
  final size = stroke.width;
  final polygon = SketchGeometry.ribbonPolygon(dense, (i, dx, dy) {
    final edge = SketchGeometry.penEdgeFactor(
      distanceTraveled: distances[i],
      distanceRemaining: total - distances[i],
      size: size,
    );
    return size * SketchGeometry.penWidthFactor(dense[i].pressure) * edge / 2;
  });
  _paintPolygon(canvas, polygon, color);
}

void _paintFlatRibbon(
  Canvas canvas,
  SketchStroke stroke,
  Color color,
  double size,
) {
  final points = stroke.points;
  if (points.length == 1) {
    final p = points.first;
    canvas.save();
    canvas.translate(p.x, p.y);
    canvas.rotate(SketchGeometry.flatNibAngle);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: size,
        height: size * SketchGeometry.flatNibAspect,
      ),
      Paint()..color = color,
    );
    canvas.restore();
    return;
  }
  final polygon = SketchGeometry.ribbonPolygon(points, (i, dx, dy) {
    return SketchGeometry.flatNibHalfWidth(size, dx, dy);
  });
  _paintPolygon(canvas, polygon, color);
}

void _paintCalligraphyRibbon(
  Canvas canvas,
  SketchStroke stroke,
  Color color,
  double size,
) {
  final points = stroke.points;
  if (points.length == 1) {
    final p = points.first;
    final factor = SketchGeometry.calligraphyPressureFactor(p.pressure) * 0.6;
    final radius = math.max(0.75, size * factor / 2);
    canvas.drawCircle(Offset(p.x, p.y), radius, Paint()..color = color);
    return;
  }
  final dense = _densifyForTaper(points, size * 0.4);
  final distances = _cumulativeDistances(dense);
  final total = distances.last;
  final polygon = SketchGeometry.ribbonPolygon(dense, (i, dx, dy) {
    final start = SketchGeometry.calligraphyStartFactor(distances[i], size);
    final end = SketchGeometry.calligraphyEndFactor(total - distances[i], size);
    final pressure = SketchGeometry.calligraphyPressureFactor(
      dense[i].pressure,
    );
    return size * start * end * pressure / 2;
  });
  _paintPolygon(canvas, polygon, color);
}

void _paintPolygon(Canvas canvas, List<SketchPoint> polygon, Color color) {
  if (polygon.length < 3) return;
  final path = Path()..moveTo(polygon.first.x, polygon.first.y);
  for (var i = 1; i < polygon.length; i++) {
    path.lineTo(polygon[i].x, polygon[i].y);
  }
  path.close();
  canvas.drawPath(path, Paint()..color = color);
}

Path _buildPolylinePath(List<SketchPoint> points) {
  final path = Path();
  if (points.isEmpty) return path;
  path.moveTo(points.first.x, points.first.y);
  for (var i = 1; i < points.length; i++) {
    path.lineTo(points[i].x, points[i].y);
  }
  return path;
}

void _paintFixedStroke(
  Canvas canvas,
  SketchStroke stroke,
  Color color,
  double width, {
  required StrokeCap cap,
  required StrokeJoin join,
}) {
  final points = stroke.points;
  if (points.isEmpty) return;
  if (points.length == 1) {
    final p = points.first;
    canvas.drawCircle(
      Offset(p.x, p.y),
      math.max(0.5, width / 2),
      Paint()..color = color,
    );
    return;
  }
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = cap
    ..strokeJoin = join;
  canvas.drawPath(_buildPolylinePath(points), paint);
}

void _paintDashed(
  Canvas canvas,
  SketchStroke stroke,
  Color color,
  double width,
) {
  final points = stroke.points;
  if (points.isEmpty) return;
  final segments = SketchGeometry.dashedSegments(
    points,
    dashLength: width * 2.2,
    gapLength: width * 1.4,
  );
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.butt
    ..strokeJoin = StrokeJoin.round;
  for (final segment in segments) {
    if (segment.length < 2) continue;
    canvas.drawPath(_buildPolylinePath(segment), paint);
  }
}

void _paintEraser(Canvas canvas, SketchStroke stroke) {
  final points = stroke.points;
  if (points.isEmpty) return;
  final width = stroke.width * SketchPalette.eraserWidthMultiplier;
  final paint = Paint()
    ..blendMode = BlendMode.clear
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF000000);
  if (points.length == 1) {
    final p = points.first;
    canvas.drawCircle(
      Offset(p.x, p.y),
      width / 2,
      Paint()
        ..blendMode = BlendMode.clear
        ..color = const Color(0xFF000000),
    );
    return;
  }
  canvas.drawPath(_buildPolylinePath(points), paint);
}

void _paintText(Canvas canvas, SketchText text) {
  final painter = TextPainter(
    text: TextSpan(
      text: text.text,
      style: sketchTextStyle(fontSize: text.fontSize, color: text.color),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.noScaling,
    maxLines: null,
  )..layout(maxWidth: math.max(1.0, text.maxWidth));
  painter.paint(canvas, Offset(text.x, text.y));
}

/// Dashed selection frame + four corner handles, sized in screen pixels.
void paintSketchSelection(
  Canvas canvas,
  SketchRect bounds,
  double scale,
  Color color,
) {
  final safeScale = scale.isFinite && scale > 0 ? scale : 1.0;
  final lineWidth = 1.5 / safeScale;
  final dashLength = 6.0 / safeScale;
  final gapLength = 4.0 / safeScale;
  final rect = Rect.fromLTWH(
    bounds.left,
    bounds.top,
    bounds.width,
    bounds.height,
  );
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = lineWidth;
  final path = Path()..addRect(rect);
  for (final metric in path.computeMetrics()) {
    var distance = 0.0;
    while (distance < metric.length) {
      final end = math.min(distance + dashLength, metric.length);
      canvas.drawPath(metric.extractPath(distance, end), paint);
      distance = end + gapLength;
    }
  }
  final handleSize = 10.0 / safeScale;
  final fillPaint = Paint()..color = _kPaperColor;
  final borderPaint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = lineWidth;
  final corners = <Offset>[
    Offset(bounds.left, bounds.top),
    Offset(bounds.right, bounds.top),
    Offset(bounds.left, bounds.bottom),
    Offset(bounds.right, bounds.bottom),
  ];
  for (final corner in corners) {
    final handleRect = Rect.fromCenter(
      center: corner,
      width: handleSize,
      height: handleSize,
    );
    canvas.drawRect(handleRect, fillPaint);
    canvas.drawRect(handleRect, borderPaint);
  }
}
