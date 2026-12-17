import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../l10n/app_localizations.dart';
import '../controllers/sketch_editor_controller.dart';
import '../models/sketch_tool.dart';

class SketchColorBar extends StatelessWidget {
  const SketchColorBar({super.key, required this.controller});

  final SketchEditorController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isErasing = controller.isErasing;
        final usingCustom = controller.usingCustomColor;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < SketchPalette.presetColors.length; i++)
                  _SwatchButton(
                    color: SketchPalette.presetColors[i],
                    selected:
                        !isErasing &&
                        !usingCustom &&
                        controller.color == SketchPalette.presetColors[i],
                    tooltip: '${i + 1}',
                    onTap: () {
                      Haptics.light();
                      controller.usePresetColor(SketchPalette.presetColors[i]);
                    },
                  ),
                _CustomColorButton(
                  customColor: controller.customColor,
                  selected: !isErasing && usingCustom,
                  tooltip: l10n.sketchCustomColor,
                  onTap: () {
                    Haptics.light();
                    controller.onCustomColorTap();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SwatchButton extends StatelessWidget {
  const _SwatchButton({
    required this.color,
    required this.selected,
    required this.tooltip,
    required this.onTap,
  });

  final int color;
  final bool selected;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = Color(color);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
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
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? cs.primary : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: c,
                    border: Border.all(color: cs.outlineVariant, width: 1),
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

class _CustomColorButton extends StatelessWidget {
  const _CustomColorButton({
    required this.customColor,
    required this.selected,
    required this.tooltip,
    required this.onTap,
  });

  final int? customColor;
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
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? cs.primary : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: SweepGradient(colors: SketchPalette.hueColors),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: customColor != null
                          ? Color(customColor!)
                          : cs.surface,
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
