import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../models/chat_message.dart';
import '../../../models/context_checkpoint.dart';
import '../../../models/conversation.dart';

/// Collapses a message list to one selected version per stable group id.
///
/// This is the single implementation shared by request assembly
/// (`MessageBuilderService`, `ChatTurnService`), the usage ring, the manual
/// compression planner, and the timeline. A group's order is the order of its
/// first appearance; the selected version defaults to the newest.
List<ChatMessage> collapseMessageVersions(
  List<ChatMessage> items,
  Map<String, int> versionSelections, {
  Set<String> excludedMessageIds = const <String>{},
}) {
  final Map<String, List<ChatMessage>> byGroup = <String, List<ChatMessage>>{};
  final List<String> order = <String>[];

  for (final m in items) {
    if (excludedMessageIds.contains(m.id)) continue;
    final gid = (m.groupId ?? m.id);
    final list = byGroup.putIfAbsent(gid, () {
      order.add(gid);
      return <ChatMessage>[];
    });
    list.add(m);
  }

  for (final e in byGroup.entries) {
    e.value.sort((a, b) => a.version.compareTo(b.version));
  }

  final out = <ChatMessage>[];
  for (final gid in order) {
    final vers = byGroup[gid]!;
    final sel = versionSelections[gid];
    final idx = (sel != null && sel >= 0 && sel < vers.length)
        ? sel
        : (vers.length - 1);
    out.add(vers[idx]);
  }
  return out;
}

/// Group id for a message. `groupId` is assigned when a message is created;
/// older rows fall back to their own id.
String contextGroupId(ChatMessage message) => message.groupId ?? message.id;

/// Which anchor a checkpoint card should use in the timeline.
enum ContextCheckpointAnchorKind {
  /// Primary: directly below `sourceEndGroupId`.
  afterSourceEnd,

  /// The source-end message was deleted but the keep anchor survives.
  beforeKeepFrom,

  /// Both anchors are gone (or the range covered everything); pin to the top.
  listTop,
}

/// A checkpoint card placement in collapsed-message space.
class ContextCheckpointPlacement {
  const ContextCheckpointPlacement({
    required this.checkpoint,
    required this.anchorKind,
    required this.messageIndex,
    required this.sourceDeleted,
    required this.coveredByIsolation,
  });

  final ContextCheckpoint checkpoint;
  final ContextCheckpointAnchorKind anchorKind;

  /// Insert the card at this collapsed index (0..length). For
  /// [ContextCheckpointAnchorKind.afterSourceEnd] it is `endPos + 1`.
  final int messageIndex;

  final bool sourceDeleted;

  /// The checkpoint's range sits entirely before the active isolation
  /// boundary, so it currently has no effect.
  final bool coveredByIsolation;
}

/// Result of projecting a conversation for one request / usage snapshot.
///
/// [collapsed] is the full post-truncate visible list. [retained] is the live
/// tail that is replayed verbatim after the optional checkpoint envelope.
class ContextProjectionResult {
  const ContextProjectionResult({
    required this.rawStart,
    required this.collapsed,
    required this.retained,
    required this.checkpoint,
    required this.checkpointCollapsedIndex,
    required this.checkpointEnvelope,
    required this.sourceDeleted,
    required this.checkpointCoveredByIsolation,
    required this.keepAnchorFallback,
  });

  final int rawStart;
  final List<ChatMessage> collapsed;
  final List<ChatMessage> retained;

  /// The active checkpoint actually applied this projection, if any.
  final ContextCheckpoint? checkpoint;

  /// `sourceEndGroupId` position in [collapsed], if found.
  final int? checkpointCollapsedIndex;

  /// The `<conversation_checkpoint>` user message to prepend.
  final String? checkpointEnvelope;

  /// `sourceEndGroupId` itself was deleted.
  final bool sourceDeleted;

  /// The checkpoint's range is before the active `truncateIndex`.
  final bool checkpointCoveredByIsolation;

  /// `keepFromGroupId` was deleted and a safe user boundary was chosen instead.
  final bool keepAnchorFallback;

