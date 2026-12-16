import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../controllers/sketch_editor_controller.dart';
import '../models/sketch_tool.dart';

class SketchToolBar extends StatelessWidget {
  const SketchToolBar({super.key, required this.controller});

  final SketchEditorController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final items = <_ToolSpec>[
          _ToolSpec(SketchTool.pen, Lucide.Pencil, l10n.sketchToolPen, 'B'),
          _ToolSpec(
            SketchTool.marker,
            Lucide.Marker,
            l10n.sketchToolMarker,
            'M',
          ),
          _ToolSpec(SketchTool.flat, Lucide.PenTool, l10n.sketchToolFlat, null),
          _ToolSpec(
            SketchTool.calligraphy,
            Lucide.Brush,
            l10n.sketchToolCalligraphy,
            'C',
          ),
          _ToolSpec(
            SketchTool.highlighter,
            Lucide.Highlighter,
            l10n.sketchToolHighlighter,
            'H',
          ),
          _ToolSpec(
            SketchTool.dashed,
            Lucide.SquareDashed,
            l10n.sketchToolDashed,
            'D',
          ),
          _ToolSpec(
            SketchTool.eraser,
            Lucide.Eraser,
            l10n.sketchToolEraser,
            'E',
          ),
          _ToolSpec(SketchTool.text, Lucide.Type, l10n.sketchToolText, 'T'),
          _ToolSpec(
            SketchTool.select,
            Lucide.Lasso,
            l10n.sketchToolSelect,
            'V',
          ),
        ];
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              for (final item in items)
                _SketchToolButton(
                  icon: item.icon,
                  tooltip: item.shortcut == null
                      ? item.label
                      : '${item.label} (${item.shortcut})',
                  selected: controller.tool == item.tool,
                  onTap: () {
                    Haptics.light();
                    controller.setTool(item.tool);
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ToolSpec {
  const _ToolSpec(this.tool, this.icon, this.label, this.shortcut);
  final SketchTool tool;
  final IconData icon;
  final String label;
  final String? shortcut;
}

class _SketchToolButton extends StatefulWidget {
  const _SketchToolButton({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SketchToolButton> createState() => _SketchToolButtonState();
}

class _SketchToolButtonState extends State<_SketchToolButton> {
  bool _pressed = false;
  bool _hovered = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = widget.selected
        ? cs.onPrimary
        : cs.onSurface.withValues(alpha: 0.7);
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        selected: widget.selected,
        label: widget.tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => _setHovered(true),
          onExit: (_) => _setHovered(false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            onTap: widget.onTap,
            child: AnimatedScale(
              scale: _pressed ? 0.96 : 1.0,
              duration: const Duration(milliseconds: 80),
              curve: Curves.easeOut,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: widget.selected
                          ? cs.primary
                          : _hovered
                          ? cs.onSurface.withValues(alpha: 0.08)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(widget.icon, size: 20, color: fg),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
