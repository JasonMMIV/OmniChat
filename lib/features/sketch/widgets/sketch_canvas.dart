import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/services/sketch/sketch_document.dart';
import '../../../core/services/sketch/sketch_geometry.dart';
import '../../../l10n/app_localizations.dart';
import '../controllers/sketch_editor_controller.dart';
import '../models/sketch_tool.dart';
import '../painters/sketch_painter.dart';
import 'sketch_crop_overlay.dart';

enum _DragMode { none, move, scale, boxSelect, textTap }

/// Maximum distance (logical px) between two taps on the same text element.
const double _textDoubleTapSlop = 24.0;

/// Interactive drawing surface: fits the paper inside the viewport, captures
/// pointers with Listener (pressure / palm rejection / multi-touch rules) and
/// renders the document plus an overlay layer for the in-progress stroke.
class SketchCanvas extends StatefulWidget {
  const SketchCanvas({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onTextTap,
    this.onTextEdit,
    this.onCanvasFull,
  });

  final SketchEditorController controller;
  final String hintText;
  final void Function(Offset paperPoint, double fontSize) onTextTap;
  final ValueChanged<TextElement>? onTextEdit;
  final VoidCallback? onCanvasFull;

  @override
  State<SketchCanvas> createState() => _SketchCanvasState();
}

class _SketchCanvasState extends State<SketchCanvas> {
  double _displayScale = 1.0;
  Offset _origin = Offset.zero;

  int? _activePointer;
  PointerDeviceKind? _activeKind;
  bool _stylusActive = false;

  SketchStroke? _activeStroke;
  bool _activeIsEraser = false;
  SketchBrushKind _activeBrush = SketchBrushKind.pen;
  int _activeColor = SketchPalette.defaultColor;
  double _activeWidth = SketchPalette.defaultWidth;
  Duration? _lastMoveTime;
  Offset? _lastPaperPoint;
  double _smoothedPressure = 1.0;

