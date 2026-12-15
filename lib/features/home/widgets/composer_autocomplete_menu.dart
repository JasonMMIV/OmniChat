import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/models/skill.dart';
import '../../../core/services/agent/subagent_profiles.dart';
import '../../../core/services/chat/conversation_mentions.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/subagent_profile_icon.dart';
import '../utils/composer_autocomplete.dart';

/// Floating autocomplete panel rendered directly above `ChatInputBar` when `/`
/// (Skills) or `@` (Subagents, with a Conversations entry) is typed.
///
/// Visual style is adopted directly from `skills_popover.dart` (desktop glass
/// panel & single-line rows) and `skills_sheet.dart` (mobile 2-line row
/// anatomy), wrapped in [TextFieldTapRegion] so interacting with the menu never
/// steals focus from the composer or dismisses the soft keyboard.
class ComposerAutocompleteMenu extends StatefulWidget {
  const ComposerAutocompleteMenu({
    super.key,
    required this.kind,
    required this.query,
    required this.skills,
    required this.subagents,
    required this.conversations,
    required this.selectedIndex,
    required this.isMobileLayout,
    required this.maxHeight,
    required this.onHoverIndex,
    required this.onSelectSkill,
    required this.onSelectSubagent,
    required this.onSelectConversation,
    required this.showConversationsEntry,
    required this.onSelectConversationsEntry,
  });

  final ComposerAutocompleteKind kind;
  final String query;
  final List<SkillDefinition> skills;
  final List<SubagentProfile> subagents;
  final List<ConversationMentionInfo> conversations;
  final int selectedIndex;
  final bool isMobileLayout;
  final double maxHeight;
  final ValueChanged<int> onHoverIndex;
  final ValueChanged<SkillDefinition> onSelectSkill;
  final ValueChanged<SubagentProfile> onSelectSubagent;
  final ValueChanged<ConversationMentionInfo> onSelectConversation;

  /// Whether the `@` menu renders the Conversations entry above its profiles.
  final bool showConversationsEntry;
  final VoidCallback onSelectConversationsEntry;

  @override
  State<ComposerAutocompleteMenu> createState() =>
      _ComposerAutocompleteMenuState();
}

class _ComposerAutocompleteMenuState extends State<ComposerAutocompleteMenu> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _itemKeys = <int, GlobalKey>{};

  int get _resultCount => switch (widget.kind) {
    ComposerAutocompleteKind.skill => widget.skills.length,
    ComposerAutocompleteKind.subagent => widget.subagents.length,
    ComposerAutocompleteKind.conversation => widget.conversations.length,
  };

  int get _entryCount {
    final showsEntry =
        widget.kind == ComposerAutocompleteKind.subagent &&
        widget.showConversationsEntry;
    return showsEntry ? 1 : 0;
  }

  int get _itemCount => _entryCount + _resultCount;

  GlobalKey _keyForIndex(int index) =>
      _itemKeys.putIfAbsent(index, GlobalKey.new);

  @override
  void didUpdateWidget(covariant ComposerAutocompleteMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_itemCount == 0) {
      _itemKeys.clear();
      return;
    }
    final selectionChanged =
        oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.kind != widget.kind;
    if (selectionChanged) {
      final movingUp =
          oldWidget.kind == widget.kind &&
          widget.selectedIndex < oldWidget.selectedIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final ctx = _itemKeys[widget.selectedIndex]?.currentContext;
        if (ctx == null) return;
        Scrollable.ensureVisible(
          ctx,
          alignmentPolicy: movingUp
              ? ScrollPositionAlignmentPolicy.keepVisibleAtStart
              : ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          duration: const Duration(milliseconds: 80),
        );
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final count = _itemCount;

    return TextFieldTapRegion(
      key: const ValueKey('composer-autocomplete-menu'),
      child: _GlassPanel(
        isMobileLayout: widget.isMobileLayout,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: widget.maxHeight),
          child: SingleChildScrollView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: count == 0
                  ? _EmptyState(
                      text: switch (widget.kind) {
                        ComposerAutocompleteKind.skill =>
                          l10n.composerAutocompleteNoSkills,
                        ComposerAutocompleteKind.subagent =>
                          l10n.composerAutocompleteNoSubagents,
                        ComposerAutocompleteKind.conversation =>
                          l10n.composerAutocompleteNoConversations,
                      },
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < count; i++)
                          Padding(
                            key: _keyForIndex(i),
                            padding: const EdgeInsets.only(bottom: 1),
                            child: i < _entryCount
                                ? _ConversationsEntryRow(
                                    query: widget.query,
                                    selected: i == widget.selectedIndex,
                                    isMobileLayout: widget.isMobileLayout,
                                    onHover: () => widget.onHoverIndex(i),
                                    onTap: widget.onSelectConversationsEntry,
                                  )
                                : switch (widget.kind) {
                                    ComposerAutocompleteKind.skill =>
                                      _SkillItemRow(
                                        skill: widget.skills[i - _entryCount],
                                        query: widget.query,
                                        selected: i == widget.selectedIndex,
                                        isMobileLayout: widget.isMobileLayout,
                                        onHover: () => widget.onHoverIndex(i),
                                        onTap: () => widget.onSelectSkill(
                                          widget.skills[i - _entryCount],
                                        ),
                                      ),
                                    ComposerAutocompleteKind.subagent =>
                                      _SubagentItemRow(
                                        profile:
                                            widget.subagents[i - _entryCount],
                                        query: widget.query,
                                        selected: i == widget.selectedIndex,
                                        isMobileLayout: widget.isMobileLayout,
                                        onHover: () => widget.onHoverIndex(i),
                                        onTap: () => widget.onSelectSubagent(
                                          widget.subagents[i - _entryCount],
                                        ),
                                      ),
                                    ComposerAutocompleteKind.conversation =>
                                      _ConversationItemRow(
                                        conversation: widget
                                            .conversations[i - _entryCount],
                                        query: widget.query,
                                        selected: i == widget.selectedIndex,
                                        isMobileLayout: widget.isMobileLayout,
                                        onHover: () => widget.onHoverIndex(i),
                                        onTap: () =>
                                            widget.onSelectConversation(
                                              widget.conversations[i -
                                                  _entryCount],
                                            ),
                                      ),
                                  },
                          ),
                      ],
                    ),
          ),
        ),
      ),
    );
  }
}

