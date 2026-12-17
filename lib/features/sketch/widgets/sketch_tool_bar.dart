import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../controllers/sketch_editor_controller.dart';
import '../models/sketch_tool.dart';
import 'sketch_color_bar.dart';

const List<SketchTool> _brushTools = <SketchTool>[
  SketchTool.pen,
  SketchTool.marker,
  SketchTool.flat,
  SketchTool.calligraphy,
  SketchTool.highlighter,
  SketchTool.dashed,
];

IconData _brushIcon(SketchTool tool) {
  switch (tool) {
    case SketchTool.pen:
      return Lucide.Feather;
    case SketchTool.marker:
      return Lucide.Marker;
    case SketchTool.flat:
      return Lucide.PenTool;
    case SketchTool.calligraphy:
      return Lucide.Paintbrush;
    case SketchTool.highlighter:
      return Lucide.Highlighter;
    case SketchTool.dashed:
      return Lucide.SquareDashed;
    case SketchTool.eraser:
    case SketchTool.text:
    case SketchTool.select:
      return Lucide.Feather;
  }
}

String _brushLabel(AppLocalizations l10n, SketchTool tool) {
  switch (tool) {
    case SketchTool.pen:
      return l10n.sketchToolPen;
    case SketchTool.marker:
      return l10n.sketchToolMarker;
    case SketchTool.flat:
      return l10n.sketchToolFlat;
    case SketchTool.calligraphy:
      return l10n.sketchToolCalligraphy;
    case SketchTool.highlighter:
      return l10n.sketchToolHighlighter;
    case SketchTool.dashed:
      return l10n.sketchToolDashed;
    case SketchTool.eraser:
    case SketchTool.text:
    case SketchTool.select:
      return l10n.sketchToolPen;
  }
}

String? _brushShortcut(SketchTool tool) {
  switch (tool) {
    case SketchTool.pen:
      return 'B';
    case SketchTool.marker:
      return 'M';
    case SketchTool.flat:
      return null;
    case SketchTool.calligraphy:
      return 'C';
    case SketchTool.highlighter:
      return 'H';
    case SketchTool.dashed:
      return 'D';
    case SketchTool.eraser:
    case SketchTool.text:
    case SketchTool.select:
      return null;
  }
}

String _withShortcut(String label, String? shortcut) =>
    shortcut == null ? label : '$label ($shortcut)';

class SketchToolBar extends StatelessWidget {
  const SketchToolBar({super.key, required this.controller});

  final SketchEditorController controller;

  void _toggleTool(SketchTool tool) {
    Haptics.light();
    if (controller.tool == tool) {
      controller.useBrush(controller.activeBrush);
    } else {
      controller.setTool(tool);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final l10n = AppLocalizations.of(context)!;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  for (var i = 0; i < SketchPalette.widths.length; i++)
                    Padding(
                      padding: EdgeInsets.only(
                        right: i == SketchPalette.widths.length - 1 ? 0 : 4,
                      ),
                      child: _WidthOption(
                        width: SketchPalette.widths[i],
                        selected: controller.width == SketchPalette.widths[i],
                        tooltip:
                            '${l10n.sketchWidth}: ${SketchPalette.widths[i].round()}',
                        onTap: () {
                          Haptics.light();
                          controller.setWidth(SketchPalette.widths[i]);
                        },
                      ),
                    ),
                  const Spacer(),
                  _SketchBrushMenu(controller: controller, l10n: l10n),
                  _ToolToggleButton(
                    icon: Lucide.Type,
                    tooltip: _withShortcut(l10n.sketchToolText, 'T'),
                    selected: controller.tool == SketchTool.text,
                    onTap: () => _toggleTool(SketchTool.text),
                  ),
                  _ToolToggleButton(
                    icon: Lucide.Lasso,
                    tooltip: _withShortcut(l10n.sketchToolSelect, 'V'),
                    selected: controller.tool == SketchTool.select,
                    onTap: () => _toggleTool(SketchTool.select),
                  ),
                  _ToolToggleButton(
                    icon: Lucide.Eraser,
                    tooltip: _withShortcut(l10n.sketchToolEraser, 'E'),
                    selected: controller.isErasing,
                    onTap: () => _toggleTool(SketchTool.eraser),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SketchColorBar(controller: controller),
            ],
          ),
        );
      },
    );
  }
}

class _SketchBrushMenu extends StatelessWidget {
  const _SketchBrushMenu({required this.controller, required this.l10n});

  final SketchEditorController controller;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final activeBrush = controller.activeBrush;
    final brushActive = controller.tool.isBrush;
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      builder: (context, menuController, _) {
        return _ToolToggleButton(
          icon: _brushIcon(activeBrush),
          tooltip: _withShortcut(
            _brushLabel(l10n, activeBrush),
            _brushShortcut(activeBrush),
          ),
          selected: brushActive,
          onTap: () {
            Haptics.light();
            if (brushActive) {
              if (menuController.isOpen) {
                menuController.close();
              } else {
                menuController.open();
              }
            } else {
              controller.useBrush(activeBrush);
            }
          },
        );
      },
      menuChildren: [
        for (final tool in _brushTools)
          MenuItemButton(
            leadingIcon: Icon(_brushIcon(tool), size: 20),
            trailingIcon: activeBrush == tool
                ? const Icon(Lucide.Check, size: 18)
                : null,
            onPressed: () {
              Haptics.light();
              controller.useBrush(tool);
            },
            child: Text(_brushLabel(l10n, tool)),
          ),
      ],
    );
  }
}

class _WidthOption extends StatelessWidget {
  const _WidthOption({
    required this.width,
    required this.selected,
    required this.tooltip,
    required this.onTap,
  });

  final double width;
  final bool selected;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: SizedBox(
              width: 40,
              height: 40,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? cs.secondaryContainer
                        : Colors.transparent,
                  ),
                  child: Center(
                    child: Container(
                      width: width,
                      height: width,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: selected
                            ? cs.onSecondaryContainer
                            : cs.onSurfaceVariant,
                      ),
                    ),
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

class _ToolToggleButton extends StatefulWidget {
  const _ToolToggleButton({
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
  State<_ToolToggleButton> createState() => _ToolToggleButtonState();
}

class _ToolToggleButtonState extends State<_ToolToggleButton> {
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
    final fg = widget.selected ? cs.onSecondaryContainer : cs.onSurfaceVariant;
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
              scale: _pressed ? 0.94 : 1.0,
              duration: const Duration(milliseconds: 80),
              curve: Curves.easeOut,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.selected
                          ? cs.secondaryContainer
                          : _hovered
                          ? cs.onSurface.withValues(alpha: 0.08)
                          : Colors.transparent,
                      shape: BoxShape.circle,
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
