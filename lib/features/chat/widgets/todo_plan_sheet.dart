// Current-plan UI (Phase 3 of docs/write_todos_improvement_plan.md).
//
// - [TodoPlanSheet] — read-only modal view of the projected plan (kept for
//   compatibility/tests), with a user-initiated clear that appends a real
//   `write_todos(todos: [])` event to the conversation.
// - [TodoPlanLiveDock] — in-place expandable/collapsible dock above the
//   composer on both mobile and desktop, backed by the active branch's latest
//   successful plan. It stays visible while that plan has an incomplete item
//   (during a run AND while idle), updates live via `toolRevision`, exposes
//   inline clear confirmation, and auto-collapses when the soft keyboard opens.
//
// Both read the same [TodoState] projection; there is no local todo store.

import 'dart:ui' show FlutterView;

import 'package:flutter/material.dart';

import '../../../core/models/chat_message.dart';
import '../../../core/services/chat/todo_models.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../theme/app_font_weights.dart';
import '../../home/controllers/streaming_content_notifier.dart';
import 'chat_message_widget.dart' show ToolUIPart, isSuccessfulTodoToolPart;

/// Builds the latest plan state from in-memory tool parts (live run or
/// restored summaries). Mirrors the projection's success rules: pending,
/// interrupted, denied and `tool_error` parts never advance the state; a
/// canonical snapshot wins over the raw arguments, which are parsed leniently
/// so older partial payloads still render.
TodoState? todoStateFromToolParts(List<ToolUIPart>? parts) {
  if (parts == null || parts.isEmpty) return null;
  TodoState? state;
  for (final part in parts) {
    if (!isSuccessfulTodoToolPart(part)) continue;
    final snapshot = parseTodoSnapshotContent(part.content);
    if (snapshot != null && snapshot.hasItems) {
      state = TodoState(items: snapshot.items, hasExplicitState: true);
      continue;
    }
    final parsed = parseTodoListInput(
      part.arguments['todos'],
      dropInvalidItems: true,
    );
    if (parsed.isValid) {
      state = TodoState(items: parsed.items, hasExplicitState: true);
    }
  }
  return state;
}

/// Active-branch view of [messages] (one message per version group, using
/// [versionSelections]). Mirrors `MessageBuilderService.collapseVersions` so
/// the dock can never project a plan from an unselected branch.
List<ChatMessage> activeBranchMessages(
  List<ChatMessage> messages,
  Map<String, int> versionSelections,
) {
  if (messages.isEmpty) return const <ChatMessage>[];
  final byGroup = <String, List<ChatMessage>>{};
  final order = <String>[];
  for (final message in messages) {
    final gid = message.groupId ?? message.id;
    final group = byGroup.putIfAbsent(gid, () {
      order.add(gid);
      return <ChatMessage>[];
    });
    group.add(message);
  }
  for (final group in byGroup.values) {
    group.sort((a, b) => a.version.compareTo(b.version));
  }
  return <ChatMessage>[
    for (final gid in order)
      _selectedVersion(byGroup[gid]!, versionSelections[gid]),
  ];
}

ChatMessage _selectedVersion(List<ChatMessage> versions, int? selection) {
  final index =
      (selection != null && selection >= 0 && selection < versions.length)
      ? selection
      : versions.length - 1;
  return versions[index];
}

/// Latest successful plan on the active branch, scanning newest-first.
///
/// Failed/interrupted parts never advance the state, so a failed retry falls
/// back to the previous successful plan in the same or an older message.
TodoState? latestTodoStateFromMessages({
  required List<ChatMessage> messages,
  required Map<String, int> versionSelections,
  required Map<String, List<ToolUIPart>> toolParts,
}) {
  final active = activeBranchMessages(messages, versionSelections);
  for (final message in active.reversed) {
    if (message.role != 'assistant') continue;
    final state = todoStateFromToolParts(toolParts[message.id]);
    if (state == null) continue;
    return TodoState(
      items: state.items,
      hasExplicitState: true,
      sourceMessageId: message.id,
      updatedAt: message.timestamp,
    );
  }
  return null;
}

/// Bottom sheet showing the conversation's current plan.
class TodoPlanSheet extends StatefulWidget {
  const TodoPlanSheet({
    super.key,
    required this.loadPlan,
    this.clearPlan,
    this.isRunning = false,
  });

  final Future<TodoState?> Function() loadPlan;

  /// Appends the clear event. Null disables the clear action (read-only view).
  final Future<bool> Function()? clearPlan;

