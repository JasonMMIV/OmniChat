import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/services/sketch/sketch_export_policy.dart';
import '../../../core/services/sketch/sketch_geometry.dart';
import '../controllers/sketch_editor_controller.dart';

enum _CropHandle { none, nw, ne, sw, se, n, s, w, e, move }

/// Interactive crop frame overlay drawn over the paper while cropping.
class SketchCropOverlay extends StatefulWidget {
  const SketchCropOverlay({
    super.key,
    required this.controller,
    required this.origin,
    required this.displayScale,
  });

  final SketchEditorController controller;
  final Offset origin;
  final double displayScale;

  @override
  State<SketchCropOverlay> createState() => _SketchCropOverlayState();
}

class _SketchCropOverlayState extends State<SketchCropOverlay> {
  static const double _cornerHitRadius = 24.0;
  static const double _edgeHitThickness = 20.0;

  int? _activePointer;
  _CropHandle _dragHandle = _CropHandle.none;
  Offset? _dragStartPaper;
  SketchRect? _dragStartRect;
  MouseCursor _cursor = SystemMouseCursors.basic;

  Rect _toScreenRect(SketchRect r) {
    final s = widget.displayScale;
    return Rect.fromLTWH(
      widget.origin.dx + r.left * s,
      widget.origin.dy + r.top * s,
      r.width * s,
      r.height * s,
    );
  }

  Offset _toPaper(Offset local) {
    final s = widget.displayScale <= 0 ? 1.0 : widget.displayScale;
    return Offset(
      (local.dx - widget.origin.dx) / s,
      (local.dy - widget.origin.dy) / s,
    );
  }

  _CropHandle _hitTestHandle(Offset local, SketchRect cropRect) {
    final r = _toScreenRect(cropRect);
    final corners = <(_CropHandle, Offset)>[
      (_CropHandle.nw, r.topLeft),
      (_CropHandle.ne, r.topRight),
      (_CropHandle.sw, r.bottomLeft),
      (_CropHandle.se, r.bottomRight),
    ];
    _CropHandle bestCorner = _CropHandle.none;
    var bestCornerDist = _cornerHitRadius;
    for (final (handle, pt) in corners) {
      final d = (local - pt).distance;
      if (d <= bestCornerDist) {
        bestCornerDist = d;
        bestCorner = handle;
      }
    }
    if (bestCorner != _CropHandle.none) return bestCorner;

    final inHorizSpan =
        local.dx >= r.left - _edgeHitThickness / 2 &&
        local.dx <= r.right + _edgeHitThickness / 2;
    final inVertSpan =
        local.dy >= r.top - _edgeHitThickness / 2 &&
        local.dy <= r.bottom + _edgeHitThickness / 2;

    if (inHorizSpan && (local.dy - r.top).abs() <= _edgeHitThickness / 2) {
      return _CropHandle.n;
    }
    if (inHorizSpan && (local.dy - r.bottom).abs() <= _edgeHitThickness / 2) {
      return _CropHandle.s;
    }
    if (inVertSpan && (local.dx - r.left).abs() <= _edgeHitThickness / 2) {
      return _CropHandle.w;
    }
    if (inVertSpan && (local.dx - r.right).abs() <= _edgeHitThickness / 2) {
      return _CropHandle.e;
    }
    if (r.contains(local)) return _CropHandle.move;
    return _CropHandle.none;
  }

  MouseCursor _cursorFor(_CropHandle handle) {
    switch (handle) {
      case _CropHandle.nw:
      case _CropHandle.se:
        return SystemMouseCursors.resizeUpLeftDownRight;
      case _CropHandle.ne:
      case _CropHandle.sw:
        return SystemMouseCursors.resizeUpRightDownLeft;
      case _CropHandle.n:
      case _CropHandle.s:
        return SystemMouseCursors.resizeUpDown;
      case _CropHandle.w:
      case _CropHandle.e:
        return SystemMouseCursors.resizeLeftRight;
      case _CropHandle.move:
        return SystemMouseCursors.move;
      case _CropHandle.none:
        return SystemMouseCursors.basic;
    }
  }

