import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'recent_chats_prompts.dart';

/// One directory row of the frozen `<recent_chats>` snapshot.
class RecentChatsEntry {
  const RecentChatsEntry({
    required this.id,
    required this.title,
    required this.date,
    this.digest = '',
    this.partial = false,
  });

  final String id;
  final String title;
  final DateTime date;

  /// Conclusion-level digest of the other conversation. Empty when the only
  /// available material is the title.
  final String digest;

  /// True when [digest] came from an active `ContextCheckpoint` (head-only)
  /// rather than `Conversation.summary` (whole conversation).
  final bool partial;

  String get isoDate {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}

/// Frozen per-conversation snapshot. A device-local, rebuildable cache: it is
/// deliberately NOT part of chat backup (the other device has no provider
/// prefix cache to protect).
class RecentChatsSnapshot {
  const RecentChatsSnapshot({
    required this.conversationId,
    required this.rendered,
    required this.sourceHash,
    required this.builtAt,
    required this.assistantId,
    required this.supportsTools,
    required this.entryCount,
  });

  final String conversationId;

  /// The complete `<recent_chats>` string. Byte-identical for every turn
  /// until a rebuild condition fires.
  final String rendered;

  /// Hash of the participating `(id, digest, digestAt)` tuples. Informational
  /// (diagnostics/tests); [rendered] is the authoritative payload.
  final String sourceHash;

  final DateTime builtAt;
  final String? assistantId;

  /// Whether the target model advertised tools when this snapshot was built.
  /// Switching support must rebuild so a non-tool model is never told about
  /// tools it does not have (fail-closed).
  final bool supportsTools;

  final int entryCount;

  Map<String, dynamic> encode() => <String, dynamic>{
    'conversationId': conversationId,
    'rendered': rendered,
    'sourceHash': sourceHash,
    'builtAtMs': builtAt.millisecondsSinceEpoch,
    'assistantId': assistantId,
    'supportsTools': supportsTools,
    'entryCount': entryCount,
  };

  String encodeToString() => jsonEncode(encode());

  static RecentChatsSnapshot? tryDecode(Object? raw) {
    if (raw is! String) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final conversationId = decoded['conversationId']?.toString() ?? '';
      final rendered = decoded['rendered']?.toString() ?? '';
      if (conversationId.isEmpty || rendered.isEmpty) return null;
      final builtAtMs = decoded['builtAtMs'];
      return RecentChatsSnapshot(
        conversationId: conversationId,
        rendered: rendered,
        sourceHash: decoded['sourceHash']?.toString() ?? '',
        builtAt: DateTime.fromMillisecondsSinceEpoch(
          builtAtMs is int ? builtAtMs : 0,
        ),
        assistantId: decoded['assistantId']?.toString(),
        supportsTools: decoded['supportsTools'] == true,
        entryCount: decoded['entryCount'] is int
            ? decoded['entryCount'] as int
            : 0,
      );
    } catch (_) {
      return null;
    }
  }
}

/// How far the digest pipeline has consumed a conversation.
///
/// Anchors are stable `groupId`s — never raw message counts — so deleting,
/// editing or switching a retry version cannot make the next digest repeat or
/// skip a section (evaluation §1.4/§5.6).
class RecentChatsDigestAnchor {
  const RecentChatsDigestAnchor({
    required this.conversationId,
    this.lastCoveredGroupId,
    this.lastCoveredVersion = 0,
    this.contentHash = '',
    this.digestAt,
    this.manualEditedAt,
  });

  final String conversationId;

  /// Group id of the last message covered by the current digest.
  final String? lastCoveredGroupId;

  /// Version index inside [lastCoveredGroupId] that was covered.
  final int lastCoveredVersion;

  /// Hash of the digest text, used to detect manual/out-of-band edits.
  final String contentHash;

  /// When the digest was last generated (displayed in assistant settings).
  final DateTime? digestAt;

  /// When the user last edited the digest by hand. After a manual edit the
  /// next automatic update must treat the edited text as the previous digest
  /// and wait for enough new material (≥6 messages).
  final DateTime? manualEditedAt;