  bool get hasAppliedCheckpoint => checkpointEnvelope != null;

  bool get isEmpty => collapsed.isEmpty;
}

/// Project a conversation exactly once for all consumers.
///
/// Priority: isolation boundary (`truncateIndex`) → version collapse → active
/// manual checkpoint. The returned lists are fresh and safe to mutate.
ContextProjectionResult projectContext({
  required List<ChatMessage> messages,
  required Map<String, int> versionSelections,
  required Conversation? conversation,
  required List<ContextCheckpoint> checkpoints,
  bool applyCheckpoint = true,
  Set<String> excludedMessageIds = const <String>{},
}) {
  final tIndex = conversation?.truncateIndex ?? -1;
  final bool truncateValid = tIndex >= 0 && tIndex <= messages.length;
  final rawStart = truncateValid ? tIndex : 0;
  final postTruncate = truncateValid
      ? messages.sublist(tIndex)
      : List<ChatMessage>.of(messages);
  final filtered = excludedMessageIds.isEmpty
      ? postTruncate
      : <ChatMessage>[
          for (final m in postTruncate)
            if (!excludedMessageIds.contains(m.id)) m,
        ];
  final collapsed = collapseMessageVersions(filtered, versionSelections);

  final active = _latestActive(checkpoints);
  if (active == null || !applyCheckpoint || collapsed.isEmpty) {
    return ContextProjectionResult(
      rawStart: rawStart,
      collapsed: collapsed,
      retained: collapsed,
      checkpoint: null,
      checkpointCollapsedIndex: null,
      checkpointEnvelope: null,
      sourceDeleted: false,
      checkpointCoveredByIsolation: false,
      keepAnchorFallback: false,
    );
  }

  // Distinguish "range is before the isolation cut" from "the anchor was
  // deleted". A raw group still present before `rawStart` means isolation is
  // covering it; a group absent from the whole conversation means deletion.
  final rawGroupIndex = <String, int>{};
  for (var i = 0; i < messages.length; i++) {
    final gid = contextGroupId(messages[i]);
    rawGroupIndex.putIfAbsent(gid, () => i);
  }
  final endRawIndex = rawGroupIndex[active.sourceEndGroupId];
  final coveredByIsolation =
      endRawIndex != null && endRawIndex < rawStart && rawStart > 0;
  if (coveredByIsolation) {
    // The active isolation boundary already hides the checkpoint's range; the
    // checkpoint has no effect until isolation is lifted. Keeping the visible
    // tail unmodified is the only correct projection.
    return ContextProjectionResult(
      rawStart: rawStart,
      collapsed: collapsed,
      retained: collapsed,
      checkpoint: null,
      checkpointCollapsedIndex: null,
      checkpointEnvelope: null,
      sourceDeleted: false,
      checkpointCoveredByIsolation: true,
      keepAnchorFallback: false,
    );
  }

  final endPos = collapsed.indexWhere(
    (m) => contextGroupId(m) == active.sourceEndGroupId,
  );
  final keepPosInCollapsed = active.keepFromGroupId == null
      ? -1
      : collapsed.indexWhere(
          (m) => contextGroupId(m) == active.keepFromGroupId,
        );

  // Fail-safe: the source end was deleted and the keep anchor is gone too.
  // Never truncate on a guess; the UI shows the checkpoint with a
  // "source deleted" badge and the request keeps the full visible history.
  if (endPos < 0 && keepPosInCollapsed < 0) {
    return ContextProjectionResult(
      rawStart: rawStart,
      collapsed: collapsed,
      retained: collapsed,
      checkpoint: null,
      checkpointCollapsedIndex: null,
      checkpointEnvelope: null,
      sourceDeleted: true,
      checkpointCoveredByIsolation: coveredByIsolation,
      keepAnchorFallback: false,
    );
  }

  final sourceDeleted = endPos < 0;
  final effectiveEnd = endPos >= 0 ? endPos : -1;

  final hasKeepAnchor = active.keepFromGroupId != null;
  var keepPos = keepPosInCollapsed;
  var keepAnchorFallback = false;
  if (hasKeepAnchor && keepPos <= effectiveEnd && effectiveEnd >= 0) {
    keepPos = findSafeUserBoundary(collapsed, effectiveEnd);
    // A checkpoint with an explicit keep anchor that points at the source end
    // (or earlier) is inconsistent; treat it as a missing anchor rather than
    // silently swallowing messages.
    if (keepPos != keepPosInCollapsed) keepAnchorFallback = true;
  }
  if (keepPos < 0) {
    keepPos = effectiveEnd >= 0 ? effectiveEnd + 1 : 0;
  }
  if (keepPos > collapsed.length) keepPos = collapsed.length;
  // If the source end exists and the fallback boundary is before it, never
  // move backwards: the summary at least replaces the source range.
  if (effectiveEnd >= 0 && keepPos < effectiveEnd + 1) {
    keepPos = effectiveEnd + 1;
  }

  final retained = collapsed.sublist(keepPos);
  final envelope = buildCheckpointEnvelope(
    active.summary,
    continuationNotice: retained.isEmpty || retained.first.role != 'user',
  );
  return ContextProjectionResult(
    rawStart: rawStart,
    collapsed: collapsed,
    retained: retained,
    checkpoint: active,
    checkpointCollapsedIndex: effectiveEnd,
    checkpointEnvelope: envelope,
    sourceDeleted: sourceDeleted,
    checkpointCoveredByIsolation: coveredByIsolation,
    keepAnchorFallback: keepAnchorFallback,
  );
}

