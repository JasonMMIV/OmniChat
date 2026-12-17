import 'sketch_geometry.dart';

export 'sketch_geometry.dart' show SketchPoint, SketchRect;

/// Brush kinds understood by the renderer.
enum SketchBrushKind { pen, marker, calligraphy, highlighter, dashed, flat }

/// Brush-specific size/opacity multipliers (mirrors rikkahub SketchBrush).
extension SketchBrushKindMetrics on SketchBrushKind {
  /// Drawn width relative to the selected brush width.
  double get widthScale => switch (this) {
    SketchBrushKind.marker => 1.6,
    SketchBrushKind.flat => 2.5,
    SketchBrushKind.calligraphy => 2.5,
    SketchBrushKind.highlighter => 4.0,
    _ => 1.0,
  };

  /// Drawn opacity relative to the selected color.
  double get opacity => switch (this) {
    SketchBrushKind.highlighter => 0.4,
    _ => 1.0,
  };
}

/// Hard limits for the editor (see plan §7.4).
class SketchLimits {
  SketchLimits._();

  static const int maxElements = 1000;
  static const int maxRawPointsPerStroke = 8000;
  static const int maxSmoothPointsPerStroke = 32000;
  static const int maxDocumentPoints = 150000;
  static const int maxRetainedHistoryPoints = 300000;
  static const int maxUndoEntries = 100;
  static const int maxTextLength = 500;
}

class SketchPaper {
  const SketchPaper({
    required this.width,
    required this.height,
    this.backgroundPath,
    this.backgroundPixelWidth = 0,
    this.backgroundPixelHeight = 0,
    this.backgroundSrcRect,
  });

  final double width;
  final double height;

  /// Source path of the underlay image (null for blank paper).
  final String? backgroundPath;
  final int backgroundPixelWidth;
  final int backgroundPixelHeight;

  /// Optional crop rectangle in decoded [backgroundImage] source pixel
  /// coordinates. When null, the full decoded background image is drawn.
  final SketchRect? backgroundSrcRect;

  double get aspectRatio => height <= 0 ? 1.0 : width / height;

  bool get hasBackground =>
      backgroundPath != null && backgroundPath!.isNotEmpty;

  bool get isCropped => hasBackground && backgroundSrcRect != null;

  SketchRect? get effectiveBackgroundSrcRect {
    if (!hasBackground ||
        backgroundPixelWidth <= 0 ||
        backgroundPixelHeight <= 0) {
      return null;
    }
    return backgroundSrcRect ??
        SketchRect(
          0,
          0,
          backgroundPixelWidth.toDouble(),
          backgroundPixelHeight.toDouble(),
        );
  }
}

class SketchStroke {
  const SketchStroke({
    required this.id,
    required this.brush,
    required this.color,
    required this.width,
    required this.points,
  });

  final String id;
  final SketchBrushKind brush;

  /// 0xAARRGGBB.
  final int color;

  /// Logical width of the brush.
  final double width;
  final List<SketchPoint> points;

  int get pointCount => points.length;

  SketchStroke copyWith({
    String? id,
    SketchBrushKind? brush,
    int? color,
    double? width,
    List<SketchPoint>? points,
  }) {
    return SketchStroke(
      id: id ?? this.id,
      brush: brush ?? this.brush,
      color: color ?? this.color,
      width: width ?? this.width,
      points: points ?? this.points,
    );
  }
}

class SketchText {
  const SketchText({
    required this.id,
    required this.text,
    required this.x,
    required this.y,
    required this.maxWidth,
    required this.color,
    required this.fontSize,
    required this.bounds,
  });

  final String id;
  final String text;
  final double x;
  final double y;
  final double maxWidth;
  final int color;
  final double fontSize;

  /// Cached bounds measured with TextPainter (core hit tests read this).
  final SketchRect bounds;

