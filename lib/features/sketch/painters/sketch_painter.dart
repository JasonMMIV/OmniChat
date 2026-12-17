import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/services/sketch/sketch_document.dart';
import 'sketch_scene_renderer.dart';

/// Base layer painter: paper, background, ink and selection box.
///
/// The widget is positioned exactly on the paper rectangle, so the canvas only
/// scales by [displayScale].
class SketchDocumentPainter extends CustomPainter {
  SketchDocumentPainter({
    required this.document,
    required this.backgroundImage,
    required this.selectionBounds,
    required this.transformPreview,
    required this.displayScale,
    required this.selectionColor,
    this.activeEraser,
  });

  final SketchDocument document;
  final ui.Image? backgroundImage;
  final SketchRect? selectionBounds;
  final SketchTransformPreview? transformPreview;
  final double displayScale;
  final Color selectionColor;

  /// In-progress eraser stroke painted inside the ink layer with
  /// [BlendMode.clear], so erased ink disappears live while dragging.
  final SketchStroke? activeEraser;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(displayScale);
    paintSketchScene(
      canvas,
      document,
      backgroundImage,
      showSelection: selectionBounds != null,
      selectionBounds: selectionBounds,
      selectionScale: displayScale,
      selectionColor: selectionColor,
      transformPreview: transformPreview,
      activeEraser: activeEraser,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SketchDocumentPainter oldDelegate) {
    return !identical(oldDelegate.document, document) ||
        oldDelegate.document.revision != document.revision ||
        !identical(oldDelegate.document.elements, document.elements) ||
        !identical(oldDelegate.document.paper, document.paper) ||
        !identical(oldDelegate.backgroundImage, backgroundImage) ||
        oldDelegate.selectionBounds != selectionBounds ||
        oldDelegate.transformPreview != transformPreview ||
        oldDelegate.displayScale != displayScale ||
        oldDelegate.selectionColor != selectionColor ||
        !identical(oldDelegate.activeEraser, activeEraser);
  }
}

/// Top layer painter: in-progress brush stroke preview and box-select rectangle.
class SketchOverlayPainter extends CustomPainter {
  const SketchOverlayPainter({
    required this.activeStroke,
    required this.boxSelectRect,
    required this.origin,
    required this.displayScale,
    required this.paperSize,
    required this.selectionColor,
  });

  final SketchStroke? activeStroke;
  final SketchRect? boxSelectRect;
  final Offset origin;
  final double displayScale;
  final Size paperSize;
  final Color selectionColor;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(displayScale);
    final stroke = activeStroke;
    if (stroke != null && stroke.points.isNotEmpty) {
      // Committed strokes are clipped to the paper; clip the live preview too
      // so drawing past the edge looks identical before and after pointer up.
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, paperSize.width, paperSize.height));
      paintSketchStroke(canvas, stroke);
      canvas.restore();
    }
    final box = boxSelectRect;
    if (box != null) {
      final rect = Rect.fromLTWH(box.left, box.top, box.width, box.height);
      canvas.drawRect(
        rect,
        Paint()..color = selectionColor.withValues(alpha: 0.12),
      );
      canvas.drawRect(
        rect,
        Paint()
          ..color = selectionColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 / displayScale,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant SketchOverlayPainter oldDelegate) {
    return !identical(oldDelegate.activeStroke, activeStroke) ||
        oldDelegate.boxSelectRect != boxSelectRect ||
        oldDelegate.origin != origin ||
        oldDelegate.displayScale != displayScale ||
        oldDelegate.paperSize != paperSize ||
        oldDelegate.selectionColor != selectionColor;
  }
}