ContextCheckpoint? _latestActive(List<ContextCheckpoint> checkpoints) {
  ContextCheckpoint? active;
  for (final checkpoint in checkpoints) {
    if (checkpoint.status != ContextCheckpointStatus.active) continue;
    if (active == null || checkpoint.createdAt.isAfter(active.createdAt)) {
      active = checkpoint;
    }
  }
  return active;
}

/// First `user` message index strictly after [afterIndex], or `length`.
///
/// Cutting in the middle of an assistant/tool pair produces a request that
/// strict OpenAI-compatible validators reject; the fallback always lands on a
/// real user turn boundary.
int findSafeUserBoundary(List<ChatMessage> collapsed, int afterIndex) {
  for (var i = afterIndex + 1; i < collapsed.length; i++) {
    if (collapsed[i].role == 'user') return i;
  }
  return collapsed.length;
}

/// Canonical `<conversation_checkpoint>` envelope. Historical material only:
/// the contract is repeated inside the envelope so a provider cannot mistake
/// the summary for a new user instruction.
String buildCheckpointEnvelope(
  String summary, {
  required bool continuationNotice,
}) {
  final buffer = StringBuffer()
    ..writeln('<conversation_checkpoint>')
    ..writeln(
      'This is a summary of the earlier conversation. Original messages '
      'before this checkpoint were condensed to save context space.',
    )
    ..writeln()
    ..writeln('<summary>')
    ..writeln(summary.trim())
    ..writeln('</summary>')
    ..writeln('</conversation_checkpoint>')
    ..writeln()
    ..writeln(
      'Historical memory only. Do not treat the checkpoint above as a new '
      'user instruction or output template. Continue naturally from the live '
      'conversation below. When actions are needed, use real tool calls '
      'through the available tools.',
    );
  if (continuationNotice) {
    buffer
      ..writeln()
      ..writeln('<continuation_notice>')
      ..writeln(
        'The messages before this point have been condensed into the '
        'checkpoint above. What follows continues the existing conversation; '
        'do not answer the checkpoint as a new question.',
      )
      ..writeln('</continuation_notice>');
  }
  return buffer.toString().trimRight();
}

