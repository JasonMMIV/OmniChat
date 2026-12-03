import 'package:flutter/material.dart';

import '../core/models/context_checkpoint.dart';
import '../features/chat/widgets/context_checkpoint_section.dart';
import '../icons/lucide_adapter.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_font_weights.dart';

/// Opens the desktop checkpoint manager.
///
/// The desktop context menu must not reuse the mobile bottom sheet: it is a
/// centered dialog with the same card actions, and it rebuilds live through
/// [listenable] after revoke/restore/delete.
Future<void> showDesktopContextCheckpointsDialog(
  BuildContext context, {
  required Listenable listenable,
  required List<ContextCheckpoint> Function() checkpoints,
  required void Function(ContextCheckpoint checkpoint) onEdit,
  required void Function(ContextCheckpoint checkpoint) onRestoreOriginal,
  required void Function(ContextCheckpoint checkpoint) onRecompress,
  required void Function(ContextCheckpoint checkpoint) onRevoke,
  required void Function(ContextCheckpoint checkpoint) onRestore,
  required void Function(ContextCheckpoint checkpoint) onDelete,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return ListenableBuilder(
        listenable: listenable,
        builder: (context, _) {
          final visible = checkpoints()
              .where((checkpoint) => checkpoint.isManageable)
              .toList(growable: false);
          final l10n = AppLocalizations.of(context)!;
          final cs = Theme.of(context).colorScheme;
          return Dialog(
            insetPadding: const EdgeInsets.all(24),
            backgroundColor: cs.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620, maxHeight: 720),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: cs.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Lucide.Layers,
                            size: 18,
                            color: cs.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            l10n.contextManagementCheckpointsTitle,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: AppFontWeights.semibold,
                              color: cs.onSurface,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          onPressed: () =>
                              Navigator.of(dialogContext).maybePop(),
                          icon: Icon(
                            Lucide.X,
                            size: 18,
                            color: cs.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (visible.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          l10n.contextManagementNoCheckpoints,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: cs.onSurface.withValues(alpha: 0.55),
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: ContextCheckpointSection(
                            checkpoints: visible,
                            showHeader: false,
                            onEditCheckpoint: (checkpoint) => _closeThen(
                              dialogContext,
                              () => onEdit(checkpoint),
                            ),
                            onRestoreOriginalCheckpoint: onRestoreOriginal,
                            onRecompressCheckpoint: (checkpoint) => _closeThen(
                              dialogContext,
                              () => onRecompress(checkpoint),
                            ),
                            onRevokeCheckpoint: onRevoke,
                            onRestoreCheckpoint: onRestore,
                            onDeleteCheckpoint: onDelete,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// Closes the manager before opening a nested dialog (edit/recompress), so the
/// follow-up action and any result snackbar are not hidden behind this route.
void _closeThen(BuildContext context, VoidCallback action) {
  Navigator.of(context).maybePop();
  WidgetsBinding.instance.addPostFrameCallback((_) => action());
}