  final bool isRunning;

  static Future<void> show(
    BuildContext context, {
    required Future<TodoState?> Function() loadPlan,
    Future<bool> Function()? clearPlan,
    bool isRunning = false,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => TodoPlanSheet(
        loadPlan: loadPlan,
        clearPlan: clearPlan,
        isRunning: isRunning,
      ),
    );
  }

  @override
  State<TodoPlanSheet> createState() => _TodoPlanSheetState();
}

class _TodoPlanSheetState extends State<TodoPlanSheet> {
  TodoState? _state;
  bool _loading = true;
  bool _failed = false;
  bool _clearing = false;
  final Set<int> _expandedItems = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final state = await widget.loadPlan();
      if (!mounted) return;
      setState(() {
        _state = state;
        _loading = false;
        _failed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  Future<void> _confirmClear() async {
    final clearPlan = widget.clearPlan;
    if (clearPlan == null || _clearing || widget.isRunning) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirmClearTodoPlanDialog(context);
    if (confirmed != true || !mounted || widget.isRunning) return;

    setState(() => _clearing = true);
    var ok = false;
    try {
      ok = await clearPlan();
    } catch (_) {
      ok = false;
    } finally {
      if (mounted) {
        setState(() {
          _clearing = false;
          if (ok) {
            _state = const TodoState(
              items: <TodoItem>[],
              hasExplicitState: true,
            );
          }
        });
      }
    }
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: ok ? l10n.todoPlanClearedSnack : l10n.todoPlanClearFailed,
      type: ok ? NotificationType.success : NotificationType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final state = _state;
    final items = state?.items ?? const <TodoItem>[];
    final total = items.length;
    final completed = items.where((t) => t.isCompleted).length;
    final hasActivePlan = state != null && !state.isCleared && total > 0;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.82,
      ),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.onSurface.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: cs.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Lucide.ListChecks, size: 18, color: cs.primary),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.todoPlanTitle,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: AppFontWeights.semibold,
                          ),
                        ),
                        Text(
                          hasActivePlan
                              ? l10n.todoCardCompleted(completed, total)
                              : state?.isCleared == true
                              ? l10n.todoPlanClearedTitle
                              : l10n.todoPlanEmptyTitle,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.3,
                            color: cs.onSurface.withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.isRunning)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.todoPlanRunning,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: cs.primary,
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: l10n.homePageCancel,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(
                      Lucide.X,
                      size: 18,
                      color: cs.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
            if (hasActivePlan)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    value: total == 0 ? 0 : completed / total,
                    backgroundColor: cs.onSurface.withValues(alpha: 0.08),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      cs.primary.withValues(alpha: 0.65),
                    ),
                  ),
                ),
              ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                child: _buildBody(context, l10n, state),
              ),
            ),
            if (hasActivePlan && widget.clearPlan != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    // Clearing mid-run can be overwritten by the in-flight
                    // turn and races the stream's tool-list snapshot.
                    onPressed: _clearing || widget.isRunning
                        ? null
                        : _confirmClear,
                    style: TextButton.styleFrom(
                      foregroundColor: cs.error,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    icon: _clearing
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                cs.error,
                              ),
                            ),
                          )
                        : const Icon(Lucide.Eraser, size: 15),
                    label: Text(l10n.todoPlanClear),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppLocalizations l10n,
    TodoState? state,
  ) {
    final cs = Theme.of(context).colorScheme;
    if (_loading) {
      return const SizedBox(
        height: 120,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_failed) {
      return _EmptyPlan(
        icon: Lucide.CircleAlert,
        title: l10n.todoPlanLoadFailed,
        body: l10n.todoPlanEmptyBody,
        color: cs.error,
      );
    }
    if (state == null) {
      return _EmptyPlan(
        icon: Lucide.ListChecks,
        title: l10n.todoPlanEmptyTitle,
        body: l10n.todoPlanEmptyBody,
        color: cs.onSurface.withValues(alpha: 0.55),
      );
    }
    if (state.isCleared) {
      return _EmptyPlan(
        icon: Lucide.Eraser,
        title: l10n.todoPlanClearedTitle,
        body: l10n.todoPlanClearedBody,
        color: cs.onSurface.withValues(alpha: 0.55),
      );
    }

    final items = state.items;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < items.length; i++) _buildItem(context, i, items[i]),
        if (state.updatedAt != null) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Lucide.History,
                size: 13,
                color: cs.onSurface.withValues(alpha: 0.4),
              ),
              const SizedBox(width: 5),
              Text(
                l10n.todoPlanUpdatedAt(
                  _formatUpdatedAt(context, state.updatedAt!),
                ),
                style: TextStyle(
                  fontSize: 11,
                  color: cs.onSurface.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildItem(BuildContext context, int index, TodoItem item) {
    return _TodoChecklistItemRow(
      item: item,
      fontSize: 13.5,
      verticalPadding: 5,
      expanded: _expandedItems.contains(index),
      onToggleExpand: () => setState(() {
        if (_expandedItems.contains(index)) {
          _expandedItems.remove(index);
        } else {
          _expandedItems.add(index);
        }
      }),
    );
  }

  String _formatUpdatedAt(BuildContext context, DateTime at) {
    final local = at.toLocal();
    final material = MaterialLocalizations.of(context);
    final date = material.formatShortDate(local);
    final time = material.formatTimeOfDay(TimeOfDay.fromDateTime(local));
    return '$date $time';
  }
}

class _EmptyPlan extends StatelessWidget {
  const _EmptyPlan({
    required this.icon,
    required this.title,
    required this.body,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String body;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 8),
      child: Column(
        children: [
          Icon(icon, size: 30, color: color.withValues(alpha: 0.5)),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 5),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: cs.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool?> _confirmClearTodoPlanDialog(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.todoPlanClearConfirmTitle),
      content: Text(l10n.todoPlanClearConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(l10n.homePageCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(ctx).colorScheme.error,
          ),
          child: Text(l10n.todoPlanClear),
        ),
      ],
    ),
  );
}

