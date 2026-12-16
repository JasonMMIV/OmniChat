import '../../../core/services/sketch/sketch_document.dart';

/// UI tool selection (core brush kinds live in [SketchBrushKind]).
enum SketchTool {
  pen,
  marker,
  calligraphy,
  highlighter,
  dashed,
  flat,
  eraser,
  text,
  select,
}

extension SketchToolX on SketchTool {
  SketchBrushKind? get brushKind {
    switch (this) {
      case SketchTool.pen:
        return SketchBrushKind.pen;
      case SketchTool.marker:
        return SketchBrushKind.marker;
      case SketchTool.calligraphy:
        return SketchBrushKind.calligraphy;
      case SketchTool.highlighter:
        return SketchBrushKind.highlighter;
      case SketchTool.dashed:
        return SketchBrushKind.dashed;
      case SketchTool.flat:
        return SketchBrushKind.flat;
      case SketchTool.eraser:
      case SketchTool.text:
      case SketchTool.select:
        return null;
    }
  }

  bool get isBrush => brushKind != null;
}

class SketchPalette {
  SketchPalette._();

  /// Black, red, orange, green, blue, purple.
  static const List<int> presetColors = <int>[
    0xFF000000,
    0xFFE53935,
    0xFFFB8C00,
    0xFF43A047,
    0xFF1E88E5,
    0xFF8E24AA,
  ];

  static const List<double> widths = <double>[3.0, 6.0, 12.0];
  static const int defaultColor = 0xFF000000;
  static const double defaultWidth = 6.0;

  static const double highlighterOpacity = 0.35;
  static const double eraserWidthMultiplier = 4.0;
}