class _GlassPanel extends StatelessWidget {
  const _GlassPanel({required this.isMobileLayout, required this.child});

  final bool isMobileLayout;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final bgColor = isMobileLayout
        ? cs.surface.withValues(alpha: isDark ? 0.92 : 0.96)
        : (isDark ? Colors.black : Colors.white).withValues(
            alpha: isDark ? 0.28 : 0.56,
          );
    const borderRadius = BorderRadius.all(Radius.circular(14));
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.10)
        : cs.outline.withValues(alpha: 0.18);
    final shadowColor = Colors.black.withValues(alpha: isDark ? 0.28 : 0.08);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 16,
            offset: Offset.zero,
            blurStyle: BlurStyle.outer,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: borderRadius,
              border: Border.all(color: borderColor, width: 0.8),
            ),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('composer-autocomplete-empty'),
      padding: const EdgeInsets.all(10),
      child: Center(
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: cs.onSurface.withValues(alpha: 0.65),
            decoration: TextDecoration.none,
          ),
        ),
      ),
    );
  }
}

class _SkillItemRow extends StatelessWidget {
  const _SkillItemRow({
    required this.skill,
    required this.query,
    required this.selected,
    required this.isMobileLayout,
    required this.onHover,
    required this.onTap,
  });

  final SkillDefinition skill;
  final String query;
  final bool selected;
  final bool isMobileLayout;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final scopeLabel = skill.scope == SkillScope.project
        ? l10n.skillScopeProject
        : l10n.skillScopeGlobal;

