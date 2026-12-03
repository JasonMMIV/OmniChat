import 'package:flutter/material.dart';

import '../../../core/models/context_checkpoint.dart';
import '../../../l10n/app_localizations.dart';
import '../../../theme/app_font_weights.dart';
import 'context_checkpoint_card.dart';

/// Shared list of editable/revocable manual compression checkpoints.
///
/// The mobile management sheet and the desktop management dialog use the same
/// card actions; only the surrounding container differs. Returning an empty box
/// when there is nothing to manage keeps an empty section from appearing in
/// either surface.
class ContextCheckpointSection extends StatelessWidget {
  const ContextCheckpointSection({
    super.key,
    required this.checkpoints,
    this.showHeader = true,
    this.onEditCheckpoint,
    this.onRestoreOriginalCheckpoint,
    this.onRecompressCheckpoint,
    this.onRevokeCheckpoint,
    this.onRestoreCheckpoint,
    this.onDeleteCheckpoint,
  });

  final List<ContextCheckpoint> checkpoints;
  final bool showHeader;
  final void Function(ContextCheckpoint checkpoint)? onEditCheckpoint;
  final void Function(ContextCheckpoint checkpoint)?
  onRestoreOriginalCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRecompressCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRevokeCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onRestoreCheckpoint;
  final void Function(ContextCheckpoint checkpoint)? onDeleteCheckpoint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final ordered = List<ContextCheckpoint>.of(checkpoints)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final active = ordered.where((c) => c.isActive).toList(growable: false);
    final revoked = ordered
        .where((c) => !c.isActive && c.isManageable)
        .toList(growable: false);
    final visible = <ContextCheckpoint>[...active, ...revoked];
    if (visible.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeader)
          Padding(
            padding: const EdgeInsets.only(bottom: 2, top: 2),
            child: Text(
              l10n.contextManagementCheckpointsTitle,
              style: TextStyle(
                fontSize: 11.5,
                letterSpacing: 0.2,
                fontWeight: AppFontWeights.semibold,
                color: cs.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ),
        for (final checkpoint in visible)
          ContextCheckpointCard(
            checkpoint: checkpoint,
            active: checkpoint.isActive,
            sourceDeleted: false,
            summaryTooLarge:
                checkpoint.sourceTokens > 0 &&
                checkpoint.summaryTokens >=
                    (checkpoint.sourceTokens * 0.5).round(),
            onEdit: onEditCheckpoint == null
                ? null
                : () => onEditCheckpoint!(checkpoint),
            onRestoreOriginal: onRestoreOriginalCheckpoint == null
                ? null
                : () => onRestoreOriginalCheckpoint!(checkpoint),
            onRecompress: onRecompressCheckpoint == null || !checkpoint.isActive
                ? null
                : () => onRecompressCheckpoint!(checkpoint),
            onRevoke: onRevokeCheckpoint == null || !checkpoint.isActive
                ? null
                : () => onRevokeCheckpoint!(checkpoint),
            onRestore: onRestoreCheckpoint == null || checkpoint.isActive
                ? null
                : () => onRestoreCheckpoint!(checkpoint),
            onDelete: onDeleteCheckpoint == null || checkpoint.isActive
                ? null
                : () => onDeleteCheckpoint!(checkpoint),
          ),
        const SizedBox(height: 4),
      ],
    );
  }
}
