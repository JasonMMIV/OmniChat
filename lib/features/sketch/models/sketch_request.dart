import '../../../core/services/sketch/sketch_export_policy.dart';

/// Parameters for opening the sketch editor.
class SketchRequest {
  const SketchRequest({
    this.backgroundPath,
    this.initialRatio = SketchPaperRatio.fitScreen,
  });

  /// Source image used as the underlay. Non-null selects annotation mode.
  final String? backgroundPath;

  /// Initial paper ratio for a blank sketch.
  final SketchPaperRatio initialRatio;

  bool get isAnnotate => backgroundPath != null;
}