  void _onHover(PointerHoverEvent event) {
    if (_activePointer != null) return;
    final crop = widget.controller.cropRect;
    if (crop == null) return;
    final next = _cursorFor(_hitTestHandle(event.localPosition, crop));
    if (next != _cursor) setState(() => _cursor = next);
  }

  void _onPointerDown(PointerDownEvent event) {
    if (_activePointer != null) return;
    if (event.kind == PointerDeviceKind.mouse &&
        (event.buttons & kPrimaryButton) == 0) {
      return;
    }
    final crop = widget.controller.cropRect;
    if (crop == null) return;
    final handle = _hitTestHandle(event.localPosition, crop);
    if (handle == _CropHandle.none) return;
    _activePointer = event.pointer;
    _dragHandle = handle;
    _dragStartPaper = _toPaper(event.localPosition);
    _dragStartRect = crop;
    final nextCursor = _cursorFor(handle);
    if (nextCursor != _cursor) setState(() => _cursor = nextCursor);
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    final startPaper = _dragStartPaper;
    final startRect = _dragStartRect;
    if (startPaper == null || startRect == null) return;

    final controller = widget.controller;
    final paper = controller.paper;
    final minSize = controller.minCropSize;
    final curPaper = _toPaper(event.localPosition);
    final dx = curPaper.dx - startPaper.dx;
    final dy = curPaper.dy - startPaper.dy;

    if (_dragHandle == _CropHandle.move) {
      final left = (startRect.left + dx)
          .clamp(0.0, math.max(0.0, paper.width - startRect.width))
          .toDouble();
      final top = (startRect.top + dy)
          .clamp(0.0, math.max(0.0, paper.height - startRect.height))
          .toDouble();
      controller.updateCropRect(
        SketchRect(left, top, startRect.width, startRect.height),
      );
      return;
    }

    final aspect = SketchExportPolicy.cropAspectRatio(
      controller.cropRatio,
      originalAspectRatio: paper.aspectRatio,
    );
    if (aspect == null) {
      controller.updateCropRect(
        _freeResize(startRect, dx, dy, paper.width, paper.height, minSize),
      );
    } else {
      controller.updateCropRect(
        _aspectResize(
          startRect,
          dx,
          dy,
          aspect,
          paper.width,
          paper.height,
          minSize,
        ),
      );
    }
  }

  SketchRect _freeResize(
    SketchRect o,
    double dx,
    double dy,
    double paperW,
    double paperH,
    double minSize,
  ) {
    final minW = math.min(paperW, minSize);
    final minH = math.min(paperH, minSize);
    var left = o.left;
    var top = o.top;
    var right = o.right;
    var bottom = o.bottom;

    if (_dragHandle == _CropHandle.nw ||
        _dragHandle == _CropHandle.w ||
        _dragHandle == _CropHandle.sw) {
      left = (o.left + dx).clamp(0.0, right - minW).toDouble();
    }
    if (_dragHandle == _CropHandle.ne ||
        _dragHandle == _CropHandle.e ||
        _dragHandle == _CropHandle.se) {
      right = (o.right + dx).clamp(left + minW, paperW).toDouble();
    }
    if (_dragHandle == _CropHandle.nw ||
        _dragHandle == _CropHandle.n ||
        _dragHandle == _CropHandle.ne) {
      top = (o.top + dy).clamp(0.0, bottom - minH).toDouble();
    }
    if (_dragHandle == _CropHandle.sw ||
        _dragHandle == _CropHandle.s ||
        _dragHandle == _CropHandle.se) {
      bottom = (o.bottom + dy).clamp(top + minH, paperH).toDouble();
    }
    return SketchRect(left, top, right - left, bottom - top);
  }