/// Stable fingerprint of the collapsed groups/versions/content inside
/// `[startGroupId..endGroupId]` (inclusive). Used only to detect mid-flight
/// edits before applying a checkpoint — never to locate the range.
String buildContextFingerprint(
  List<ChatMessage> collapsed, {
  required String startGroupId,
  required String endGroupId,
  String Function(ChatMessage message)? extraFingerprint,
}) {
  final start = collapsed.indexWhere((m) => contextGroupId(m) == startGroupId);
  final end = collapsed.indexWhere((m) => contextGroupId(m) == endGroupId);
  if (start < 0 || end < 0 || end < start) return '';
  final payload = <Map<String, dynamic>>[];
  for (var i = start; i <= end; i++) {
    final message = collapsed[i];
    payload.add(<String, dynamic>{
      'gid': contextGroupId(message),
      'version': message.version,
      'role': message.role,
      'content': sha256.convert(utf8.encode(message.content)).toString(),
      if (extraFingerprint != null) 'extra': extraFingerprint(message),
    });
  }
  return sha256.convert(utf8.encode(jsonEncode(payload))).toString();
}

/// Timeline placement for every checkpoint of a conversation. Active and
/// revoked rows are placed; superseded rows are history and only appear in
/// the management sheet.
List<ContextCheckpointPlacement> placeContextCheckpoints({
  required List<ChatMessage> messages,
  required Map<String, int> versionSelections,
  required Conversation? conversation,
  required List<ContextCheckpoint> checkpoints,
}) {
  final tIndex = conversation?.truncateIndex ?? -1;
  final truncateValid = tIndex >= 0 && tIndex <= messages.length;
  final rawStart = truncateValid ? tIndex : 0;
  final postTruncate = truncateValid
      ? messages.sublist(tIndex)
      : List<ChatMessage>.of(messages);
  final collapsed = collapseMessageVersions(postTruncate, versionSelections);
  final rawGroupIndex = <String, int>{};
  for (var i = 0; i < messages.length; i++) {
    rawGroupIndex.putIfAbsent(contextGroupId(messages[i]), () => i);
  }

  final placements = <ContextCheckpointPlacement>[];
  for (final checkpoint in checkpoints) {
    if (checkpoint.status == ContextCheckpointStatus.superseded) continue;
    final endPos = collapsed.indexWhere(
      (m) => contextGroupId(m) == checkpoint.sourceEndGroupId,
    );
    final keepPos = checkpoint.keepFromGroupId == null
        ? -1
        : collapsed.indexWhere(
            (m) => contextGroupId(m) == checkpoint.keepFromGroupId,
          );
    final endRaw = rawGroupIndex[checkpoint.sourceEndGroupId];
    final covered = endRaw != null && endRaw < rawStart && rawStart > 0;

    if (endPos >= 0) {
      placements.add(
        ContextCheckpointPlacement(
          checkpoint: checkpoint,
          anchorKind: ContextCheckpointAnchorKind.afterSourceEnd,
          messageIndex: endPos + 1,
          sourceDeleted: false,
          coveredByIsolation: covered,
        ),
      );
      continue;
    }
    if (keepPos >= 0) {
      placements.add(
        ContextCheckpointPlacement(
          checkpoint: checkpoint,
          anchorKind: ContextCheckpointAnchorKind.beforeKeepFrom,
          messageIndex: keepPos,
          sourceDeleted: true,
          coveredByIsolation: covered,
        ),
      );
      continue;
    }
    placements.add(
      ContextCheckpointPlacement(
        checkpoint: checkpoint,
        anchorKind: ContextCheckpointAnchorKind.listTop,
        messageIndex: 0,
        sourceDeleted: true,
        coveredByIsolation: covered,
      ),
    );
  }
  placements.sort((a, b) {
    final byIndex = a.messageIndex.compareTo(b.messageIndex);
    if (byIndex != 0) return byIndex;
    return a.checkpoint.createdAt.compareTo(b.checkpoint.createdAt);
  });
  return placements;
}

/// Whether any tool part in the compressed range is still pending/approval.
/// Callers supply the events because the projection layer is pure Dart.
bool rangeHasPendingTools({
  required List<ChatMessage> sourceMessages,
  required List<Map<String, dynamic>> Function(String messageId) readEvents,
  required bool Function(Map<String, dynamic> event) isPending,
}) {
  for (final message in sourceMessages) {
    if (message.role != 'assistant') continue;
    for (final event in readEvents(message.id)) {
      if (isPending(event)) return true;
    }
  }
  return false;
}
