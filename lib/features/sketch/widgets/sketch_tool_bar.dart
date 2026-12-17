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
      return Lucide.Brush;
    case SketchTool.highlighter:
      return Lucide.Highlighter;
    case SketchTool.dashed:
      return Lucide.Minus;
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
      return 'F';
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

Widget _buildBrushIcon(SketchTool tool, {required double size, Color? color}) {
  if (tool == SketchTool.dashed) {
    return _DashedLineIcon(size: size, color: color);
  }
  return Icon(_brushIcon(tool), size: size, color: color);
}

class _DashedLineIcon extends StatelessWidget {
  const _DashedLineIcon({required this.size, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolvedColor =
        color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return CustomPaint(
      size: Size.square(size),
      painter: _DashedLineIconPainter(color: resolvedColor),
    );
  }
}

class _DashedLineIconPainter extends CustomPainter {
  const _DashedLineIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.width * 0.1).clamp(1.6, 2.6)
      ..strokeCap = StrokeCap.round;
    const segments = <(double, double)>[
      (0.12, 0.28),
      (0.42, 0.58),
      (0.72, 0.88),
    ];
    for (final (start, end) in segments) {
      canvas.drawLine(
        Offset(size.width * start, y),
        Offset(size.width * end, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLineIconPainter oldDelegate) =>
      oldDelegate.color != color;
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
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 10,
                children: [
                  _SketchWidthMenu(controller: controller, l10n: l10n),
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
                  if (controller.canCrop)
                    _ToolToggleButton(
                      icon: Lucide.Crop,
                      tooltip: _withShortcut(l10n.sketchToolCrop, 'X'),
                      selected: controller.isCropping,
                      onTap: () {
                        Haptics.light();
                        controller.enterCropMode();
                      },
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
          iconBuilder: (color) =>
              _buildBrushIcon(activeBrush, size: 20, color: color),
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
            leadingIcon: _buildBrushIcon(tool, size: 20),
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

String _widthLabel(AppLocalizations l10n, double width) {
  if (width <= 3.5) return l10n.sketchWidthThin;
  if (width <= 7.0) return l10n.sketchWidthMedium;
  return l10n.sketchWidthThick;
}

double _widthDotSize(double width) {
  if (width <= 3.5) return 5.0;
  if (width <= 7.0) return 8.5;
  return 13.0;
}

class _SketchWidthMenu extends StatefulWidget {
  const _SketchWidthMenu({required this.controller, required this.l10n});

  final SketchEditorController controller;
  final AppLocalizations l10n;

  @override
  State<_SketchWidthMenu> createState() => _SketchWidthMenuState();
}

class _SketchWidthMenuState extends State<_SketchWidthMenu> {
  bool _menuOpen = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final currentWidth = widget.controller.width;
    final tooltip = '${widget.l10n.sketchWidth}: ${currentWidth.round()}';
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      onOpen: () {
        if (!_menuOpen && mounted) setState(() => _menuOpen = true);
      },
      onClose: () {
        if (_menuOpen && mounted) setState(() => _menuOpen = false);
      },
      builder: (context, menuController, _) {
        return _WidthMenuTrigger(
          width: currentWidth,
          tooltip: tooltip,
          menuOpen: _menuOpen,
          onTap: () {
            Haptics.light();
            if (menuController.isOpen) {
              menuController.close();
            } else {
              menuController.open();
            }
          },
        );
      },
      menuChildren: [
        for (final w in SketchPalette.widths)
          MenuItemButton(
            leadingIcon: SizedBox(
              width: 20,
              height: 20,
              child: Center(
                child: Container(
                  width: _widthDotSize(w),
                  height: _widthDotSize(w),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: cs.onSurface,
                  ),
                ),
              ),
            ),
            trailingIcon: currentWidth == w
                ? const Icon(Lucide.Check, size: 18)
                : null,
            onPressed: () {
              Haptics.light();
              widget.controller.setWidth(w);
            },
            child: Text('${_widthLabel(widget.l10n, w)} (${w.round()})'),
          ),
      ],
    );
  }
}

class _WidthMenuTrigger extends StatefulWidget {
  const _WidthMenuTrigger({
    required this.width,
    required this.tooltip,
    required this.menuOpen,
    required this.onTap,
  });

  final double width;
  final String tooltip;
  final bool menuOpen;
  final VoidCallback onTap;

  @override
  State<_WidthMenuTrigger> createState() => _WidthMenuTriggerState();
}

class _WidthMenuTriggerState extends State<_WidthMenuTrigger> {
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
    final fg = widget.menuOpen ? cs.onSecondaryContainer : cs.onSurface;
    final bg = widget.menuOpen
        ? cs.secondaryContainer
        : _hovered
        ? cs.onSurface.withValues(alpha: 0.12)
        : cs.onSurface.withValues(alpha: 0.07);
    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        selected: widget.menuOpen,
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
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: bg,
                    border: widget.menuOpen
                        ? null
                        : Border.all(
                            color: cs.onSurface.withValues(alpha: 0.14),
                          ),
                  ),
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: _widthDotSize(widget.width),
                      height: _widthDotSize(widget.width),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: fg,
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
    this.icon,
    this.iconBuilder,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  }) : assert(icon != null || iconBuilder != null);

  final IconData? icon;
  final Widget Function(Color color)? iconBuilder;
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
                    child: widget.iconBuilder != null
                        ? Center(child: widget.iconBuilder!(fg))
                        : Icon(widget.icon, size: 20, color: fg),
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