  SketchText copyWith({
    String? id,
    String? text,
    double? x,
    double? y,
    double? maxWidth,
    int? color,
    double? fontSize,
    SketchRect? bounds,
  }) {
    return SketchText(
      id: id ?? this.id,
      text: text ?? this.text,
      x: x ?? this.x,
      y: y ?? this.y,
      maxWidth: maxWidth ?? this.maxWidth,
      color: color ?? this.color,
      fontSize: fontSize ?? this.fontSize,
      bounds: bounds ?? this.bounds,
    );
  }
}

sealed class SketchElement {
  const SketchElement();

  String get id;
}

class StrokeElement extends SketchElement {
  const StrokeElement(this.stroke);

  final SketchStroke stroke;

  @override
  String get id => stroke.id;
}

class EraseElement extends SketchElement {
  const EraseElement(this.stroke);

  final SketchStroke stroke;

  @override
  String get id => stroke.id;
}

class TextElement extends SketchElement {
  const TextElement(this.text);

  final SketchText text;

  @override
  String get id => text.id;
}

class SketchDocument {
  SketchDocument({
    required this.paper,
    List<SketchElement> elements = const <SketchElement>[],
    this.revision = 0,
  }) : elements = List<SketchElement>.unmodifiable(elements);

  final SketchPaper paper;
  final List<SketchElement> elements;
  final int revision;

  /// Cached total number of stroke points (after smoothing).
  late final int pointCount = _countPoints();

  int _countPoints() {
    var total = 0;
    for (final element in elements) {
      switch (element) {
        case StrokeElement(:final stroke):
          total += stroke.points.length;
        case EraseElement(:final stroke):
          total += stroke.points.length;
        case TextElement():
          break;
      }
    }
    return total;
  }

  bool get isEmpty => elements.isEmpty;

  /// True when at least one visible mark (stroke or text) exists.
  bool get hasDrawnContent =>
      elements.any((e) => e is StrokeElement || e is TextElement);

  bool get isCropped => paper.isCropped;

  /// True when the document has visible marks or a cropped background.
  bool get hasChanges => hasDrawnContent || isCropped;

  SketchElement? elementById(String id) {
    for (final element in elements) {
      if (element.id == id) return element;
    }
    return null;
  }

  SketchDocument copyWith({
    SketchPaper? paper,
    List<SketchElement>? elements,
    int? revision,
  }) {
    return SketchDocument(
      paper: paper ?? this.paper,
      elements: elements ?? this.elements,
      revision: revision ?? this.revision,
    );
  }
}

class SketchHistoryEntry {
  const SketchHistoryEntry({required this.before, required this.after});

  final SketchDocument before;
  final SketchDocument after;
}

/// Live transform applied to selected elements while dragging (preview only;
/// committed elements are rebuilt with new ids).
class SketchTransformPreview {
  const SketchTransformPreview({
    required this.ids,
    required this.pivotX,
    required this.pivotY,
    required this.scale,
    required this.dx,
    required this.dy,
  });

  final Set<String> ids;
  final double pivotX;
  final double pivotY;
  final double scale;
  final double dx;
  final double dy;

  bool get isIdentity => scale == 1.0 && dx == 0.0 && dy == 0.0;

  SketchTransformPreview copyWith({
    Set<String>? ids,
    double? pivotX,
    double? pivotY,
    double? scale,
    double? dx,
    double? dy,
  }) {
    return SketchTransformPreview(
      ids: ids ?? this.ids,
      pivotX: pivotX ?? this.pivotX,
      pivotY: pivotY ?? this.pivotY,
      scale: scale ?? this.scale,
      dx: dx ?? this.dx,
      dy: dy ?? this.dy,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SketchTransformPreview &&
        other.pivotX == pivotX &&
        other.pivotY == pivotY &&
        other.scale == scale &&
        other.dx == dx &&
        other.dy == dy &&
        other.ids.length == ids.length &&
        other.ids.containsAll(ids);
  }

  @override
  int get hashCode =>
      Object.hash(pivotX, pivotY, scale, dx, dy, Object.hashAllUnordered(ids));
}