class _TodoChecklistItemRow extends StatelessWidget {
  const _TodoChecklistItemRow({
    required this.item,
    required this.fontSize,
    required this.verticalPadding,
    required this.expanded,
    required this.onToggleExpand,
  });

  final TodoItem item;
  final double fontSize;
  final double verticalPadding;
  final bool expanded;
  final VoidCallback onToggleExpand;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final completedCheckColor = isDark
        ? const Color(0xFF22C55E)
        : const Color(0xFF15803D);
    final completedTextColor = cs.onSurface.withValues(alpha: 0.5);
    final firstLineHeight =
        MediaQuery.textScalerOf(context).scale(fontSize) * 1.35;
    final iconBoxHeight = firstLineHeight > 18.0 ? firstLineHeight : 18.0;
    final longContent = item.content.length > 160;

    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 18,
            height: iconBoxHeight,
            child: Center(
              child: item.isCompleted
                  ? Icon(
                      Lucide.Check,
                      size: fontSize >= 13.5 ? 16 : 15,
                      color: completedCheckColor,
                    )
                  : Icon(
                      Lucide.Circle,
                      size: fontSize >= 13.5 ? 15 : 14,
                      color: cs.onSurface.withValues(alpha: 0.45),
                    ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.content,
                  maxLines: expanded ? null : 4,
                  overflow: expanded ? null : TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fontSize,
                    height: 1.35,
                    color: item.isCompleted ? completedTextColor : cs.onSurface,
                    decoration: item.isCompleted
                        ? TextDecoration.lineThrough
                        : null,
                    decorationColor: item.isCompleted
                        ? completedTextColor
                        : null,
                  ),
                ),
                if (longContent)
                  GestureDetector(
                    onTap: onToggleExpand,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        expanded ? l10n.todoPlanCollapse : l10n.todoPlanExpand,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: cs.primary.withValues(alpha: 0.8),
                        ),
                      ),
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

/// In-place expandable plan dock above the composer, backed by the
/// conversation rather than a single streaming message.
///
/// Visibility contract:
/// - shows whenever the active branch's latest successful plan has at least
///   one incomplete item — during a run and after it ends;
/// - hides when every item is completed, the plan was cleared, or no plan
///   exists.
///
/// Tool-part changes rebuild it through
/// [StreamingContentNotifier.toolRevision], so user clears and late results
/// are reflected live while the dock stays expanded or collapsed.
class TodoPlanLiveDock extends StatefulWidget {
  const TodoPlanLiveDock({
    super.key,
    this.conversationId,
    required this.messages,
    required this.versionSelections,
    required this.toolParts,
    required this.notifier,
    this.clearPlan,
    this.isRunning = false,
    this.initiallyExpanded = true,
  });

