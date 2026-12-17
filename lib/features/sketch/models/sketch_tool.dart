import 'package:flutter/painting.dart';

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

  /// Selected brush widths in logical dp. [SketchCanvas] converts them to
  /// paper units by dividing by the current display scale, like rikkahub.
  static const List<double> widths = <double>[3.0, 6.0, 12.0];
  static const int defaultColor = 0xFF000000;
  static const int defaultCustomColor = 0xFFE91E63;
  static const double defaultWidth = 6.0;

  /// Full hue wheel for the custom color swatch and picker.
  static final List<Color> hueColors = List<Color>.unmodifiable(
    List<Color>.generate(
      7,
      (i) => HSVColor.fromAHSV(1, ((i * 60) % 360).toDouble(), 1, 1).toColor(),
    ),
  );

  static const double eraserWidthMultiplier = 4.0;
}