  _DragMode _dragMode = _DragMode.none;
  Offset? _dragStartPaper;
  Offset? _dragPivot;
  SketchRect? _boxSelectRect;
  bool _dragMoved = false;
  String? _lastTextTapId;
  Duration? _lastTextTapTime;
  Offset? _lastTextTapPaper;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant SketchCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (widget.controller.isCropping) {
      _abortActiveInteraction();
    }
  }

  void _abortActiveInteraction({bool notify = true}) {
    final hadTransform =
        _dragMode == _DragMode.move || _dragMode == _DragMode.scale;
    final hadState =
        _activePointer != null ||
        _activeStroke != null ||
        _dragMode != _DragMode.none ||
        _boxSelectRect != null;
    _discardActiveStroke();
    _releasePointer();
    _resetDrag(notify: false);
    if (hadTransform) widget.controller.cancelTransform();
    if (notify && hadState && mounted) setState(() {});
  }

  Offset _toPaper(Offset local) {
    final scale = _displayScale <= 0 ? 1.0 : _displayScale;
    return Offset(
      (local.dx - _origin.dx) / scale,
      (local.dy - _origin.dy) / scale,
    );
  }

  bool _isInsidePaper(Offset p) {
    final paper = widget.controller.paper;
    return p.dx >= 0 &&
        p.dy >= 0 &&
        p.dx <= paper.width &&
        p.dy <= paper.height;
  }

  bool _isPrimaryPressed(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return true;
    return (event.buttons & kPrimaryButton) != 0;
  }

  double _pressureFor(PointerMoveEvent event, Offset paperPoint) {
    if (event.kind == PointerDeviceKind.stylus && event.pressure > 0) {
      return event.pressure.clamp(0.0, 1.0).toDouble();
    }
    // Synthesize pressure from movement speed for variable-width brushes
    // (Pen and Calligraphy) when there is no stylus pressure signal.
    if (_activeBrush == SketchBrushKind.pen ||
        _activeBrush == SketchBrushKind.calligraphy) {
      final lastTime = _lastMoveTime;
      final lastPoint = _lastPaperPoint;
      if (lastTime != null && lastPoint != null) {
        final dtMicros = (event.timeStamp - lastTime).inMicroseconds;
        if (dtMicros > 1000) {
          final dtSeconds = dtMicros / 1000000.0;
          final scale = _displayScale <= 0 ? 1.0 : _displayScale;
          final distance = (paperPoint - lastPoint).distance * scale;
          final speed = distance / dtSeconds;
          final raw = SketchGeometry.pressureFromSpeed(speed);
          final alpha = 1.0 - math.exp(-dtSeconds / 0.038);
          _smoothedPressure += (raw - _smoothedPressure) * alpha;
          return _smoothedPressure;
        }
      }
      return _smoothedPressure;
    }
    return 1.0;
  }

  Offset? _oppositeCornerForHandle(Offset p, SketchRect bounds) {
    final scale = _displayScale <= 0 ? 1.0 : _displayScale;
    final tolerance = 14.0 / scale;
    final corners = <(Offset, Offset)>[
      (Offset(bounds.left, bounds.top), Offset(bounds.right, bounds.bottom)),
      (Offset(bounds.right, bounds.top), Offset(bounds.left, bounds.bottom)),
      (Offset(bounds.left, bounds.bottom), Offset(bounds.right, bounds.top)),
      (Offset(bounds.right, bounds.bottom), Offset(bounds.left, bounds.top)),
    ];
    for (final (handle, opposite) in corners) {
      if ((p - handle).distance <= tolerance) return opposite;
    }
    return null;
  }

  void _discardActiveStroke() {
    _activeStroke = null;
    _activeIsEraser = false;
    _lastMoveTime = null;
    _lastPaperPoint = null;
    _smoothedPressure = 1.0;
  }

  void _releasePointer({bool releaseStylus = true}) {
    if (releaseStylus &&
        _stylusActive &&
        _activeKind == PointerDeviceKind.stylus) {
      _stylusActive = false;
    }
    _activePointer = null;
    _activeKind = null;
  }

  void _onPointerDown(PointerDownEvent event) {
    if (!_isPrimaryPressed(event)) return;
    final controller = widget.controller;
    if (controller.isCropping) return;
    if (controller.pickingColor) controller.closeColorPicker();

    // Palm rejection: a stylus down cancels any active touch stroke and blocks
    // new touch pointers until the stylus lifts.
    if (event.kind == PointerDeviceKind.stylus) {
      if (_activePointer != null && _activeKind == PointerDeviceKind.touch) {
        final hadTransform =
            _dragMode == _DragMode.move || _dragMode == _DragMode.scale;
        _discardActiveStroke();
        _releasePointer(releaseStylus: false);
        _resetDrag(notify: true);
        if (hadTransform) widget.controller.cancelTransform();
      }
      _stylusActive = true;
    } else if (event.kind == PointerDeviceKind.touch && _stylusActive) {
      return;
    }

    // P0: only the first pointer draws; further pointers are ignored.
    if (_activePointer != null) return;

    final paperPoint = _toPaper(event.localPosition);
    final tool = controller.tool;
    if (tool != SketchTool.select) _clearLastTextTap();

    if (tool.isBrush || tool == SketchTool.eraser) {
      if (!_isInsidePaper(paperPoint)) return;
      if (!controller.canStartNewElement) {
        widget.onCanvasFull?.call();
        return;
      }
      _activePointer = event.pointer;
      _activeKind = event.kind;
      _activeIsEraser = tool == SketchTool.eraser;
      _activeBrush = tool.brushKind ?? SketchBrushKind.pen;
      _activeColor = controller.color;
      final scale = _displayScale <= 0 ? 1.0 : _displayScale;
      // Selected widths are logical dp; convert to paper units the same way
      // rikkahub does (`width.toPx() / scale`) so strokes look the same size.
      _activeWidth = controller.width / scale;
      _lastMoveTime = event.timeStamp;
      _lastPaperPoint = paperPoint;
      final initialPressure =
          event.kind == PointerDeviceKind.stylus && event.pressure > 0
          ? event.pressure.clamp(0.0, 1.0).toDouble()
          : 1.0;
      _smoothedPressure = initialPressure;
      setState(() {
        _activeStroke = SketchStroke(
          id: 'active',
          brush: _activeBrush,
          color: _activeColor,
          width: _activeWidth,
          points: <SketchPoint>[
            SketchPoint(paperPoint.dx, paperPoint.dy, initialPressure),
          ],
        );
      });
      return;
    }

    if (tool == SketchTool.text) {
      if (!_isInsidePaper(paperPoint)) return;
      _activePointer = event.pointer;
      _activeKind = event.kind;
      _dragMode = _DragMode.textTap;
      _dragStartPaper = paperPoint;
      return;
    }

    if (tool == SketchTool.select) {
      _activePointer = event.pointer;
      _activeKind = event.kind;
      _dragStartPaper = paperPoint;
      _dragMoved = false;
      final bounds = controller.selectionBounds;
      if (bounds != null) {
        final opposite = _oppositeCornerForHandle(paperPoint, bounds);
        if (opposite != null) {
          _dragMode = _DragMode.scale;
          _dragPivot = opposite;
          controller.beginTransform(pivotX: opposite.dx, pivotY: opposite.dy);
          return;
        }
        final scale = _displayScale <= 0 ? 1.0 : _displayScale;
        if (bounds.expand(2 / scale).contains(paperPoint.dx, paperPoint.dy)) {
          _dragMode = _DragMode.move;
          controller.beginTransform();
          return;
        }
      }
      final hit = controller.selectElementAt(paperPoint.dx, paperPoint.dy);
      if (hit) {
        _dragMode = _DragMode.move;
        controller.beginTransform();
      } else {
        _clearLastTextTap();
        _dragMode = _DragMode.boxSelect;
        setState(() {
          _boxSelectRect = SketchRect(paperPoint.dx, paperPoint.dy, 0, 0);
        });
      }
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (event.pointer != _activePointer) return;
    final controller = widget.controller;
    if (controller.isCropping) {
      _abortActiveInteraction();
      return;
    }
    final paperPoint = _toPaper(event.localPosition);

    final active = _activeStroke;
    if (active != null) {
      final last = active.points.last;
      final dx = paperPoint.dx - last.x;
      final dy = paperPoint.dy - last.y;
      final distance = math.sqrt(dx * dx + dy * dy);
      final minDistance = SketchGeometry.minPointDistance(_displayScale);
      if (distance < minDistance) return;
      if (active.points.length >= SketchLimits.maxRawPointsPerStroke) return;
      final pressure = _pressureFor(event, paperPoint);
      _lastMoveTime = event.timeStamp;
      _lastPaperPoint = paperPoint;
      setState(() {
        _activeStroke = active.copyWith(
          points: <SketchPoint>[
            ...active.points,
            SketchPoint(paperPoint.dx, paperPoint.dy, pressure),
          ],
        );
      });
      return;
    }

    switch (_dragMode) {
      case _DragMode.boxSelect:
        final start = _dragStartPaper;
        if (start == null) return;
        final left = math.min(start.dx, paperPoint.dx);
        final top = math.min(start.dy, paperPoint.dy);
        final width = (paperPoint.dx - start.dx).abs();
        final height = (paperPoint.dy - start.dy).abs();
        setState(() {
          _boxSelectRect = SketchRect(left, top, width, height);
        });
        break;
      case _DragMode.move:
        final start = _dragStartPaper;
        if (start == null) return;
        final dx = paperPoint.dx - start.dx;
        final dy = paperPoint.dy - start.dy;
        final scale = _displayScale <= 0 ? 1.0 : _displayScale;
        if (!_dragMoved && (dx.abs() > 3.0 / scale || dy.abs() > 3.0 / scale)) {
          _dragMoved = true;
        }
        if (_dragMoved) {
          controller.updateTransform(dx: dx, dy: dy);
        }
        break;
      case _DragMode.scale:
        final start = _dragStartPaper;
        final pivot = _dragPivot;
        if (start == null || pivot == null) return;
        final v0x = start.dx - pivot.dx;
        final v0y = start.dy - pivot.dy;
        final lenSq = v0x * v0x + v0y * v0y;
        if (lenSq <= 1e-9) return;
        final displayScale = _displayScale <= 0 ? 1.0 : _displayScale;
        if (!_dragMoved &&
            (paperPoint - start).distance <= 3.0 / displayScale) {
          return;
        }
        _dragMoved = true;
        final vx = paperPoint.dx - pivot.dx;
        final vy = paperPoint.dy - pivot.dy;
        final scale = ((vx * v0x + vy * v0y) / lenSq).clamp(0.05, 20.0);
        controller.updateTransform(scale: scale);
        break;
      case _DragMode.textTap:
      case _DragMode.none:
        break;
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    if (event.pointer != _activePointer) return;
    final controller = widget.controller;
    if (controller.isCropping) {
      _abortActiveInteraction();
      return;
    }
    final kind = _activeKind;
    final active = _activeStroke;
    if (active != null) {
      final wasEraser = _activeIsEraser;
      final brush = _activeBrush;
      final color = _activeColor;
      final width = _activeWidth;
      _discardActiveStroke();
      _releasePointer();
      setState(() {});
      controller.commitStroke(
        brush: brush,
        color: color,
        width: width,
        eraser: wasEraser,
        points: active.points,
      );
      if (controller.isCanvasFull) widget.onCanvasFull?.call();
      return;
    }

    final mode = _dragMode;
    final start = _dragStartPaper;
    _releasePointer();
    if (mode == _DragMode.textTap) {
      _resetDrag(notify: false);
      if (start != null) {
        final scale = _displayScale <= 0 ? 1.0 : _displayScale;
        widget.onTextTap(start, controller.width * 4 / scale);
      }
      return;
    }
    if (mode == _DragMode.move || mode == _DragMode.scale) {
      final moved = _dragMoved;
      final selectedId = controller.selectedIds.length == 1
          ? controller.selectedIds.first
          : null;
      _resetDrag(notify: false);
      if (!moved) {
        controller.cancelTransform();
        if (selectedId != null && start != null) {
          _handleSelectTapUp(selectedId, start, event.timeStamp);
        }
        return;
      }
      _clearLastTextTap();
      controller.commitTransform();
      return;
    }
    if (mode == _DragMode.boxSelect) {
      final rect = _boxSelectRect;
      final scale = _displayScale <= 0 ? 1.0 : _displayScale;
      final minDrag = 4.0 / scale;
      _resetDrag(notify: false);
      if (rect != null && rect.width >= minDrag && rect.height >= minDrag) {
        controller.selectInRect(rect);
      } else {
        controller.clearSelection();
      }
      return;
    }
    _resetDrag(notify: false);
    if (kind == PointerDeviceKind.stylus) _stylusActive = false;
  }

  void _onPointerCancel(PointerCancelEvent event) {
    if (event.pointer != _activePointer) return;
    final mode = _dragMode;
    _discardActiveStroke();
    _releasePointer();
    _resetDrag(notify: false);
    _clearLastTextTap();
    if (mode == _DragMode.move || mode == _DragMode.scale) {
      widget.controller.cancelTransform();
    }
    setState(() {});
  }

  void _resetDrag({required bool notify}) {
    final hadState =
        _dragMode != _DragMode.none ||
        _boxSelectRect != null ||
        _dragStartPaper != null ||
        _dragPivot != null;
    _dragMode = _DragMode.none;
    _dragStartPaper = null;
    _dragPivot = null;
    _boxSelectRect = null;
    _dragMoved = false;
    if (notify && hadState && mounted) setState(() {});
  }

  void _clearLastTextTap() {
    _lastTextTapId = null;
    _lastTextTapTime = null;
    _lastTextTapPaper = null;
  }

  void _handleSelectTapUp(
    String elementId,
    Offset paperPoint,
    Duration timeStamp,
  ) {
    final element = widget.controller.document.elementById(elementId);
    if (element is! TextElement) {
      _clearLastTextTap();
      return;
    }
    final lastId = _lastTextTapId;
    final lastTime = _lastTextTapTime;
    final lastPoint = _lastTextTapPaper;
    final scale = _displayScale <= 0 ? 1.0 : _displayScale;
    final isDoubleTap =
        lastId == elementId &&
        lastTime != null &&
        lastPoint != null &&
        timeStamp >= lastTime &&
        timeStamp - lastTime <= kDoubleTapTimeout &&
        (paperPoint - lastPoint).distance <= _textDoubleTapSlop / scale;
    if (isDoubleTap) {
      _clearLastTextTap();
      widget.onTextEdit?.call(element);
      return;
    }
    _lastTextTapId = elementId;
    _lastTextTapTime = timeStamp;
    _lastTextTapPaper = paperPoint;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final viewport = Size(
              constraints.maxWidth.isFinite ? constraints.maxWidth : 0,
              constraints.maxHeight.isFinite ? constraints.maxHeight : 0,
            );
            final paper = controller.paper;
            final fit = math.min(
              viewport.width / paper.width,
              viewport.height / paper.height,
            );
            final rawScale = fit.isFinite && fit > 0 ? fit : 1.0;
            final scale = controller.isCropping ? rawScale * 0.94 : rawScale;
            final origin = Offset(
              (viewport.width - paper.width * scale) / 2,
              (viewport.height - paper.height * scale) / 2,
            );
            _displayScale = scale;
            _origin = origin;
            final paperRect = Rect.fromLTWH(
              origin.dx,
              origin.dy,
              paper.width * scale,
              paper.height * scale,
            );
            final showHint = !controller.hasChanges && !controller.isCropping;
            return Semantics(
              label: AppLocalizations.of(context)?.sketchCanvasLabel ?? '',
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerUp,
                onPointerCancel: _onPointerCancel,
                child: MouseRegion(
                  cursor: SystemMouseCursors.precise,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ClipRect(
                            key: const ValueKey<String>(
                              'sketch-paper-shadow-clip',
                            ),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fromRect(
                                  rect: paperRect,
                                  child: DecoratedBox(
                                    key: const ValueKey<String>(
                                      'sketch-paper-shadow',
                                    ),
                                    decoration: BoxDecoration(
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: 0.18,
                                          ),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned.fromRect(
                        rect: paperRect,
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: SketchDocumentPainter(
                              document: controller.document,
                              backgroundImage: controller.backgroundImage,
                              selectionBounds: controller.selectionBounds,
                              transformPreview: controller.transformPreview,
                              activeEraser: _activeIsEraser
                                  ? _activeStroke
                                  : null,
                              displayScale: scale,
                              selectionColor: cs.primary,
                            ),
                          ),
                        ),
                      ),
                      if (showHint)
                        Positioned.fromRect(
                          rect: paperRect,
                          child: IgnorePointer(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  widget.hintText,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    color: Color(0xFF9E9E9E),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      Positioned.fill(
                        child: IgnorePointer(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: SketchOverlayPainter(
                                activeStroke: _activeIsEraser
                                    ? null
                                    : _activeStroke,
                                boxSelectRect: _boxSelectRect,
                                origin: origin,
                                displayScale: scale,
                                paperSize: Size(paper.width, paper.height),
                                selectionColor: cs.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (controller.isCropping && controller.cropRect != null)
                        Positioned.fill(
                          child: SketchCropOverlay(
                            controller: controller,
                            origin: origin,
                            displayScale: scale,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
