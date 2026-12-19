import '../../../models/chat_message.dart';
import '../../../models/context_checkpoint.dart';
import '../../../models/conversation.dart';
import 'context_projection.dart';

/// A fully planned manual compression run.
class CompressionPlan {
  const CompressionPlan({
    required this.sourceMessages,
    required this.retainedMessages,
    required this.sourceStartGroupId,
    required this.sourceEndGroupId,
    required this.keepFromGroupId,
    required this.sourceTokens,
    required this.retainedTokens,
    required this.sourceFingerprint,
    required this.effectiveKeepTurns,
    required this.adjustedByTokenCap,
    required this.rangeHasToolEvents,
    required this.availableWindowTokens,
    required this.rangeHasPendingTools,
    required this.retainedTailGroupIds,
    required this.retainedTailGroupFingerprints,
    this.previousCheckpointSummary,
    this.previousCheckpointId,
    this.supersedeReason = ContextCheckpointSupersedeReason.progressive,
    this.recompressTargetId,
  });

  /// Messages sent to the summarizer. For a progressive update the previous
  /// summary is supplied separately through [previousCheckpointSummary]; for a
  /// re-compress (reject) the original range is re-read verbatim.
  final List<ChatMessage> sourceMessages;

  /// Messages that stay live (replayed verbatim after the envelope).
  final List<ChatMessage> retainedMessages;

  final String sourceStartGroupId;
  final String sourceEndGroupId;
  final String? keepFromGroupId;

  final int sourceTokens;
  final int retainedTokens;
  final String sourceFingerprint;
  final int effectiveKeepTurns;
  final bool adjustedByTokenCap;
  final bool rangeHasToolEvents;
  final int availableWindowTokens;
  final bool rangeHasPendingTools;

  /// Ordered group ids of the live tail at plan time, and a per-group
  /// fingerprint. Applying a checkpoint may append messages after the tail
  /// and may drop a leading prefix (the keep anchor can be deleted and the
  /// projection falls forward), but must not rewrite/delete a later group.
  final List<String> retainedTailGroupIds;
  final Map<String, String> retainedTailGroupFingerprints;

  final String? previousCheckpointSummary;
  final String? previousCheckpointId;
  final ContextCheckpointSupersedeReason supersedeReason;
  final String? recompressTargetId;

  bool get isProgressive => previousCheckpointId != null;

  bool get isRecompress => recompressTargetId != null;

  int get summaryTargetTokens =>
      (sourceTokens * 0.05).round().clamp(2000, 12000);
}

class TurnRangePlannerResult {
  const TurnRangePlannerResult({this.plan, this.error});

  final CompressionPlan? plan;

  /// Stable error key: `no_messages`, `no_turns`, `no_range`,
  /// `anchor_missing`, `pending_tools`.
  final String? error;
}

/// Plans a manual compression range using whole user-turn boundaries and the
/// stable `groupId` anchors from docs/manual_compression_plan.md.
class TurnRangePlanner {
  const TurnRangePlanner._();