  final String? conversationId;
  final List<ChatMessage> messages;
  final Map<String, int> versionSelections;
  final Map<String, List<ToolUIPart>> toolParts;
  final StreamingContentNotifier? notifier;
  final Future<bool> Function()? clearPlan;
  final bool isRunning;
  final bool initiallyExpanded;

  @override
  State<TodoPlanLiveDock> createState() => _TodoPlanLiveDockState();
}

class _TodoPlanLiveDockState extends State<TodoPlanLiveDock>
    with WidgetsBindingObserver {
  late bool _expanded;
  bool _clearing = false;
  final Set<int> _expandedItems = <int>{};
  FlutterView? _view;
  double _mediaQueryBottomInset = 0;
  double _lastScreenHeight = 0;
  double? _lastAppliedMaxListHeight;
  bool _wasKeyboardVisible = false;
  bool _hadIncompletePlan = false;
  String? _lastSourceMessageId;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
    WidgetsBinding.instance.addObserver(this);
    widget.notifier?.toolRevision.addListener(_onToolRevisionChanged);
    _syncPlanTransition(forceRebuild: false);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _view = View.maybeOf(context);
    _mediaQueryBottomInset = MediaQuery.viewInsetsOf(context).bottom;
    _lastScreenHeight = MediaQuery.sizeOf(context).height;
    _handleKeyboardVisibility(
      (_view?.viewInsets.bottom ?? 0) > 0 || _mediaQueryBottomInset > 0,
      notify: false,
    );
  }

  @override
  void didUpdateWidget(covariant TodoPlanLiveDock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.notifier != oldWidget.notifier) {
      oldWidget.notifier?.toolRevision.removeListener(_onToolRevisionChanged);
      widget.notifier?.toolRevision.addListener(_onToolRevisionChanged);
    }
    if (widget.conversationId != oldWidget.conversationId) {
      _expanded = widget.initiallyExpanded && !_wasKeyboardVisible;
      _expandedItems.clear();
    }
    _syncPlanTransition(forceRebuild: false);
  }

  @override
  void didChangeMetrics() {
    if (!mounted) return;
    _handleKeyboardVisibility(
      (_view?.viewInsets.bottom ?? 0) > 0 || _mediaQueryBottomInset > 0,
      notify: true,
    );
    if (_expanded && _lastScreenHeight > 0) {
      final nextMax = _computeMaxListHeight(_lastScreenHeight);
      if (_lastAppliedMaxListHeight == null ||
          (nextMax - _lastAppliedMaxListHeight!).abs() > 1.0) {
        setState(() {});
      }
    }
  }

  void _handleKeyboardVisibility(bool visible, {required bool notify}) {
    final shouldCollapse = visible && !_wasKeyboardVisible && _expanded;
    _wasKeyboardVisible = visible;
    if (!shouldCollapse) return;
    if (notify && mounted) {
      setState(() => _expanded = false);
    } else {
      _expanded = false;
    }
  }

  void _onToolRevisionChanged() {
    _syncPlanTransition(forceRebuild: true);
  }

  TodoState? _currentPlanState() => latestTodoStateFromMessages(
    messages: widget.messages,
    versionSelections: widget.versionSelections,
    toolParts: widget.toolParts,
  );

  void _syncPlanTransition({required bool forceRebuild}) {
    final state = _currentPlanState();
    final hasIncomplete =
        state != null && state.items.any((item) => !item.isCompleted);
    final sourceId = state?.sourceMessageId;

    if (!_hadIncompletePlan && hasIncomplete) {
      _expanded = widget.initiallyExpanded && !_wasKeyboardVisible;
      _expandedItems.clear();
    } else if (!hasIncomplete || sourceId != _lastSourceMessageId) {
      _expandedItems.clear();
    }

    _hadIncompletePlan = hasIncomplete;
    _lastSourceMessageId = sourceId;
    if (forceRebuild && mounted) {
      setState(() {});
    }
  }

  double _computeMaxListHeight(double screenHeight) {
    final view = _view;
    final rawInsetBottom = view != null && view.devicePixelRatio > 0
        ? view.viewInsets.bottom / view.devicePixelRatio
        : 0.0;
    final effectiveBottomInset = rawInsetBottom > _mediaQueryBottomInset
        ? rawInsetBottom
        : _mediaQueryBottomInset;
    final visibleHeight = (screenHeight - effectiveBottomInset).clamp(
      240.0,
      double.infinity,
    );
    return (visibleHeight * 0.28).clamp(110.0, 240.0);
  }

  @override
  void dispose() {
    widget.notifier?.toolRevision.removeListener(_onToolRevisionChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _confirmClear() async {
    final clearPlan = widget.clearPlan;
    if (clearPlan == null || _clearing || widget.isRunning) return;
    final targetConversationId = widget.conversationId;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await _confirmClearTodoPlanDialog(context);
    if (confirmed != true ||
        !mounted ||
        widget.conversationId != targetConversationId ||
        widget.isRunning) {
      return;
    }

    setState(() => _clearing = true);
    var ok = false;
    try {
      ok = await clearPlan();
    } catch (_) {
      ok = false;
    } finally {
      if (mounted) {
        setState(() => _clearing = false);
      }
    }
    if (!mounted) return;
    showAppSnackBar(
      context,
      message: ok ? l10n.todoPlanClearedSnack : l10n.todoPlanClearFailed,
      type: ok ? NotificationType.success : NotificationType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _currentPlanState();
    final hasIncomplete =
        state != null && state.items.any((item) => !item.isCompleted);
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: hasIncomplete
          ? _buildCard(context, state)
          : const SizedBox(width: double.infinity),
    );
  }

  Widget _buildCard(BuildContext context, TodoState state) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final items = state.items;
    final total = items.length;
    final completed = items.where((t) => t.isCompleted).length;

    TodoItem? current;
    for (final item in items) {
      if (item.isInProgress) {
        current = item;
        break;
      }
    }
    if (current == null) {
      for (final item in items) {
        if (!item.isCompleted) {
          current = item;
          break;
        }
      }
    }

    final screenHeight = MediaQuery.sizeOf(context).height;
    _lastScreenHeight = screenHeight;
    final maxListHeight = _computeMaxListHeight(screenHeight);
    if (_expanded) {
      _lastAppliedMaxListHeight = maxListHeight;
    } else {
      _lastAppliedMaxListHeight = null;
    }

    final showClearButton = _expanded && widget.clearPlan != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Material(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.black.withValues(alpha: 0.035),
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _expanded = !_expanded),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            12,
                            9,
                            showClearButton ? 4 : 8,
                            9,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Lucide.ListChecks,
                                size: 17,
                                color: cs.onSurface.withValues(alpha: 0.6),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            l10n.todoPlanTitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: cs.onSurface.withValues(
                                                alpha: 0.88,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          '$completed/$total',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w500,
                                            color: cs.onSurface.withValues(
                                              alpha: 0.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (!_expanded && current != null) ...[
                                      const SizedBox(height: 1),
                                      Text(
                                        current.content,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          height: 1.25,
                                          color: cs.onSurface.withValues(
                                            alpha: 0.65,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (!showClearButton) ...[
                                const SizedBox(width: 2),
                                Icon(
                                  _expanded
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  size: 18,
                                  color: cs.onSurface.withValues(alpha: 0.5),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (showClearButton) ...[
                      IconButton(
                        key: const ValueKey('todo-dock-clear-button'),
                        tooltip: l10n.todoPlanClear,
                        visualDensity: VisualDensity.compact,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                        padding: EdgeInsets.zero,
                        style: const ButtonStyle(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: _clearing || widget.isRunning
                            ? null
                            : _confirmClear,
                        icon: _clearing
                            ? SizedBox(
                                width: 13,
                                height: 13,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    cs.error,
                                  ),
                                ),
                              )
                            : Icon(
                                Lucide.Eraser,
                                size: 14.5,
                                color: widget.isRunning
                                    ? cs.onSurface.withValues(alpha: 0.25)
                                    : cs.onSurface.withValues(alpha: 0.5),
                              ),
                      ),
                      InkWell(
                        onTap: () => setState(() => _expanded = !_expanded),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(2, 9, 8, 9),
                          child: Icon(
                            Icons.expand_less,
                            size: 18,
                            color: cs.onSurface.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (_expanded)
                  ConstrainedBox(
                    key: const ValueKey('todo-dock-list-box'),
                    constraints: BoxConstraints(maxHeight: maxListHeight),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 9),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < items.length; i++)
                            _TodoChecklistItemRow(
                              item: items[i],
                              fontSize: 13,
                              verticalPadding: 3.5,
                              expanded: _expandedItems.contains(i),
                              onToggleExpand: () => setState(() {
                                if (_expandedItems.contains(i)) {
                                  _expandedItems.remove(i);
                                } else {
                                  _expandedItems.add(i);
                                }
                              }),
                            ),
                        ],
                      ),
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