    return _InteractiveRowShell(
      rowKey: ValueKey('composer-autocomplete-skill-${skill.name}'),
      selected: selected,
      isMobileLayout: isMobileLayout,
      onHover: onHover,
      onTap: onTap,
      child: isMobileLayout
          ? Row(
              children: [
                Icon(Lucide.WandSparkles, size: 18, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _HighlightedText(
                        text: skill.name,
                        query: query,
                        baseStyle: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: cs.onSurface,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      if (skill.description.isNotEmpty)
                        _HighlightedText(
                          text: skill.description,
                          query: query,
                          baseStyle: TextStyle(
                            fontSize: 12,
                            color: cs.onSurface.withValues(alpha: 0.7),
                            decoration: TextDecoration.none,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _ScopePill(label: scopeLabel, isMobile: true),
              ],
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final maxNameWidth = (constraints.maxWidth * 0.55).clamp(
                  80.0,
                  320.0,
                );
                return Row(
                  children: [
                    Icon(
                      Lucide.WandSparkles,
                      size: 16,
                      color: cs.primary.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxNameWidth),
                      child: _HighlightedText(
                        text: skill.name,
                        query: query,
                        baseStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: cs.onSurface,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HighlightedText(
                        text: skill.description,
                        query: query,
                        textAlign: TextAlign.right,
                        baseStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: cs.onSurface.withValues(alpha: 0.7),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ScopePill(label: scopeLabel, isMobile: false),
                  ],
                );
              },
            ),
    );
  }
}

class _SubagentItemRow extends StatelessWidget {
  const _SubagentItemRow({
    required this.profile,
    required this.query,
    required this.selected,
    required this.isMobileLayout,
    required this.onHover,
    required this.onTap,
  });

  final SubagentProfile profile;
  final String query;
  final bool selected;
  final bool isMobileLayout;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final pills = <String>[
      if (!profile.builtIn) l10n.subagentProfileCustom,
      if (profile.readOnly) l10n.subagentProfileReadOnly,
    ];

    return _InteractiveRowShell(
      rowKey: ValueKey('composer-autocomplete-subagent-${profile.id}'),
      selected: selected,
      isMobileLayout: isMobileLayout,
      onHover: onHover,
      onTap: onTap,
      child: isMobileLayout
          ? Row(
              children: [
                SubagentProfileIcon(
                  profile: profile,
                  size: 18,
                  color: cs.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            flex: 3,
                            child: _HighlightedText(
                              text: profile.name,
                              query: query,
                              baseStyle: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: cs.onSurface,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            flex: 2,
                            child: _HighlightedText(
                              text: '@${profile.id}',
                              query: query,
                              baseStyle: TextStyle(
                                fontSize: 12,
                                color: cs.onSurface.withValues(alpha: 0.5),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (profile.description.isNotEmpty)
                        _HighlightedText(
                          text: profile.description,
                          query: query,
                          baseStyle: TextStyle(
                            fontSize: 12,
                            color: cs.onSurface.withValues(alpha: 0.7),
                            decoration: TextDecoration.none,
                          ),
                        ),
                    ],
                  ),
                ),
                if (pills.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  _PillGroup(labels: pills, isMobile: true),
                ],
              ],
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final maxIdentityWidth = (constraints.maxWidth * 0.50).clamp(
                  80.0,
                  300.0,
                );
                return Row(
                  children: [
                    SubagentProfileIcon(
                      profile: profile,
                      size: 16,
                      color: cs.primary.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxIdentityWidth),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            flex: 3,
                            child: _HighlightedText(
                              text: profile.name,
                              query: query,
                              baseStyle: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w400,
                                color: cs.onSurface,
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            flex: 2,
                            child: _HighlightedText(
                              text: '@${profile.id}',
                              query: query,
                              baseStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: cs.onSurface.withValues(alpha: 0.5),
                                decoration: TextDecoration.none,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HighlightedText(
                        text: profile.description,
                        query: query,
                        textAlign: TextAlign.right,
                        baseStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: cs.onSurface.withValues(alpha: 0.7),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    if (pills.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      _PillGroup(labels: pills, isMobile: false),
                    ],
                  ],
                );
              },
            ),
    );
  }
}

class _ConversationItemRow extends StatelessWidget {
  const _ConversationItemRow({
    required this.conversation,
    required this.query,
    required this.selected,
    required this.isMobileLayout,
    required this.onHover,
    required this.onTap,
  });

  final ConversationMentionInfo conversation;
  final String query;
  final bool selected;
  final bool isMobileLayout;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final title = conversation.label;
    final subtitle = <String>[
      if (conversation.assistantName.isNotEmpty) conversation.assistantName,
      if (conversation.updatedAt != null)
        _conversationMenuDate(conversation.updatedAt!),
    ].join(' · ');

    return _InteractiveRowShell(
      rowKey: ValueKey('composer-autocomplete-conversation-${conversation.id}'),
      selected: selected,
      isMobileLayout: isMobileLayout,
      onHover: onHover,
      onTap: onTap,
      child: isMobileLayout
          ? Row(
              children: [
                Icon(Lucide.MessageSquare, size: 18, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _HighlightedText(
                        text: title,
                        query: query,
                        baseStyle: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: cs.onSurface,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: cs.onSurface.withValues(alpha: 0.7),
                            decoration: TextDecoration.none,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final maxTitleWidth = (constraints.maxWidth * 0.6).clamp(
                  80.0,
                  360.0,
                );
                return Row(
                  children: [
                    Icon(
                      Lucide.MessageSquare,
                      size: 16,
                      color: cs.primary.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxTitleWidth),
                      child: _HighlightedText(
                        text: title,
                        query: query,
                        baseStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: cs.onSurface,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HighlightedText(
                        text: subtitle,
                        query: query,
                        textAlign: TextAlign.right,
                        baseStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: cs.onSurface.withValues(alpha: 0.7),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

/// Anybuff-style pivot row: opens the conversation reference menu instead of
/// inserting text into the composer.
class _ConversationsEntryRow extends StatelessWidget {
  const _ConversationsEntryRow({
    required this.query,
    required this.selected,
    required this.isMobileLayout,
    required this.onHover,
    required this.onTap,
  });

  final String query;
  final bool selected;
  final bool isMobileLayout;
  final VoidCallback onHover;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final title = l10n.composerAutocompleteConversations;
    final subtitle = l10n.composerAutocompleteConversationsHint;

    return _InteractiveRowShell(
      rowKey: const ValueKey('composer-autocomplete-conversations-entry'),
      selected: selected,
      isMobileLayout: isMobileLayout,
      onHover: onHover,
      onTap: onTap,
      child: isMobileLayout
          ? Row(
              children: [
                Icon(Lucide.MessageSquare, size: 18, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _HighlightedText(
                        text: title,
                        query: query,
                        baseStyle: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: cs.onSurface,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurface.withValues(alpha: 0.7),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Lucide.ChevronRight,
                  size: 16,
                  color: cs.onSurface.withValues(alpha: 0.4),
                ),
              ],
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final maxTitleWidth = (constraints.maxWidth * 0.4).clamp(
                  80.0,
                  240.0,
                );
                return Row(
                  children: [
                    Icon(
                      Lucide.MessageSquare,
                      size: 16,
                      color: cs.primary.withValues(alpha: 0.8),
                    ),
                    const SizedBox(width: 8),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxTitleWidth),
                      child: _HighlightedText(
                        text: title,
                        query: query,
                        baseStyle: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                          color: cs.onSurface,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HighlightedText(
                        text: subtitle,
                        query: query,
                        textAlign: TextAlign.right,
                        baseStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: cs.onSurface.withValues(alpha: 0.7),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Lucide.ChevronRight,
                      size: 14,
                      color: cs.onSurface.withValues(alpha: 0.4),
                    ),
                  ],
                );
              },
            ),
    );
  }
}

String _conversationMenuDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

class _InteractiveRowShell extends StatelessWidget {
  const _InteractiveRowShell({
    required this.rowKey,
    required this.selected,
    required this.isMobileLayout,
    required this.onHover,
    required this.onTap,
    required this.child,
  });

  final Key rowKey;
  final bool selected;
  final bool isMobileLayout;
  final VoidCallback onHover;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hoverBg = (isDark ? Colors.white : Colors.black).withValues(
      alpha: isDark ? 0.12 : 0.10,
    );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => onHover(),
      child: GestureDetector(
        key: rowKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          constraints: isMobileLayout
              ? const BoxConstraints(minHeight: 48)
              : const BoxConstraints(),
          padding: isMobileLayout
              ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
              : const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? hoverBg : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _PillGroup extends StatelessWidget {
  const _PillGroup({required this.labels, required this.isMobile});

  final List<String> labels;
  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          _ScopePill(label: labels[i], isMobile: isMobile),
        ],
      ],
    );
  }
}

class _ScopePill extends StatelessWidget {
  const _ScopePill({required this.label, required this.isMobile});

  final String label;
  final bool isMobile;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: isMobile
          ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
          : const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: isMobile ? 11 : 10,
          color: cs.primary.withValues(alpha: 0.85),
          decoration: TextDecoration.none,
        ),
      ),
    );
  }
}

class _HighlightedText extends StatelessWidget {
  const _HighlightedText({
    required this.text,
    required this.query,
    required this.baseStyle,
    this.textAlign,
  });

  final String text;
  final String query;
  final TextStyle baseStyle;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
        style: baseStyle,
      );
    }

    final idx = text.toLowerCase().indexOf(q);
    if (idx < 0) {
      return Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: textAlign,
        style: baseStyle,
      );
    }

    final cs = Theme.of(context).colorScheme;
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          if (idx > 0) TextSpan(text: text.substring(0, idx)),
          TextSpan(
            text: text.substring(idx, idx + q.length),
            style: baseStyle.copyWith(
              color: cs.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (idx + q.length < text.length)
            TextSpan(text: text.substring(idx + q.length)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
    );
  }
}