  static TurnRangePlannerResult plan({
    required List<ChatMessage> rawMessages,
    required Map<String, int> versionSelections,
    required Conversation conversation,
    required List<ContextCheckpoint> checkpoints,
    required int keepTurns,
    required int? windowTokens,
    required int Function(ChatMessage message) estimateMessageTokens,
    required bool Function(ChatMessage message) hasToolEvents,
    required bool Function(Map<String, dynamic> event) isPendingTool,
    required List<Map<String, dynamic>> Function(String messageId) readEvents,
    ContextCheckpoint? recompressTarget,
    Set<String> excludedMessageIds = const <String>{},
  }) {
    final projection = projectContext(
      messages: rawMessages,
      versionSelections: versionSelections,
      conversation: conversation,
      checkpoints: const <ContextCheckpoint>[],
      excludedMessageIds: excludedMessageIds,
    );
    final visible = projection.collapsed;
    if (visible.isEmpty) {
      return const TurnRangePlannerResult(error: 'no_messages');
    }

    // One active checkpoint at a time; the planner never trusts a superseded
    // or revoked row as the previous state.
    ContextCheckpoint? active;
    for (final checkpoint in checkpoints) {
      if (checkpoint.status != ContextCheckpointStatus.active) continue;
      if (active == null || checkpoint.createdAt.isAfter(active.createdAt)) {
        active = checkpoint;
      }
    }
    // A checkpoint whose source end sits before the isolation boundary is
    // covered by that boundary and must not be treated as the progressive
    // baseline (the projection layer skips it too). A merely deleted source
    // end is different: the keep anchor may still provide a valid baseline.
    if (active != null) {
      final tIndex = conversation.truncateIndex;
      if (tIndex >= 0 && tIndex <= rawMessages.length) {
        final rawEnd = rawMessages.indexWhere(
          (m) => contextGroupId(m) == active!.sourceEndGroupId,
        );
        if (rawEnd >= 0 && rawEnd < tIndex) active = null;
      }
    }

    final availableWindow = windowTokens == null || windowTokens <= 0
        ? 200000
        : windowTokens;

    if (recompressTarget != null) {
      return _planRecompress(
        visible: visible,
        target: recompressTarget,
        estimateMessageTokens: estimateMessageTokens,
        hasToolEvents: hasToolEvents,
        isPendingTool: isPendingTool,
        readEvents: readEvents,
        availableWindow: availableWindow,
      );
    }
    return _planGeneral(
      visible: visible,
      active: active,
      keepTurns: keepTurns,
      estimateMessageTokens: estimateMessageTokens,
      hasToolEvents: hasToolEvents,
      isPendingTool: isPendingTool,
      readEvents: readEvents,
      availableWindow: availableWindow,
    );
  }