  SketchRect _aspectResize(
    SketchRect o,
    double dx,
    double dy,
    double aspect,
    double paperW,
    double paperH,
    double minSize,
  ) {
    final maxBoxW = math.min(paperW, paperH * aspect);
    final minW = math.min(maxBoxW, math.max(minSize, minSize * aspect));
    final minH = minW / aspect;

    final hasW =
        _dragHandle == _CropHandle.nw ||
        _dragHandle == _CropHandle.w ||
        _dragHandle == _CropHandle.sw;
    final hasE =
        _dragHandle == _CropHandle.ne ||
        _dragHandle == _CropHandle.e ||
        _dragHandle == _CropHandle.se;
    final hasN =
        _dragHandle == _CropHandle.nw ||
        _dragHandle == _CropHandle.n ||
        _dragHandle == _CropHandle.ne;
    final hasS =
        _dragHandle == _CropHandle.sw ||
        _dragHandle == _CropHandle.s ||
        _dragHandle == _CropHandle.se;

    if ((hasW || hasE) && (hasN || hasS)) {
      final anchorX = hasW ? o.right : o.left;
      final anchorY = hasN ? o.bottom : o.top;
      final maxW = math.max(
        1.0,
        math.min(
          hasW ? anchorX : paperW - anchorX,
          (hasN ? anchorY : paperH - anchorY) * aspect,
        ),
      );
      final rawW = hasW ? (o.width - dx) : (o.width + dx);
      final rawH = hasN ? (o.height - dy) : (o.height + dy);
      // Orthogonal projection onto (aspect, 1) keeps shrinking/growing smooth
      // along single-axis drags without dead zones.
      final chosenW =
          ((rawW * aspect + rawH) / (aspect * aspect + 1.0)) * aspect;
      final w = chosenW.clamp(math.min(minW, maxW), maxW).toDouble();
      final h = w / aspect;
      final left = hasW ? anchorX - w : anchorX;
      final top = hasN ? anchorY - h : anchorY;
      return SketchRect(left, top, w, h);
    }

    if (hasN || hasS) {
      final anchorY = hasN ? o.bottom : o.top;
      final maxHByY = hasN ? anchorY : paperH - anchorY;
      final maxH = math.max(1.0, math.min(maxHByY, paperW / aspect));
      final rawH = hasN ? (o.height - dy) : (o.height + dy);
      final h = rawH.clamp(math.min(minH, maxH), maxH).toDouble();
      final w = h * aspect;
      final left = (o.centerX - w / 2)
          .clamp(0.0, math.max(0.0, paperW - w))
          .toDouble();
      final top = hasN ? anchorY - h : anchorY;
      return SketchRect(left, top, w, h);
    }

    // West or East edge drag
    final anchorX = hasW ? o.right : o.left;
    final maxWByX = hasW ? anchorX : paperW - anchorX;
    final maxW = math.max(1.0, math.min(maxWByX, paperH * aspect));
    final rawW = hasW ? (o.width - dx) : (o.width + dx);
    final w = rawW.clamp(math.min(minW, maxW), maxW).toDouble();
    final h = w / aspect;
    final left = hasW ? anchorX - w : anchorX;
    final top = (o.centerY - h / 2)
        .clamp(0.0, math.max(0.0, paperH - h))
        .toDouble();
    return SketchRect(left, top, w, h);
  }

  void _endPointer(int pointer, {Offset? localPosition}) {
    if (pointer != _activePointer) return;
    _activePointer = null;
    _dragHandle = _CropHandle.none;
    _dragStartPaper = null;
    _dragStartRect = null;
    final crop = widget.controller.cropRect;
    final nextCursor = (localPosition != null && crop != null)
        ? _cursorFor(_hitTestHandle(localPosition, crop))
        : SystemMouseCursors.basic;
    if (nextCursor != _cursor && mounted) {
      setState(() => _cursor = nextCursor);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final crop = controller.cropRect;
    if (!controller.isCropping || crop == null) {
      return const SizedBox.shrink();
    }
    final paper = controller.paper;
    final paperRect = Rect.fromLTWH(
      widget.origin.dx,
      widget.origin.dy,
      paper.width * widget.displayScale,
      paper.height * widget.displayScale,
    );
    final cropScreenRect = _toScreenRect(crop);

    return MouseRegion(
      cursor: _cursor,
      onHover: _onHover,
      onExit: (_) {
        if (_activePointer == null && _cursor != SystemMouseCursors.basic) {
          setState(() => _cursor = SystemMouseCursors.basic);
        }
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: (e) =>
            _endPointer(e.pointer, localPosition: e.localPosition),
        onPointerCancel: (e) => _endPointer(e.pointer),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _SketchCropPainter(
              paperRect: paperRect,
              cropRect: cropScreenRect,
            ),
          ),
        ),
      ),
    );
  }
}

