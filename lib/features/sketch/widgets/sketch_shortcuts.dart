import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../controllers/sketch_editor_controller.dart';
import '../models/sketch_tool.dart';

/// Editor-scoped desktop shortcuts (never registered globally).
class SketchShortcuts extends StatelessWidget {
  const SketchShortcuts({
    super.key,
    required this.controller,
    required this.onEscape,
    required this.onInsert,
    required this.child,
    this.isExporting = false,
  });

  final SketchEditorController controller;
  final VoidCallback onEscape;
  final VoidCallback onInsert;
  final Widget child;

  /// While exporting, editing/history shortcuts are ignored. Close and insert
  /// stay bound because their handlers enforce the export lock themselves.
  final bool isExporting;

  @override
  Widget build(BuildContext context) {
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    final digitKeys = <LogicalKeyboardKey>[
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
    ];
    VoidCallback gated(VoidCallback action) => () {
      if (isExporting || controller.isCropping) return;
      action();
    };

    final bindings = <ShortcutActivator, VoidCallback>{
      SingleActivator(
        LogicalKeyboardKey.keyZ,
        control: !isMac,
        meta: isMac,
      ): gated(() {
        if (controller.canUndo) controller.undo();
      }),
      SingleActivator(
        LogicalKeyboardKey.keyZ,
        control: !isMac,
        meta: isMac,
        shift: true,
      ): gated(() {
        if (controller.canRedo) controller.redo();
      }),
      SingleActivator(
        LogicalKeyboardKey.keyY,
        control: !isMac,
        meta: isMac,
      ): gated(() {
        if (controller.canRedo) controller.redo();
      }),
      const SingleActivator(LogicalKeyboardKey.keyB): gated(
        () => controller.setTool(SketchTool.pen),
      ),
      const SingleActivator(LogicalKeyboardKey.keyM): gated(
        () => controller.setTool(SketchTool.marker),
      ),
      const SingleActivator(LogicalKeyboardKey.keyH): gated(
        () => controller.setTool(SketchTool.highlighter),
      ),
      const SingleActivator(LogicalKeyboardKey.keyC): gated(
        () => controller.setTool(SketchTool.calligraphy),
      ),
      const SingleActivator(LogicalKeyboardKey.keyD): gated(
        () => controller.setTool(SketchTool.dashed),
      ),
      const SingleActivator(LogicalKeyboardKey.keyF): gated(
        () => controller.setTool(SketchTool.flat),
      ),
      const SingleActivator(LogicalKeyboardKey.keyE): gated(
        () => controller.setTool(SketchTool.eraser),
      ),
      const SingleActivator(LogicalKeyboardKey.keyT): gated(
        () => controller.setTool(SketchTool.text),
      ),
      const SingleActivator(LogicalKeyboardKey.keyV): gated(
        () => controller.setTool(SketchTool.select),
      ),
      const SingleActivator(LogicalKeyboardKey.keyX): gated(() {
        if (controller.canCrop) controller.enterCropMode();
      }),
      const SingleActivator(LogicalKeyboardKey.enter): () {
        if (!isExporting && controller.isCropping) {
          controller.applyCrop();
        }
      },
      const SingleActivator(LogicalKeyboardKey.numpadEnter): () {
        if (!isExporting && controller.isCropping) {
          controller.applyCrop();
        }
      },
      for (var i = 0; i < digitKeys.length; i++)
        SingleActivator(digitKeys[i]): gated(
          () => controller.usePresetColor(SketchPalette.presetColors[i]),
        ),
      const SingleActivator(LogicalKeyboardKey.bracketLeft): gated(
        controller.decreaseWidth,
      ),
      const SingleActivator(LogicalKeyboardKey.bracketRight): gated(
        controller.increaseWidth,
      ),
      const SingleActivator(LogicalKeyboardKey.delete): gated(
        controller.deleteSelection,
      ),
      const SingleActivator(LogicalKeyboardKey.backspace): gated(
        controller.deleteSelection,
      ),
      const SingleActivator(LogicalKeyboardKey.escape): onEscape,
      SingleActivator(LogicalKeyboardKey.enter, control: !isMac, meta: isMac):
          onInsert,
      SingleActivator(
        LogicalKeyboardKey.numpadEnter,
        control: !isMac,
        meta: isMac,
      ): onInsert,
    };
    // CallbackShortcuts must be an ancestor of the focused node so key events
    // bubble up from the editor Focus into the Shortcuts widget.
    return CallbackShortcuts(
      bindings: bindings,
      child: Focus(autofocus: true, child: child),
    );
  }
}
