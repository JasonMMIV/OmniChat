import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../core/services/sketch/sketch_document.dart';
import '../../../core/services/sketch/sketch_export_policy.dart';
import '../../../core/services/sketch/sketch_geometry.dart';
import '../../../core/services/sketch/sketch_hit_testing.dart';
import '../models/sketch_tool.dart';
import '../painters/sketch_scene_renderer.dart';

/// Editor state: immutable document snapshots + history + tool options +
/// selection/transform preview + the decoded underlay image.
///
/// The decoded [ui.Image] lives on the controller (never inside documents) so
/// undo/redo never holds a disposed GPU handle.
class SketchEditorController extends ChangeNotifier {
  SketchEditorController({
    required SketchPaper paper,
    ui.Image? backgroundImage,
    SketchTool initialTool = SketchTool.pen,
    int initialColor = SketchPalette.defaultColor,
    double initialWidth = SketchPalette.defaultWidth,
  }) : _doc = SketchDocument(paper: paper),
       // ignore: prefer_initializing_formals
       _backgroundImage = backgroundImage,
       _tool = initialTool,
       _color = initialColor,
       _width = initialWidth {
    if (initialTool.isBrush) _lastBrushTool = initialTool;
  }

  /// Fallback paper-unit font size for callers that do not pass one.
  /// Interactive text insertion uses `width * 4 / displayScale` like rikkahub.
  static const double defaultFontSize = 48.0;

  ui.Image? _backgroundImage;
  ui.Image? get backgroundImage => _backgroundImage;

  int _backgroundUseCount = 0;
  final List<ui.Image> _pendingBackgroundDisposals = <ui.Image>[];

  SketchDocument _doc;
  SketchDocument get document => _doc;
  SketchPaper get paper => _doc.paper;

  SketchTool _tool;
  SketchTool get tool => _tool;

  int _color;
  int get color => _color;

  double _width;
  double get width => _width;

  int? _customColor;
  int? get customColor => _customColor;

  bool _usingCustomColor = false;
  bool get usingCustomColor => _usingCustomColor;

  bool _pickingColor = false;
  bool get pickingColor => _pickingColor;

  SketchTool _lastBrushTool = SketchTool.pen;

  /// The brush tool that will be used next (even while another tool is active).
  SketchTool get activeBrush => _tool.isBrush ? _tool : _lastBrushTool;

  bool get isErasing => _tool == SketchTool.eraser;

  final List<SketchHistoryEntry> _undo = <SketchHistoryEntry>[];
  final List<SketchHistoryEntry> _redo = <SketchHistoryEntry>[];
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  final Set<String> _selectedIds = <String>{};
  Set<String> get selectedIds => Set<String>.unmodifiable(_selectedIds);
  bool get hasSelection => _selectedIds.isNotEmpty;

  SketchTransformPreview? _transformPreview;
  SketchTransformPreview? get transformPreview => _transformPreview;

  bool _cropping = false;
  bool get isCropping => _cropping;

  SketchRect? _cropRect;
  SketchRect? get cropRect => _cropRect;

  SketchCropRatio _cropRatio = SketchCropRatio.free;
  SketchCropRatio get cropRatio => _cropRatio;

  int _idCounter = 0;
  String _newId() => 'el_${_idCounter++}';

  bool get hasDrawnContent => _doc.hasDrawnContent;
  bool get hasElements => _doc.elements.isNotEmpty;
  bool get canCrop => _doc.paper.effectiveBackgroundSrcRect != null;
  bool get isCropped => _doc.isCropped;
  bool get hasChanges => _doc.hasChanges;

  /// Both blank and annotation modes require at least one visible mark or a
  /// cropped background image.
  bool get canInsert => _doc.hasChanges;

  double get minCropSize {
    final shortSide = math.min(paper.width, paper.height);
    if (!shortSide.isFinite || shortSide <= 0) return 1.0;
    final preferred = math.max(32.0, shortSide * 0.08);
    final upper = math.max(1.0, shortSide * 0.4);
    return math.max(1.0, math.min(upper, preferred));
  }

