import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../l10n/app_localizations.dart';
import '../controllers/sketch_editor_controller.dart';
import '../models/sketch_tool.dart';

class SketchWidthBar extends StatelessWidget {
  const SketchWidthBar({super.key, required this.controller});

  final SketchEditorController controller;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final width in SketchPalette.widths)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Tooltip(
                  message: '${l10n.sketchWidth}: ${width.round()}',
                  child: Semantics(
                    button: true,
                    selected: controller.width == width,
                    label: '${l10n.sketchWidth} ${width.round()}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        Haptics.light();
                        controller.setWidth(width);
                      },
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 120),
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: controller.width == width
                                  ? cs.primary.withValues(alpha: 0.12)
                                  : Colors.transparent,
                              border: Border.all(
                                color: controller.width == width
                                    ? cs.primary
                                    : Colors.transparent,
                                width: 1.5,
                              ),
                            ),
                            child: Center(
                              child: Container(
                                width: width + 2,
                                height: width + 2,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: cs.onSurface.withValues(alpha: 0.8),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
