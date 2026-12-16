import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../controllers/sketch_editor_controller.dart';
import '../models/sketch_tool.dart';
import 'sketch_color_picker.dart';

class SketchColorBar extends StatelessWidget {
  const SketchColorBar({super.key, required this.controller});

  final SketchEditorController controller;

  Future<void> _pickCustom(BuildContext context) async {
    final picked = await showSketchColorPicker(
      context,
      initialColor: controller.color,
    );
    if (picked != null) controller.setColor(picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final selected = controller.color;
        final isPreset = SketchPalette.presetColors.contains(selected);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              for (var i = 0; i < SketchPalette.presetColors.length; i++)
                _SwatchButton(
                  color: SketchPalette.presetColors[i],
                  selected: selected == SketchPalette.presetColors[i],
                  tooltip: '${i + 1}',
                  onTap: () {
                    Haptics.light();
                    controller.setColor(SketchPalette.presetColors[i]);
                  },
                ),
              Tooltip(
                message: l10n.sketchCustomColor,
                child: Semantics(
                  button: true,
                  selected: !isPreset,
                  label: l10n.sketchCustomColor,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      Haptics.light();
                      _pickCustom(context);
                    },
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isPreset
                                ? Colors.transparent
                                : Color(selected),
                            border: Border.all(
                              color: !isPreset
                                  ? cs.primary
                                  : cs.outline.withValues(alpha: 0.4),
                              width: !isPreset ? 2 : 1,
                            ),
                          ),
                          child: Icon(
                            isPreset ? Lucide.Palette : Lucide.Check,
                            size: 16,
                            color: isPreset
                                ? cs.onSurface.withValues(alpha: 0.75)
                                : _checkColor(Color(selected)),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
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
            width: 44,
            height: 44,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c,
                  border: Border.all(
                    color: selected ? cs.primary : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: [
                    if (selected)
                      BoxShadow(
                        color: cs.primary.withValues(alpha: 0.25),
                        blurRadius: 4,
                      ),
                  ],
                ),
                child: selected
                    ? Icon(Lucide.Check, size: 15, color: _checkColor(c))
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Color _checkColor(Color background) {
  return ThemeData.estimateBrightnessForColor(background) == Brightness.dark
      ? Colors.white
      : Colors.black;
}