  /// Rounded source-pixel dimensions corresponding to the active [cropRect].
  ({int width, int height})? get cropPreviewPixels {
    final rect = _cropRect;
    if (!_cropping || rect == null) return null;
    final src = paper.effectiveBackgroundSrcRect;
    if (src == null || paper.width <= 0 || paper.height <= 0) return null;
    final pxW = math.max(1, (rect.width * src.width / paper.width).round());
    final pxH = math.max(1, (rect.height * src.height / paper.height).round());
    return (width: pxW, height: pxH);
  }

  /// Plan §7.4: a committed stroke may finish even when it fills the canvas,
  /// then new elements are blocked.
  bool get canStartNewElement =>
      _doc.elements.length < SketchLimits.maxElements &&
      _doc.pointCount < SketchLimits.maxDocumentPoints;

  bool get isCanvasFull => !canStartNewElement;

  @visibleForTesting
  int get retainedPointCount => _retainedPointCount();

  int _retainedPointCount() {
    // SketchDocument uses identity equality, so this set counts each snapshot
    // once even though adjacent history entries share documents.
    final docs = <SketchDocument>{_doc};
    for (final entry in _undo) {
      docs.add(entry.before);
      docs.add(entry.after);
    }
    for (final entry in _redo) {
      docs.add(entry.before);
      docs.add(entry.after);
    }
    var total = 0;
    for (final doc in docs) {
      total += doc.pointCount;
    }
    return total;
  }

  // ---------------------------------------------------------------------------
  // Tool options
  // ---------------------------------------------------------------------------

  void setTool(SketchTool tool) {
    if (tool.isBrush) _lastBrushTool = tool;
    if (_tool == tool && !_pickingColor) return;
    _tool = tool;
    _pickingColor = false;
    _selectedIds.clear();
    _transformPreview = null;
    notifyListeners();
  }

  void useBrush(SketchTool brush) {
    if (!brush.isBrush) return;
    _lastBrushTool = brush;
    final changed = _tool != brush || _pickingColor;
    _tool = brush;
    _pickingColor = false;
    _selectedIds.clear();
    _transformPreview = null;
    if (changed) notifyListeners();
  }

  void setColor(int color) {
    if (_color == color && !_usingCustomColor && !_pickingColor) return;
    _color = color;
    _usingCustomColor = false;
    _pickingColor = false;
    notifyListeners();
  }

  /// Picks a preset swatch: selects it, closes the color panel and puts the
  /// eraser away so the next stroke uses this color.
  void usePresetColor(int color) {
    final wasErasing = _tool == SketchTool.eraser;
    if (wasErasing) _tool = _lastBrushTool;
    if (_color == color &&
        !_usingCustomColor &&
        !_pickingColor &&
        !wasErasing) {
      return;
    }
    _color = color;
    _usingCustomColor = false;
    _pickingColor = false;
    notifyListeners();
  }

  /// Updates the custom color live (used by the floating color picker).
  void useCustomColor(int color) {
    final wasErasing = _tool == SketchTool.eraser;
    if (wasErasing) _tool = _lastBrushTool;
    if (_customColor == color &&
        _color == color &&
        _usingCustomColor &&
        !wasErasing) {
      return;
    }
    _customColor = color;
    _color = color;
    _usingCustomColor = true;
    notifyListeners();
  }

  /// Rikkahub custom swatch behavior: first tap starts with a vivid seed and
  /// opens the picker; later taps select it, and tapping the selected swatch
  /// toggles the picker panel.
  void onCustomColorTap() {
    final custom = _customColor;
    if (custom == null) {
      _customColor = SketchPalette.defaultCustomColor;
      _color = _customColor!;
      _usingCustomColor = true;
      _pickingColor = true;
      if (_tool == SketchTool.eraser) _tool = _lastBrushTool;
      notifyListeners();
      return;
    }
    final customSelected = !isErasing && _usingCustomColor;
    if (!customSelected) {
      useCustomColor(custom);
      return;
    }
    _pickingColor = !_pickingColor;
    notifyListeners();
  }

  void closeColorPicker() {
    if (!_pickingColor) return;
    _pickingColor = false;
    notifyListeners();
  }