  static TurnRangePlannerResult _planGeneral({
    required List<ChatMessage> visible,
    required ContextCheckpoint? active,
    required int keepTurns,
    required int Function(ChatMessage message) estimateMessageTokens,
    required bool Function(ChatMessage message) hasToolEvents,
    required bool Function(Map<String, dynamic> event) isPendingTool,
    required List<Map<String, dynamic>> Function(String messageId) readEvents,
    required int availableWindow,
  }) {
    final userTurns = <int>[];
    for (var i = 0; i < visible.length; i++) {
      if (visible[i].role == 'user' && visible[i].content.trim().isNotEmpty) {
        userTurns.add(i);
      }
    }
    if (userTurns.isEmpty) {
      return const TurnRangePlannerResult(error: 'no_turns');
    }

    // Progressive compression's new material starts after the previous live
    // anchor. With no previous checkpoint it starts at the visible head.
    var sourceStartIndex = 0;
    var sourceStartAnchor = contextGroupId(visible.first);
    String? previousSummary;
    String? previousId;
    if (active != null) {
      previousSummary = active.summary;
      previousId = active.id;
      sourceStartAnchor = active.sourceStartGroupId;
      final previousStart = _anchorIndex(visible, active.keepFromGroupId);
      if (previousStart >= 0) {
        sourceStartIndex = previousStart;
      } else {
        final previousEnd = _anchorIndex(visible, active.sourceEndGroupId);
        if (previousEnd < 0) {
          return const TurnRangePlannerResult(error: 'anchor_missing');
        }
        sourceStartIndex = previousEnd + 1;
      }
    }

    var effectiveKeep = keepTurns.clamp(0, userTurns.length);
    var retainedStart = _retainedStart(
      userTurns,
      visible.length,
      effectiveKeep,
    );
    var retainedTokens = _sumTokens(
      visible,
      retainedStart,
      visible.length,
      estimateMessageTokens,
    );
    final cap = (availableWindow * 0.30).round();
    var adjusted = false;
    while (effectiveKeep > 0 && retainedTokens > cap) {
      effectiveKeep--;
      adjusted = true;
      retainedStart = _retainedStart(userTurns, visible.length, effectiveKeep);
      retainedTokens = _sumTokens(
        visible,
        retainedStart,
        visible.length,
        estimateMessageTokens,
      );
    }

    if (retainedStart <= 0) {
      return const TurnRangePlannerResult(error: 'no_range');
    }
    if (sourceStartIndex < 0) sourceStartIndex = 0;
    if (sourceStartIndex >= retainedStart) {
      return const TurnRangePlannerResult(error: 'no_range');
    }

    final sourceMessages = visible.sublist(sourceStartIndex, retainedStart);
    final retainedMessages = visible.sublist(retainedStart);
    if (_anchorIndex(visible, sourceStartAnchor) < 0) {
      sourceStartAnchor = contextGroupId(sourceMessages.first);
    }
    final sourceEndGroupId = contextGroupId(visible[retainedStart - 1]);
    final keepFromGroupId = retainedStart < visible.length
        ? contextGroupId(visible[retainedStart])
        : null;
    final tailGroups = _tailGroups(visible, retainedMessages);

    var sourceTokens = _sumTokens(
      visible,
      sourceStartIndex,
      retainedStart,
      estimateMessageTokens,
    );
    if (previousSummary != null) {
      sourceTokens += _estimateTextTokens(previousSummary);
    }

    final fingerprint = buildContextFingerprint(
      visible,
      startGroupId: sourceStartAnchor,
      endGroupId: sourceEndGroupId,
    );
    if (fingerprint.isEmpty) {
      return const TurnRangePlannerResult(error: 'anchor_missing');
    }

    final rangeHasTools = sourceMessages.any(
      (m) => m.role == 'assistant' && hasToolEvents(m),
    );
    final pending = rangeHasPendingTools(
      sourceMessages: sourceMessages,
      readEvents: readEvents,
      isPending: isPendingTool,
    );
    if (pending) {
      return const TurnRangePlannerResult(error: 'pending_tools');
    }

    return TurnRangePlannerResult(
      plan: CompressionPlan(
        sourceMessages: sourceMessages,
        retainedMessages: retainedMessages,
        sourceStartGroupId: sourceStartAnchor,
        sourceEndGroupId: sourceEndGroupId,
        keepFromGroupId: keepFromGroupId,
        sourceTokens: sourceTokens,
        retainedTokens: retainedTokens,
        sourceFingerprint: fingerprint,
        effectiveKeepTurns: effectiveKeep,
        adjustedByTokenCap: adjusted,
        rangeHasToolEvents: rangeHasTools,
        availableWindowTokens: availableWindow,
        rangeHasPendingTools: pending,
        retainedTailGroupIds: tailGroups.ids,
        retainedTailGroupFingerprints: tailGroups.fingerprints,
        previousCheckpointSummary: previousSummary,
        previousCheckpointId: previousId,
      ),
    );
  }