class _SketchCropPainter extends CustomPainter {
  const _SketchCropPainter({required this.paperRect, required this.cropRect});

  final Rect paperRect;
  final Rect cropRect;

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Dark scrim outside the crop box, restricted to the paper bounds.
    final outer = Path()..addRect(paperRect);
    final inner = Path()..addRect(cropRect);
    final scrim = Path.combine(PathOperation.difference, outer, inner);
    canvas.drawPath(
      scrim,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );

    // 2. Subtle outer shadow border + crisp white frame.
    canvas.drawRect(
      cropRect,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0,
    );
    canvas.drawRect(
      cropRect,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // 3. Rule-of-thirds grid lines.
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.4)
      ..strokeWidth = 1.0;
    final thirdW = cropRect.width / 3;
    final thirdH = cropRect.height / 3;
    for (var i = 1; i <= 2; i++) {
      final x = cropRect.left + thirdW * i;
      final y = cropRect.top + thirdH * i;
      canvas.drawLine(
        Offset(x, cropRect.top),
        Offset(x, cropRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(cropRect.left, y),
        Offset(cropRect.right, y),
        gridPaint,
      );
    }

    // 4. Corner L-handles & edge midpoint bars (dark backing for bright scenes).
    final arm = math.min(
      18.0,
      math.min(cropRect.width / 3, cropRect.height / 3),
    );
    final edgeBar = math.min(20.0, arm);
    final cx = cropRect.center.dx;
    final cy = cropRect.center.dy;
    final handlePath = Path()
      // Top-left
      ..moveTo(cropRect.left, cropRect.top + arm)
      ..lineTo(cropRect.left, cropRect.top)
      ..lineTo(cropRect.left + arm, cropRect.top)
      // Top-right
      ..moveTo(cropRect.right - arm, cropRect.top)
      ..lineTo(cropRect.right, cropRect.top)
      ..lineTo(cropRect.right, cropRect.top + arm)
      // Bottom-left
      ..moveTo(cropRect.left, cropRect.bottom - arm)
      ..lineTo(cropRect.left, cropRect.bottom)
      ..lineTo(cropRect.left + arm, cropRect.bottom)
      // Bottom-right
      ..moveTo(cropRect.right - arm, cropRect.bottom)
      ..lineTo(cropRect.right, cropRect.bottom)
      ..lineTo(cropRect.right, cropRect.bottom - arm)
      // Edge midpoint bars
      ..moveTo(cx - edgeBar / 2, cropRect.top)
      ..lineTo(cx + edgeBar / 2, cropRect.top)
      ..moveTo(cx - edgeBar / 2, cropRect.bottom)
      ..lineTo(cx + edgeBar / 2, cropRect.bottom)
      ..moveTo(cropRect.left, cy - edgeBar / 2)
      ..lineTo(cropRect.left, cy + edgeBar / 2)
      ..moveTo(cropRect.right, cy - edgeBar / 2)
      ..lineTo(cropRect.right, cy + edgeBar / 2);

    canvas.drawPath(
      handlePath,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.5
        ..strokeCap = StrokeCap.square,
    );
    canvas.drawPath(
      handlePath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.square,
    );
  }

  @override
  bool shouldRepaint(covariant _SketchCropPainter oldDelegate) {
    return oldDelegate.paperRect != paperRect ||
        oldDelegate.cropRect != cropRect;
  }
}
