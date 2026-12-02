import 'package:flutter/material.dart';

import '../../../core/models/chat_message.dart';
import '../../../core/models/context_checkpoint.dart';
import '../../../core/models/conversation.dart';
import '../../../core/services/chat/compression/compression_prompts.dart';
import '../../../core/services/chat/compression/turn_range_planner.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../theme/app_font_weights.dart';

class CompressContextRequest {
  const CompressContextRequest({
    required this.keepTurns,
    required this.templateId,
    required this.applyToNewChat,
    this.focus,
    this.recompressTarget,
  });

  final int keepTurns;
  final String templateId;
  final bool applyToNewChat;
  final String? focus;
  final ContextCheckpoint? recompressTarget;
}

/// Turn-based manual compression dialog (docs/manual_compression_plan.md M3).
///
/// The dialog only previews; the actual job is started by
/// `HomePageController.startCompression` so it can run in the background.
class CompressContextDialog extends StatefulWidget {
  const CompressContextDialog({
    super.key,
    required this.messages,
    required this.versionSelections,
    required this.conversation,
    required this.checkpoints,
    required this.windowTokens,
    required this.estimateMessageTokens,
    required this.hasToolEvents,
    required this.readEvents,
    required this.isPendingTool,
    this.initialKeepTurns,
    this.initialTemplateId,
    this.initialApplyToNewChat = false,
    this.modelLabel,
    this.modelDiffers = false,
    this.recompressTarget,
  });

  final List<ChatMessage> messages;
  final Map<String, int> versionSelections;
  final Conversation conversation;
  final List<ContextCheckpoint> checkpoints;
  final int windowTokens;
  final int Function(ChatMessage message) estimateMessageTokens;
  final bool Function(ChatMessage message) hasToolEvents;
  final List<Map<String, dynamic>> Function(String messageId) readEvents;
  final bool Function(Map<String, dynamic> event) isPendingTool;
  final int? initialKeepTurns;
  final String? initialTemplateId;
  final bool initialApplyToNewChat;
  final String? modelLabel;
  final bool modelDiffers;
  final ContextCheckpoint? recompressTarget;

  @override
  State<CompressContextDialog> createState() => _CompressContextDialogState();
}

class _CompressContextDialogState extends State<CompressContextDialog> {
  late final TextEditingController _focusController;
  late final TextEditingController _customTurnsController;
  int? _selectedTurns;
  bool _customTurns = false;
  late String _templateId;
  late bool _advancedOpen;
  late bool _applyToNewChat;
  String? _planError;
  CompressionPlan? _plan;

  static const List<int> _quickTurns = <int>[0, 2, 4, 8];

  @override
  void initState() {
    super.initState();
    _focusController = TextEditingController();
    _customTurnsController = TextEditingController();
    _advancedOpen = false;
    _applyToNewChat =
        widget.initialApplyToNewChat && widget.recompressTarget == null;

    final defaultPlan = _computePlan(widget.initialKeepTurns ?? 2);
    final recommended = recommendedCompressionTemplate(
      rangeHasToolEvents: defaultPlan?.rangeHasToolEvents ?? false,
    );
    _templateId = widget.initialTemplateId ?? recommended;
    if (!kCompressionTemplateIds.contains(_templateId)) {
      _templateId = recommended;
    }

    final incoming = widget.initialKeepTurns;
    if (incoming == null) {
      _selectedTurns = recommended == kCompressionTemplateCodeAgent ? 4 : 2;
    } else if (_quickTurns.contains(incoming)) {
      _selectedTurns = incoming;
    } else {
      _selectedTurns = incoming;
      _customTurns = true;
      _customTurnsController.text = '$incoming';
    }
    _refreshPlan();
  }

  @override
  void dispose() {
    _focusController.dispose();
    _customTurnsController.dispose();
    super.dispose();
  }

  int get _keepTurns {
    if (_customTurns) {
      return int.tryParse(_customTurnsController.text.trim()) ?? 0;
    }
    return _selectedTurns ?? 2;
  }

  CompressionPlan? _computePlan(int keepTurns) {
    final result = TurnRangePlanner.plan(
      rawMessages: widget.messages,
      versionSelections: widget.versionSelections,
      conversation: widget.conversation,
      checkpoints: widget.checkpoints,
      keepTurns: keepTurns,
      windowTokens: widget.windowTokens,
      estimateMessageTokens: widget.estimateMessageTokens,
      hasToolEvents: widget.hasToolEvents,
      isPendingTool: widget.isPendingTool,
      readEvents: widget.readEvents,
      recompressTarget: widget.recompressTarget,
    );
    _planError = result.error;
    return result.plan;
  }

  void _refreshPlan() {
    setState(() {
      _plan = _computePlan(_keepTurns);
    });
  }

  void _selectTurns(int turns) {
    _selectedTurns = turns;
    _customTurns = false;
    _refreshPlan();
  }

