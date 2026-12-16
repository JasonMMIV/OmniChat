import 'package:flutter/material.dart';

import '../../../core/services/sketch/sketch_export_policy.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../utils/platform_utils.dart';
import '../controllers/sketch_editor_controller.dart';

/// Shows the paper / background chooser: bottom sheet on mobile, dialog on
/// desktop.
Future<void> showSketchPaperSheet(
  BuildContext context, {
  required SketchEditorController controller,
  required SketchPaperRatio? activeRatio,
  required ValueChanged<SketchPaperRatio> onSelectRatio,
  required VoidCallback onPickBackground,
  required VoidCallback onRemoveBackground,
}) async {
  Widget buildSheet(BuildContext sheetContext) => SketchPaperSheet(
    controller: controller,
    activeRatio: activeRatio,
    onSelectRatio: onSelectRatio,
    onPickBackground: onPickBackground,
    onRemoveBackground: onRemoveBackground,
  );

  if (PlatformUtils.isDesktopTarget) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: buildSheet(ctx),
        ),
      ),
    );
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(top: false, child: buildSheet(ctx)),
  );
}

class SketchPaperSheet extends StatelessWidget {
  const SketchPaperSheet({
    super.key,
    required this.controller,
    required this.activeRatio,
    required this.onSelectRatio,
    required this.onPickBackground,
    required this.onRemoveBackground,
  });

  final SketchEditorController controller;
  final SketchPaperRatio? activeRatio;
  final ValueChanged<SketchPaperRatio> onSelectRatio;
  final VoidCallback onPickBackground;
  final VoidCallback onRemoveBackground;

  Future<void> _closeThen(BuildContext context, VoidCallback action) async {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      await nav.maybePop();
    }
    action();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final hasBackground = controller.paper.hasBackground;
    final ratioItems = <(SketchPaperRatio, String)>[
      (SketchPaperRatio.square, l10n.sketchPaperSquare),
      (SketchPaperRatio.landscape4x3, l10n.sketchPaper4x3),
      (SketchPaperRatio.portrait3x4, l10n.sketchPaper3x4),
      (SketchPaperRatio.wide16x9, l10n.sketchPaper16x9),
      (SketchPaperRatio.tall9x16, l10n.sketchPaper9x16),
      (SketchPaperRatio.fitScreen, l10n.sketchPaperFit),
    ];
    return Material(
      color: cs.surface,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!hasBackground) ...[
              Text(
                l10n.sketchPaper,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              for (final (ratio, label) in ratioItems)
                ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(
                    ratio == SketchPaperRatio.fitScreen
                        ? Lucide.Maximize2
                        : Lucide.Ratio,
                    size: 20,
                  ),
                  title: Text(label),
                  trailing: activeRatio == ratio
                      ? Icon(Lucide.Check, size: 18, color: cs.primary)
                      : null,
                  onTap: () => _closeThen(context, () => onSelectRatio(ratio)),
                ),
              const Divider(height: 20),
            ],
            Text(
              l10n.sketchBackground,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Lucide.ImagePlus, size: 20),
              title: Text(l10n.sketchBackgroundPick),
              onTap: () => _closeThen(context, onPickBackground),
            ),
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(
                Lucide.ImageOff,
                size: 20,
                color: hasBackground
                    ? cs.onSurface
                    : cs.onSurface.withValues(alpha: 0.38),
              ),
              title: Text(
                l10n.sketchBackgroundRemove,
                style: TextStyle(
                  color: hasBackground
                      ? cs.onSurface
                      : cs.onSurface.withValues(alpha: 0.38),
                ),
              ),
              onTap: hasBackground
                  ? () => _closeThen(context, onRemoveBackground)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