  static TurnRangePlannerResult _planRecompress({
    required List<ChatMessage> visible,
    required ContextCheckpoint target,
    required int Function(ChatMessage message) estimateMessageTokens,
    required bool Function(ChatMessage message) hasToolEvents,
    required bool Function(Map<String, dynamic> event) isPendingTool,
    required List<Map<String, dynamic>> Function(String messageId) readEvents,
    required int availableWindow,
  }) {
    final start = _anchorIndex(visible, target.sourceStartGroupId);
    final end = _anchorIndex(visible, target.sourceEndGroupId);
    if (start < 0 || end < 0 || end < start) {
      return const TurnRangePlannerResult(error: 'anchor_missing');
    }
    final sourceMessages = visible.sublist(start, end + 1);
    var retainedStart = end + 1;
    final keep = _anchorIndex(visible, target.keepFromGroupId);
    if (keep > end) {
      retainedStart = keep;
    } else if (target.keepFromGroupId != null) {
      retainedStart = findSafeUserBoundary(visible, end);
    }
    if (retainedStart > visible.length) retainedStart = visible.length;
    final retainedMessages = visible.sublist(retainedStart);
    final tailGroups = _tailGroups(visible, retainedMessages);
    final sourceTokens = _sumTokens(
      visible,
      start,
      end + 1,
      estimateMessageTokens,
    );
    final retainedTokens = _sumTokens(
      visible,
      retainedStart,
      visible.length,
      estimateMessageTokens,
    );
    final fingerprint = buildContextFingerprint(
      visible,
      startGroupId: target.sourceStartGroupId,
      endGroupId: target.sourceEndGroupId,
    );
    if (fingerprint.isEmpty) {
      return const TurnRangePlannerResult(error: 'anchor_missing');
    }
    final pending = rangeHasPendingTools(
      sourceMessages: sourceMessages,
      readEvents: readEvents,
      isPending: isPendingTool,
    );
    if (pending) {
      return const TurnRangePlannerResult(error: 'pending_tools');
    }
    return TurnRangePlannerResult(
      plan: CompressionPlan(
        sourceMessages: sourceMessages,
        retainedMessages: retainedMessages,
        sourceStartGroupId: target.sourceStartGroupId,
        sourceEndGroupId: target.sourceEndGroupId,
        keepFromGroupId: retainedStart < visible.length
            ? contextGroupId(visible[retainedStart])
            : null,
        sourceTokens: sourceTokens,
        retainedTokens: retainedTokens,
        sourceFingerprint: fingerprint,
        effectiveKeepTurns: _countUserTurns(retainedMessages),
        adjustedByTokenCap: false,
        rangeHasToolEvents: sourceMessages.any(
          (m) => m.role == 'assistant' && hasToolEvents(m),
        ),
        availableWindowTokens: availableWindow,
        rangeHasPendingTools: pending,
        retainedTailGroupIds: tailGroups.ids,
        retainedTailGroupFingerprints: tailGroups.fingerprints,
        recompressTargetId: target.id,
        supersedeReason: ContextCheckpointSupersedeReason.recompress,
      ),
    );
  }

  static int _retainedStart(
    List<int> userTurns,
    int visibleLength,
    int keepTurns,
  ) {
    if (keepTurns <= 0) return visibleLength;
    final index = userTurns.length - keepTurns;
    if (index <= 0) return userTurns.first;
    if (index >= userTurns.length) return visibleLength;
    return userTurns[index];
  }

  static int _countUserTurns(List<ChatMessage> messages) => messages
      .where((m) => m.role == 'user' && m.content.trim().isNotEmpty)
      .length;

  static ({List<String> ids, Map<String, String> fingerprints}) _tailGroups(
    List<ChatMessage> visible,
    List<ChatMessage> retainedMessages,
  ) {
    if (retainedMessages.isEmpty) {
      return (ids: const <String>[], fingerprints: const <String, String>{});
    }
    final ids = <String>[];
    final fingerprints = <String, String>{};
    for (final message in retainedMessages) {
      final gid = contextGroupId(message);
      ids.add(gid);
      fingerprints[gid] = buildContextFingerprint(
        visible,
        startGroupId: gid,
        endGroupId: gid,
      );
    }
    return (ids: ids, fingerprints: fingerprints);
  }

  static int _anchorIndex(List<ChatMessage> visible, String? groupId) {
    if (groupId == null || groupId.isEmpty) return -1;
    return visible.indexWhere((m) => contextGroupId(m) == groupId);
  }

  static int _sumTokens(
    List<ChatMessage> messages,
    int start,
    int end,
    int Function(ChatMessage message) estimate,
  ) {
    var total = 0;
    for (var i = start; i < end && i < messages.length; i++) {
      total += estimate(messages[i]);
    }
    return total;
  }

  static int _estimateTextTokens(String text) => (text.length / 3).ceil();
}