  void setWidth(double width) {
    if (_width == width) return;
    _width = width;
    notifyListeners();
  }

  void decreaseWidth() => _stepWidth(-1);

  void increaseWidth() => _stepWidth(1);

  void _stepWidth(int delta) {
    final widths = SketchPalette.widths;
    var idx = 0;
    var best = double.infinity;
    for (var i = 0; i < widths.length; i++) {
      final d = (widths[i] - _width).abs();
      if (d < best) {
        best = d;
        idx = i;
      }
    }
    final nextIdx = (idx + delta).clamp(0, widths.length - 1);
    final next = widths[nextIdx];
    if (next == _width) return;
    _width = next;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // History
  // ---------------------------------------------------------------------------

  void commit(SketchDocument next) {
    if (identical(next, _doc)) return;
    _undo.add(SketchHistoryEntry(before: _doc, after: next));
    // Redo history is discarded by a new commit; clear it before trimming so
    // its points are not counted against the retained-point budget.
    _redo.clear();
    while (_undo.length > SketchLimits.maxUndoEntries) {
      _undo.removeAt(0);
    }
    while (_undo.isNotEmpty &&
        _retainedPointCount() > SketchLimits.maxRetainedHistoryPoints) {
      _undo.removeAt(0);
    }
    _doc = next;
    notifyListeners();
  }

  void undo() {
    if (_cropping || _undo.isEmpty) return;
    final entry = _undo.removeLast();
    _redo.add(entry);
    _doc = entry.before;
    _selectedIds.clear();
    _transformPreview = null;
    notifyListeners();
  }

  void redo() {
    if (_cropping || _redo.isEmpty) return;
    final entry = _redo.removeLast();
    _undo.add(entry);
    while (_undo.length > SketchLimits.maxUndoEntries) {
      _undo.removeAt(0);
    }
    _doc = entry.after;
    _selectedIds.clear();
    _transformPreview = null;
    notifyListeners();
  }

  /// Clear is an undoable commit (plan §7.3).
  void clear() {
    if (_cropping || _doc.elements.isEmpty) return;
    _selectedIds.clear();
    _transformPreview = null;
    commit(
      _doc.copyWith(
        elements: const <SketchElement>[],
        revision: _doc.revision + 1,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Elements
  // ---------------------------------------------------------------------------

  /// Commits a finished stroke / eraser stroke. Points are smoothed with
  /// Chaikin (2 iterations) and capped at 32k points.
  void commitStroke({
    required SketchBrushKind brush,
    required int color,
    required double width,
    required bool eraser,
    required List<SketchPoint> points,
  }) {
    if (points.isEmpty) return;
    List<SketchPoint> smoothed;
    if (points.length < 2) {
      smoothed = List<SketchPoint>.of(points);
    } else {
      smoothed = SketchGeometry.chaikin(
        points,
        iterations: 2,
        maxPoints: SketchLimits.maxSmoothPointsPerStroke,
      );
    }
    final stroke = SketchStroke(
      id: _newId(),
      brush: eraser ? SketchBrushKind.pen : brush,
      color: color,
      width: width,
      points: List<SketchPoint>.unmodifiable(smoothed),
    );
    final element = eraser ? EraseElement(stroke) : StrokeElement(stroke);
    commit(
      _doc.copyWith(
        elements: <SketchElement>[..._doc.elements, element],
        revision: _doc.revision + 1,
      ),
    );
  }

  String? addText({
    required String text,
    required double x,
    required double y,
    double? maxWidth,
    double? fontSize,
    int? color,
  }) {
    if (!canStartNewElement) return null;
    var value = text.trim();
    if (value.isEmpty) return null;
    if (value.length > SketchLimits.maxTextLength) {
      value = value.substring(0, SketchLimits.maxTextLength);
    }
    final paper = _doc.paper;
    final px = x.clamp(0.0, math.max(0.0, paper.width - 1)).toDouble();
    final py = y.clamp(0.0, math.max(0.0, paper.height - 1)).toDouble();
    final effectiveMaxWidth =
        maxWidth ??
        math.max(40.0, math.min(paper.width - px, paper.width * 0.7));
    final effectiveFontSize = fontSize ?? defaultFontSize;
    final effectiveColor = color ?? _color;
    final bounds = measureSketchTextBounds(
      text: value,
      fontSize: effectiveFontSize,
      maxWidth: effectiveMaxWidth,
      x: px,
      y: py,
    );
    final id = _newId();
    final textElement = SketchText(
      id: id,
      text: value,
      x: px,
      y: py,
      maxWidth: effectiveMaxWidth,
      color: effectiveColor,
      fontSize: effectiveFontSize,
      bounds: bounds,
    );
    commit(
      _doc.copyWith(
        elements: <SketchElement>[..._doc.elements, TextElement(textElement)],
        revision: _doc.revision + 1,
      ),
    );
    return id;
  }

  /// Topmost text element whose cached bounds contain ([x], [y]).
  TextElement? textElementAt(double x, double y) {
    for (var i = _doc.elements.length - 1; i >= 0; i--) {
      final element = _doc.elements[i];
      if (element is TextElement &&
          element.text.bounds
              .expand(SketchHitTesting.textTolerance)
              .contains(x, y)) {
        return element;
      }
    }
    return null;
  }

  /// Replaces the content of an existing text element in place, keeping its
  /// position, style and id. Empty (or whitespace-only) text removes the
  /// element, matching [addText]'s trim behaviour.
  ///
  /// Returns [id] when the edit was applied or unchanged. Returns null when
  /// [id] is missing or not a text element, or when the element was removed.
  String? updateText({required String id, required String text}) {
    final index = _doc.elements.indexWhere((e) => e.id == id);
    if (index < 0) return null;
    final element = _doc.elements[index];
    if (element is! TextElement) return null;
    final current = element.text;
    var value = text.trim();
    if (value == current.text) return id;
    _transformPreview = null;
    if (value.isEmpty) {
      _selectedIds.remove(id);
      final remaining = List<SketchElement>.of(_doc.elements)..removeAt(index);
      commit(_doc.copyWith(elements: remaining, revision: _doc.revision + 1));
      return null;
    }
    if (value.length > SketchLimits.maxTextLength) {
      value = value.substring(0, SketchLimits.maxTextLength);
    }
    final bounds = measureSketchTextBounds(
      text: value,
      fontSize: current.fontSize,
      maxWidth: current.maxWidth,
      x: current.x,
      y: current.y,
    );
    final updated = current.copyWith(text: value, bounds: bounds);
    final elements = List<SketchElement>.of(_doc.elements);
    elements[index] = TextElement(updated);
    commit(_doc.copyWith(elements: elements, revision: _doc.revision + 1));
    return id;
  }

  // ---------------------------------------------------------------------------
  // Selection
  // ---------------------------------------------------------------------------

  SketchRect? get selectionBounds {
    if (_selectedIds.isEmpty) return null;
    SketchRect? combined;
    for (final element in _doc.elements) {
      if (!_selectedIds.contains(element.id)) continue;
      final b = SketchHitTesting.elementBounds(element);
      combined = combined == null ? b : combined.union(b);
    }
    if (combined == null) return null;
    final preview = _transformPreview;
    if (preview != null) return _transformRect(combined, preview);
    return combined;
  }

  static SketchRect _transformRect(SketchRect r, SketchTransformPreview p) {
    final left = (r.left - p.pivotX) * p.scale + p.pivotX + p.dx;
    final top = (r.top - p.pivotY) * p.scale + p.pivotY + p.dy;
    return SketchRect(left, top, r.width * p.scale, r.height * p.scale);
  }

  bool selectElementAt(double x, double y) {
    final hit = SketchHitTesting.hitTest(_doc, x, y);
    _transformPreview = null;
    if (hit == null) {
      final hadSelection = _selectedIds.isNotEmpty;
      _selectedIds.clear();
      if (hadSelection) notifyListeners();
      return false;
    }
    if (_selectedIds.length == 1 && _selectedIds.contains(hit.id)) {
      return true;
    }
    _selectedIds
      ..clear()
      ..add(hit.id);
    notifyListeners();
    return true;
  }

  void selectInRect(SketchRect rect) {
    final hits = SketchHitTesting.boxSelect(_doc, rect);
    _transformPreview = null;
    _selectedIds
      ..clear()
      ..addAll(hits.map((e) => e.id));
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedIds.isEmpty && _transformPreview == null) return;
    _selectedIds.clear();
    _transformPreview = null;
    notifyListeners();
  }

  void deleteSelection() {
    if (_selectedIds.isEmpty) return;
    final remaining = _doc.elements
        .where((e) => !_selectedIds.contains(e.id))
        .toList(growable: false);
    if (remaining.length == _doc.elements.length) return;
    _selectedIds.clear();
    _transformPreview = null;
    commit(_doc.copyWith(elements: remaining, revision: _doc.revision + 1));
  }

  // ---------------------------------------------------------------------------
  // Transform preview (move / uniform scale)
  // ---------------------------------------------------------------------------

  bool beginTransform({double pivotX = 0, double pivotY = 0}) {
    if (_selectedIds.isEmpty) return false;
    _transformPreview = SketchTransformPreview(
      ids: Set<String>.unmodifiable(_selectedIds),
      pivotX: pivotX,
      pivotY: pivotY,
      scale: 1,
      dx: 0,
      dy: 0,
    );
    return true;
  }

  void updateTransform({
    double? pivotX,
    double? pivotY,
    double? scale,
    double? dx,
    double? dy,
  }) {
    final p = _transformPreview;
    if (p == null) return;
    _transformPreview = p.copyWith(
      pivotX: pivotX,
      pivotY: pivotY,
      scale: scale,
      dx: dx,
      dy: dy,
    );
    notifyListeners();
  }

  void cancelTransform() {
    if (_transformPreview == null) return;
    _transformPreview = null;
    notifyListeners();
  }

  void commitTransform() {
    final preview = _transformPreview;
    _transformPreview = null;
    if (preview == null) return;
    if (preview.isIdentity) {
      notifyListeners();
      return;
    }
    final newSelected = <String>{};
    final nextElements = <SketchElement>[];
    for (final element in _doc.elements) {
      if (!preview.ids.contains(element.id)) {
        nextElements.add(element);
        continue;
      }
      final transformed = _transformElement(element, preview);
      if (transformed != null) {
        newSelected.add(transformed.id);
        nextElements.add(transformed);
      }
    }
    _selectedIds
      ..clear()
      ..addAll(newSelected);
    commit(_doc.copyWith(elements: nextElements, revision: _doc.revision + 1));
  }

  SketchElement? _transformElement(
    SketchElement element,
    SketchTransformPreview p,
  ) {
    SketchPoint transformPoint(SketchPoint pt) => SketchPoint(
      (pt.x - p.pivotX) * p.scale + p.pivotX + p.dx,
      (pt.y - p.pivotY) * p.scale + p.pivotY + p.dy,
      pt.pressure,
    );

    switch (element) {
      case StrokeElement(:final stroke):
        final id = _newId();
        return StrokeElement(
          stroke.copyWith(
            id: id,
            width: stroke.width * p.scale,
            points: List<SketchPoint>.unmodifiable(
              stroke.points.map(transformPoint),
            ),
          ),
        );
      case EraseElement(:final stroke):
        final id = _newId();
        return EraseElement(
          stroke.copyWith(
            id: id,
            width: stroke.width * p.scale,
            points: List<SketchPoint>.unmodifiable(
              stroke.points.map(transformPoint),
            ),
          ),
        );
      case TextElement(:final text):
        final id = _newId();
        final x = (text.x - p.pivotX) * p.scale + p.pivotX + p.dx;
        final y = (text.y - p.pivotY) * p.scale + p.pivotY + p.dy;
        final fontSize = text.fontSize * p.scale;
        final maxWidth = text.maxWidth * p.scale;
        final bounds = measureSketchTextBounds(
          text: text.text,
          fontSize: fontSize,
          maxWidth: maxWidth,
          x: x,
          y: y,
        );
        return TextElement(
          text.copyWith(
            id: id,
            x: x,
            y: y,
            fontSize: fontSize,
            maxWidth: maxWidth,
            bounds: bounds,
          ),
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Crop (background image only, undoable)
  // ---------------------------------------------------------------------------

  void enterCropMode() {
    if (!canCrop || _cropping) return;
    _cropping = true;
    _pickingColor = false;
    _selectedIds.clear();
    _transformPreview = null;
    _cropRatio = SketchCropRatio.free;
    _cropRect = SketchRect(0, 0, paper.width, paper.height);
    notifyListeners();
  }

  void cancelCropMode() {
    if (!_cropping) return;
    _cropping = false;
    _cropRect = null;
    _cropRatio = SketchCropRatio.free;
    notifyListeners();
  }

  SketchRect _clampRectForCurrentRatio(SketchRect rect) {
    final targetAspect = SketchExportPolicy.cropAspectRatio(
      _cropRatio,
      originalAspectRatio: paper.aspectRatio,
    );
    if (targetAspect == null) {
      return SketchGeometry.clampCropRect(
        rect,
        paperWidth: paper.width,
        paperHeight: paper.height,
        minSize: minCropSize,
      );
    }
    final maxBoxW = math.min(paper.width, paper.height * targetAspect);
    final minW = math.min(
      maxBoxW,
      math.max(minCropSize, minCropSize * targetAspect),
    );
    final minH = minW / targetAspect;
    return SketchGeometry.clampCropRect(
      rect,
      paperWidth: paper.width,
      paperHeight: paper.height,
      minSize: minCropSize,
      minWidth: minW,
      minHeight: minH,
    );
  }

  void updateCropRect(SketchRect rect) {
    if (!_cropping) return;
    _cropRect = _clampRectForCurrentRatio(rect);
    notifyListeners();
  }

  void setCropRatio(SketchCropRatio ratio) {
    if (!_cropping) return;
    _cropRatio = ratio;
    final targetAspect = SketchExportPolicy.cropAspectRatio(
      ratio,
      originalAspectRatio: paper.aspectRatio,
    );
    if (targetAspect != null && _cropRect != null) {
      _cropRect = SketchGeometry.fitCropRectToAspect(
        _cropRect!,
        targetAspect: targetAspect,
        paperWidth: paper.width,
        paperHeight: paper.height,
        minSize: minCropSize,
      );
    }
    notifyListeners();
  }

  void resetCrop() {
    if (!_cropping) return;
    _cropRatio = SketchCropRatio.free;
    _cropRect = SketchRect(0, 0, paper.width, paper.height);
    notifyListeners();
  }

  /// Applies the active crop non-destructively (updating `backgroundSrcRect`
  /// and shifting existing vector elements) and pushes an undoable snapshot.
  bool applyCrop() {
    final raw = _cropRect;
    if (!_cropping || !canCrop || raw == null) return false;
    final rect = _clampRectForCurrentRatio(raw);
    _cropping = false;
    _cropRect = null;
    _cropRatio = SketchCropRatio.free;

    if (SketchGeometry.isFullPaperRect(rect, paper.width, paper.height)) {
      notifyListeners();
      return false;
    }

    final curSrc = paper.effectiveBackgroundSrcRect;
    if (curSrc == null || paper.width <= 0 || paper.height <= 0) {
      notifyListeners();
      return false;
    }
    final scaleX = curSrc.width / paper.width;
    final scaleY = curSrc.height / paper.height;
    final maxSrcW = paper.backgroundPixelWidth.toDouble();
    final maxSrcH = paper.backgroundPixelHeight.toDouble();
    final srcLeft = (curSrc.left + rect.left * scaleX)
        .clamp(0.0, math.max(0.0, maxSrcW - 1.0))
        .toDouble();
    final srcTop = (curSrc.top + rect.top * scaleY)
        .clamp(0.0, math.max(0.0, maxSrcH - 1.0))
        .toDouble();
    final srcW = (rect.width * scaleX)
        .clamp(1.0, math.max(1.0, maxSrcW - srcLeft))
        .toDouble();
    final srcH = (rect.height * scaleY)
        .clamp(1.0, math.max(1.0, maxSrcH - srcTop))
        .toDouble();
    final nextSrc = SketchRect(srcLeft, srcTop, srcW, srcH);

    final nextPaper = SketchPaper(
      width: rect.width,
      height: rect.height,
      backgroundPath: paper.backgroundPath,
      backgroundPixelWidth: paper.backgroundPixelWidth,
      backgroundPixelHeight: paper.backgroundPixelHeight,
      backgroundSrcRect: nextSrc,
    );

    final dx = -rect.left;
    final dy = -rect.top;
    final newPaperRect = SketchRect(0, 0, rect.width, rect.height);
    final nextElements = <SketchElement>[];
    for (final element in _doc.elements) {
      final shifted = _shiftElement(element, dx, dy);
      if (SketchHitTesting.elementBounds(shifted).intersects(newPaperRect)) {
        nextElements.add(shifted);
      }
    }

    _selectedIds.clear();
    _transformPreview = null;
    commit(
      SketchDocument(
        paper: nextPaper,
        elements: nextElements,
        revision: _doc.revision + 1,
      ),
    );
    return true;
  }

  SketchElement _shiftElement(SketchElement element, double dx, double dy) {
    switch (element) {
      case StrokeElement(:final stroke):
        return StrokeElement(
          stroke.copyWith(
            id: _newId(),
            points: List<SketchPoint>.unmodifiable(
              stroke.points.map(
                (p) => SketchPoint(p.x + dx, p.y + dy, p.pressure),
              ),
            ),
          ),
        );
      case EraseElement(:final stroke):
        return EraseElement(
          stroke.copyWith(
            id: _newId(),
            points: List<SketchPoint>.unmodifiable(
              stroke.points.map(
                (p) => SketchPoint(p.x + dx, p.y + dy, p.pressure),
              ),
            ),
          ),
        );
      case TextElement(:final text):
        final x = text.x + dx;
        final y = text.y + dy;
        return TextElement(
          text.copyWith(
            id: _newId(),
            x: x,
            y: y,
            bounds: SketchRect(
              text.bounds.left + dx,
              text.bounds.top + dy,
              text.bounds.width,
              text.bounds.height,
            ),
          ),
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Paper / background (not part of undo history)
  // ---------------------------------------------------------------------------

  void replacePaper({required SketchPaper paper, ui.Image? backgroundImage}) {
    if (!identical(_backgroundImage, backgroundImage)) {
      _disposeBackgroundLater(_backgroundImage);
      _backgroundImage = backgroundImage;
    }
    _doc = SketchDocument(
      paper: paper,
      elements: const <SketchElement>[],
      revision: _doc.revision + 1,
    );
    _undo.clear();
    _redo.clear();
    _selectedIds.clear();
    _transformPreview = null;
    _cropping = false;
    _cropRect = null;
    _cropRatio = SketchCropRatio.free;
    notifyListeners();
  }

  /// Keeps the background image alive while an export rasterizes it.
  void Function() retainBackgroundForExport() {
    _backgroundUseCount++;
    var released = false;
    return () {
      if (released) return;
      released = true;
      _backgroundUseCount--;
      if (_backgroundUseCount == 0) {
        _disposePendingBackgrounds();
      }
    };
  }

  void _disposeBackgroundLater(ui.Image? image) {
    if (image == null) return;
    if (_backgroundUseCount > 0) {
      _pendingBackgroundDisposals.add(image);
    } else {
      image.dispose();
    }
  }

  void _disposePendingBackgrounds() {
    if (_pendingBackgroundDisposals.isEmpty) return;
    final pending = List<ui.Image>.from(_pendingBackgroundDisposals);
    _pendingBackgroundDisposals.clear();
    for (final image in pending) {
      image.dispose();
    }
  }

  @override
  void dispose() {
    if (_backgroundUseCount > 0) {
      final image = _backgroundImage;
      _backgroundImage = null;
      if (image != null) _pendingBackgroundDisposals.add(image);
    } else {
      _backgroundImage?.dispose();
      _backgroundImage = null;
      _disposePendingBackgrounds();
    }
    super.dispose();
  }
}