  void _submit() {
    final plan = _plan;
    if (plan == null || _keepTurns < 0) return;
    Navigator.of(context).pop(
      CompressContextRequest(
        keepTurns: _keepTurns,
        templateId: _templateId,
        applyToNewChat: _applyToNewChat,
        focus: _focusController.text.trim().isEmpty
            ? null
            : _focusController.text.trim(),
        recompressTarget: widget.recompressTarget,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final panel = isDark ? const Color(0xFF1C1C1E) : cs.surface;
    final plan = _plan;
    final disabled = plan == null;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540),
        child: Material(
          color: panel,
          borderRadius: BorderRadius.circular(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.88,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Header(
                  recompressTarget: widget.recompressTarget,
                  onClose: () => Navigator.of(context).maybePop(),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.recompressTarget != null)
                          _RecompressNotice(
                            checkpoint: widget.recompressTarget!,
                          )
                        else ...[
                          _SectionLabel(l10n.compressContextKeepTurnsTitle),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _TurnChip(
                                label: l10n.compressContextAllTurns,
                                selected: !_customTurns && _keepTurns == 0,
                                onTap: () => _selectTurns(0),
                              ),
                              for (final turns in const <int>[2, 4, 8])
                                _TurnChip(
                                  label: l10n.compressContextKeepTurnsOption(
                                    turns,
                                  ),
                                  selected:
                                      !_customTurns && _keepTurns == turns,
                                  onTap: () => _selectTurns(turns),
                                ),
                              _TurnChip(
                                label: l10n.compressContextCustomTurns,
                                selected: _customTurns,
                                onTap: () {
                                  setState(() {
                                    _customTurns = true;
                                    if (_customTurnsController.text.isEmpty) {
                                      _customTurnsController.text =
                                          '${(_selectedTurns ?? 2) < 0 ? 2 : (_selectedTurns ?? 2)}';
                                    }
                                  });
                                  _refreshPlan();
                                },
                              ),
                            ],
                          ),
                          if (_customTurns) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: 150,
                              child: TextField(
                                controller: _customTurnsController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText:
                                      l10n.compressContextCustomTurnsLabel,
                                  isDense: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                onChanged: (_) => _refreshPlan(),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          _PreviewLine(plan: plan, errorKey: _planError),
                          if (plan?.adjustedByTokenCap == true) ...[
                            const SizedBox(height: 6),
                            Text(
                              l10n.compressContextCapAdjusted(
                                plan!.effectiveKeepTurns,
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.tertiary,
                                fontWeight: AppFontWeights.medium,
                              ),
                            ),
                          ],
                          if (_planError == 'pending_tools') ...[
                            const SizedBox(height: 6),
                            Text(
                              l10n.compressContextPendingTools,
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.error,
                                fontWeight: AppFontWeights.medium,
                              ),
                            ),
                          ],
                        ],
                        const SizedBox(height: 18),
                        _SectionLabel(l10n.compressContextTemplateTitle),
                        Row(
                          children: [
                            Expanded(
                              child: _TemplateButton(
                                label: l10n.compressContextTemplateGeneral,
                                selected:
                                    _templateId == kCompressionTemplateGeneral,
                                onTap: () => setState(
                                  () =>
                                      _templateId = kCompressionTemplateGeneral,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _TemplateButton(
                                label: l10n.compressContextTemplateCodeAgent,
                                selected:
                                    _templateId ==
                                    kCompressionTemplateCodeAgent,
                                onTap: () => setState(
                                  () => _templateId =
                                      kCompressionTemplateCodeAgent,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        _SectionLabel(l10n.compressContextFocusLabel),
                        TextField(
                          controller: _focusController,
                          minLines: 2,
                          maxLines: 4,
                          decoration: InputDecoration(
                            hintText: l10n.compressContextFocusHint,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _ModelRow(
                          label: l10n.compressContextModelLabel,
                          modelLabel:
                              widget.modelLabel ??
                              l10n.compressContextModelFollow,
                          warning: widget.modelDiffers
                              ? l10n.compressContextModelDifferent
                              : null,
                        ),
                        const SizedBox(height: 8),
                        _AdvancedSection(
                          open: _advancedOpen,
                          onToggle: () =>
                              setState(() => _advancedOpen = !_advancedOpen),
                          child: widget.recompressTarget != null
                              ? const SizedBox.shrink()
                              : _ApplyToNewChatRow(
                                  value: _applyToNewChat,
                                  onChanged: (value) =>
                                      setState(() => _applyToNewChat = value),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: _DialogButton(
                          label: l10n.homePageCancel,
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DialogButton(
                          label: l10n.compressContextStartButton,
                          primary: true,
                          onTap: disabled ? null : _submit,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onClose, this.recompressTarget});

  final VoidCallback onClose;
  final ContextCheckpoint? recompressTarget;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Lucide.package2, size: 20, color: cs.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.compressContextOptionsTitle,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: AppFontWeights.emphasis,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.compressContextOptionsDesc,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: cs.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onClose,
            icon: Icon(Lucide.X, size: 18),
            color: cs.onSurface.withValues(alpha: 0.6),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          letterSpacing: 0.2,
          fontWeight: AppFontWeights.semibold,
          color: cs.onSurface.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

class _TurnChip extends StatelessWidget {
  const _TurnChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.14)
              : cs.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? cs.primary.withValues(alpha: 0.65)
                : cs.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: selected
                ? AppFontWeights.semibold
                : AppFontWeights.medium,
            color: selected ? cs.primary : cs.onSurface.withValues(alpha: 0.78),
          ),
        ),
      ),
    );
  }
}

class _TemplateButton extends StatelessWidget {
  const _TemplateButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected
              ? cs.primary.withValues(alpha: 0.12)
              : cs.onSurface.withValues(alpha: 0.04),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? cs.primary.withValues(alpha: 0.6)
                : cs.outlineVariant.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? Lucide.Check : Lucide.ListTree,
              size: 15,
              color: selected
                  ? cs.primary
                  : cs.onSurface.withValues(alpha: 0.55),
            ),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected
                      ? AppFontWeights.semibold
                      : AppFontWeights.medium,
                  color: selected
                      ? cs.primary
                      : cs.onSurface.withValues(alpha: 0.78),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewLine extends StatelessWidget {
  const _PreviewLine({required this.plan, required this.errorKey});

  final CompressionPlan? plan;
  final String? errorKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    if (plan == null) {
      return Text(
        _errorText(l10n, errorKey),
        style: TextStyle(
          fontSize: 12.5,
          color: cs.error,
          fontWeight: AppFontWeights.medium,
        ),
      );
    }
    final sourceTurns = plan!.sourceMessages
        .where((m) => m.role == 'user')
        .length;
    final keep = plan!.effectiveKeepTurns;
    final text = keep <= 0
        ? l10n.compressContextPreviewNoKeep(sourceTurns, _k(plan!.sourceTokens))
        : l10n.compressContextPreview(
            sourceTurns,
            _k(plan!.sourceTokens),
            keep,
          );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(Lucide.Cut, size: 15, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.35,
                color: cs.onSurface.withValues(alpha: 0.8),
                fontWeight: AppFontWeights.medium,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _errorText(AppLocalizations l10n, String? key) => switch (key) {
    'pending_tools' => l10n.compressContextPendingTools,
    'no_range' => l10n.compressContextNoRange,
    'no_turns' => l10n.compressContextNoRange,
    'anchor_missing' => l10n.compressContextRangeChanged,
    _ => l10n.compressContextNoMessages,
  };
}

class _RecompressNotice extends StatelessWidget {
  const _RecompressNotice({required this.checkpoint});

  final ContextCheckpoint checkpoint;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.tertiary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.tertiary.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Lucide.RefreshCw, size: 17, color: cs.tertiary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.compressContextRecompressTitle,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: AppFontWeights.semibold,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  l10n.compressContextRecompressDesc,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: cs.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelRow extends StatelessWidget {
  const _ModelRow({
    required this.label,
    required this.modelLabel,
    this.warning,
  });

  final String label;
  final String modelLabel;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.onSurface.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Lucide.Brain,
                size: 15,
                color: cs.onSurface.withValues(alpha: 0.55),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: AppFontWeights.medium,
                  color: cs.onSurface.withValues(alpha: 0.55),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  modelLabel,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: AppFontWeights.semibold,
                    color: cs.onSurface.withValues(alpha: 0.82),
                  ),
                ),
              ),
            ],
          ),
          if (warning != null) ...[
            const SizedBox(height: 6),
            Text(
              warning!,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: cs.tertiary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AdvancedSection extends StatelessWidget {
  const _AdvancedSection({
    required this.open,
    required this.onToggle,
    required this.child,
  });

  final bool open;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GestureDetector(
          onTap: onToggle,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Icon(
                  open ? Lucide.ChevronDown : Lucide.ChevronRight,
                  size: 15,
                  color: cs.onSurface.withValues(alpha: 0.55),
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.compressContextAdvanced,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: AppFontWeights.semibold,
                    color: cs.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox(width: double.infinity),
          secondChild: child,
          crossFadeState: open
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 180),
          sizeCurve: Curves.easeOutCubic,
        ),
      ],
    );
  }
}

class _ApplyToNewChatRow extends StatelessWidget {
  const _ApplyToNewChatRow({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.onSurface.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.compressContextApplyToNewChat,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: AppFontWeights.semibold,
                    color: cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.compressContextApplyToNewChatDesc,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.35,
                    color: cs.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _DialogButton extends StatelessWidget {
  const _DialogButton({
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: primary
              ? (enabled ? cs.primary : cs.primary.withValues(alpha: 0.4))
              : cs.onSurface.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: AppFontWeights.semibold,
            color: primary
                ? cs.onPrimary
                : cs.onSurface.withValues(alpha: enabled ? 0.85 : 0.4),
          ),
        ),
      ),
    );
  }
}

String _k(int tokens) {
  if (tokens >= 1000000) return '${(tokens / 1000000).toStringAsFixed(1)}M';
  if (tokens >= 1000) return '${(tokens / 1000).toStringAsFixed(1)}k';
  return '$tokens';
}