  RecentChatsDigestAnchor copyWith({
    String? lastCoveredGroupId,
    int? lastCoveredVersion,
    String? contentHash,
    DateTime? digestAt,
    DateTime? manualEditedAt,
  }) => RecentChatsDigestAnchor(
    conversationId: conversationId,
    lastCoveredGroupId: lastCoveredGroupId ?? this.lastCoveredGroupId,
    lastCoveredVersion: lastCoveredVersion ?? this.lastCoveredVersion,
    contentHash: contentHash ?? this.contentHash,
    digestAt: digestAt ?? this.digestAt,
    manualEditedAt: manualEditedAt ?? this.manualEditedAt,
  );

  Map<String, dynamic> encode() => <String, dynamic>{
    'conversationId': conversationId,
    'lastCoveredGroupId': lastCoveredGroupId,
    'lastCoveredVersion': lastCoveredVersion,
    'contentHash': contentHash,
    'digestAtMs': digestAt?.millisecondsSinceEpoch,
    'manualEditedAtMs': manualEditedAt?.millisecondsSinceEpoch,
  };

  String encodeToString() => jsonEncode(encode());

  static RecentChatsDigestAnchor? tryDecode(Object? raw) {
    if (raw is! String) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final conversationId = decoded['conversationId']?.toString() ?? '';
      if (conversationId.isEmpty) return null;
      DateTime? dateOf(String key) {
        final ms = decoded[key];
        return ms is int ? DateTime.fromMillisecondsSinceEpoch(ms) : null;
      }

      return RecentChatsDigestAnchor(
        conversationId: conversationId,
        lastCoveredGroupId: decoded['lastCoveredGroupId']?.toString(),
        lastCoveredVersion: decoded['lastCoveredVersion'] is int
            ? decoded['lastCoveredVersion'] as int
            : 0,
        contentHash: decoded['contentHash']?.toString() ?? '',
        digestAt: dateOf('digestAtMs'),
        manualEditedAt: dateOf('manualEditedAtMs'),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Stable hash of the participating directory rows. Used to make rebuild
/// decisions auditable without diffing the rendered string.
String recentChatsSourceHash(Iterable<RecentChatsEntry> entries) {
  final buffer = StringBuffer();
  for (final entry in entries) {
    buffer
      ..write(entry.id)
      ..write('\u0001')
      ..write(entry.title)
      ..write('\u0001')
      ..write(entry.digest)
      ..write('\u0001')
      ..write(entry.partial ? '1' : '0')
      ..write('\u0002');
  }
  return sha256.convert(utf8.encode(buffer.toString())).toString();
}

/// True when the snapshot must be rebuilt. Anchored on the *cache expiry*
/// concept — the last successful model request plus
/// `cacheExpiryIdleThreshold` — never a wall-clock timer or `updatedAt`.
///
/// Rebuild only when:
/// - no snapshot exists yet,
/// - the assistant changed (reference scope changed),
/// - tool support changed (fail-closed advertisement), or
/// - the provider prefix cache is already cold (≥30 min since the last
///   successful request), so rebuilding cannot destroy a warm prefix.
bool shouldRebuildRecentChatsSnapshot({
  required RecentChatsSnapshot? cached,
  required String? assistantId,
  required bool supportsTools,
  required DateTime? lastSuccessfulRequestAt,
  required DateTime now,
  required Duration cacheExpiryIdleThreshold,
}) {
  if (cached == null) return true;
  if (cached.assistantId != assistantId) return true;
  if (cached.supportsTools != supportsTools) return true;
  if (lastSuccessfulRequestAt != null &&
      now.difference(lastSuccessfulRequestAt) >= cacheExpiryIdleThreshold) {
    return true;
  }
  return false;
}

/// Keeps one oversized digest from dominating the directory budget. Six
/// entries × 300 chars stays close to the documented 350-400 token target.
String clipRecentChatsDigest(String digest, {int maxChars = 300}) {
  final trimmed = digest.trim();
  if (trimmed.length <= maxChars) return trimmed;
  return '${trimmed.substring(0, maxChars)}…';
}

String _escapeXmlText(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

/// Renders the frozen directory exactly as specified in evaluation §5.4.
///
/// Tool names only appear when [supportsTools] is true. A non-tool model gets
/// the static fallback sentence instead — never a promise it cannot keep.
String renderRecentChatsEntries({
  required List<RecentChatsEntry> entries,
  required bool supportsTools,
}) {
  final sb = StringBuffer();
  sb.writeln('<recent_chats>');
  sb.writeln(RecentChatsPrompts.intro);
  sb.writeln(
    supportsTools
        ? RecentChatsPrompts.toolsHint
        : RecentChatsPrompts.noToolsHint,
  );
  sb.writeln();
  for (final entry in entries) {
    final partial = entry.partial ? ' partial="true"' : '';
    sb.writeln(
      '<conversation id="${entry.id}" date="${entry.isoDate}"$partial>',
    );
    sb.writeln('<title>${_escapeXmlText(entry.title.trim())}</title>');
    final digest = clipRecentChatsDigest(entry.digest);
    if (digest.isNotEmpty) {
      sb.writeln('<digest>${_escapeXmlText(digest)}</digest>');
    }
    sb.writeln('</conversation>');
  }
  sb.writeln('</recent_chats>');
  return sb.toString().trimRight();
}

/// Shared "is there enough new material?" contract for the digest pipeline.
///
/// - No text at all (tool-only rounds) is never enough.
/// - After a hand edit the edited text is authoritative until 6 new messages.
/// - A first digest needs at least one full round (user + assistant).
bool shouldSkipDigestForInsufficientMaterial({
  required int meaningfulNewCount,
  required bool hasPreviousDigest,
  required bool manualEdited,
}) {
  if (meaningfulNewCount <= 0) return true;
  if (manualEdited && meaningfulNewCount < 6) return true;
  if (!hasPreviousDigest && meaningfulNewCount < 2) return true;
  return false;
}

/// Whether a digest produced from an earlier snapshot must be discarded.
///
/// The model call can take up to 90 s. While it runs, the user can hand-edit
/// the summary, clear it, or another pipeline can replace it. Writing the
/// stale result would overwrite newer text or clear its manual-edit marker.
bool shouldDiscardDigestWrite({
  required String previousDigest,
  required DateTime? previousManualEditedAt,
  required bool hadAnchor,
  required String? latestSummary,
  required bool latestAnchorExists,
  required DateTime? latestManualEditedAt,
}) {
  if ((latestSummary ?? '').trim() != previousDigest) return true;
  // `clearConversationSummary` deletes the anchor; writing this digest would
  // resurrect a summary the user just cleared.
  if (hadAnchor && !latestAnchorExists) return true;
  return latestManualEditedAt != previousManualEditedAt;
}

/// Resolves where the next digest window starts.
///
/// The stable `lastCoveredGroupId` anchor wins. When [orderedVersions] is
/// supplied, a selected-version change inside the anchored group re-opens
/// that group (only the anchored group is compared; an older regenerated
/// group is outside this contract). Falling back to the legacy raw message
/// count is a ONE-TIME migration path (sidecar lost / restored backup): if
/// the count cannot be mapped onto the collapsed list, rebuild the whole
/// digest instead of skipping a section or starting past the tail.
int resolveDigestStartIndex({
  required List<String> orderedGroupIds,

  /// Selected version of each group, parallel to [orderedGroupIds]. When the
  /// anchored group's selected version changed (regenerate / switch answer),
  /// the old digest covered different text and the group must be read again.
  List<int>? orderedVersions,
  String? lastCoveredGroupId,
  int lastCoveredVersion = 0,
  required int lastSummarizedMessageCount,
}) {
  final anchor = lastCoveredGroupId?.trim() ?? '';
  if (anchor.isNotEmpty) {
    for (var i = orderedGroupIds.length - 1; i >= 0; i--) {
      if (orderedGroupIds[i] != anchor) continue;
      if (orderedVersions != null &&
          i < orderedVersions.length &&
          orderedVersions[i] != lastCoveredVersion) {
        // Re-digest from the changed group. Everything before it is already
        // summarised; the new version and the tail are the new material.
        return i;
      }
      return i + 1;
    }
    // The anchored group was deleted. Rebuild the whole digest: a couple of
    // extra tokens beats silently skipping a section.
    return 0;
  }
  final fallback = lastSummarizedMessageCount < 0
      ? 0
      : lastSummarizedMessageCount;
  if (fallback <= orderedGroupIds.length) return fallback;
  return 0;
}
