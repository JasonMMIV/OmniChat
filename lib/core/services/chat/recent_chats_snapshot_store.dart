import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../logging/flutter_logger.dart';
import 'recent_chats_snapshot.dart';

/// Device-local Hive sidecar for the cross-conversation reference subsystem.
///
/// Two record families share one box:
/// - `snap:<conversationId>` — the frozen `<recent_chats>` snapshot.
/// - `anchor:<conversationId>` — how far the digest has consumed a
///   conversation (`lastCoveredGroupId` + version + content hash).
///
/// Both are machine-derived, rebuildable caches. They are deliberately NOT
/// part of `chats.json` backup/restore: the other device has no provider
/// prefix cache to protect, and restoring stale titles/digests from another
/// installation would leak data the user never restored.
///
/// Precedent: `AgentRunCheckpointStore` (conversation-keyed Hive sidecar).
class RecentChatsSnapshotStore {
  RecentChatsSnapshotStore({this._boxName = defaultBoxName});

  static final RecentChatsSnapshotStore instance = RecentChatsSnapshotStore();

  static const String defaultBoxName = 'recent_chats_v1';

  static String _snapshotKey(String conversationId) => 'snap:$conversationId';

  static String _anchorKey(String conversationId) => 'anchor:$conversationId';

  final String _boxName;
  Box<dynamic>? _box;
  Future<Box<dynamic>>? _opening;

  String get boxName => _boxName;

  Future<Box<dynamic>> _ensureBox() async {
    final existing = _box;
    if (existing != null && existing.isOpen) return existing;

    final opening = _opening;
    if (opening != null) return opening;

    final future = Hive.openBox<dynamic>(_boxName);
    _opening = future;
    try {
      final box = await future;
      _box = box;
      return box;
    } finally {
      _opening = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Snapshots
  // ---------------------------------------------------------------------------

  Future<RecentChatsSnapshot?> loadSnapshot(String conversationId) async {
    final box = await _ensureBox();
    final key = _snapshotKey(conversationId);
    final raw = box.get(key);
    if (raw == null) return null;
    final snapshot = RecentChatsSnapshot.tryDecode(raw);
    if (snapshot == null) {
      await box.delete(key);
      FlutterLogger.log(
        'Discarded corrupt recent-chats snapshot for $conversationId.',
        tag: 'recent-chats',
      );
    }
    return snapshot;
  }

  Future<void> saveSnapshot(RecentChatsSnapshot snapshot) async {
    final box = await _ensureBox();
    await box.put(
      _snapshotKey(snapshot.conversationId),
      snapshot.encodeToString(),
    );
  }

  Future<void> deleteSnapshot(String conversationId) async {
    final box = await _ensureBox();
    await box.delete(_snapshotKey(conversationId));
  }

  /// Purges every snapshot belonging to [assistantId]. The assistant-settings
  /// "clear reference snapshots" action uses this; digest anchors stay intact
  /// because they describe digest coverage, not the frozen directory.
  Future<int> deleteSnapshotsForAssistant(String assistantId) async {
    final box = await _ensureBox();
    final doomed = <dynamic>[];
    for (final key in box.keys) {
      final keyString = key.toString();
      if (!keyString.startsWith('snap:')) continue;
      final raw = box.get(key);
      final snapshot = RecentChatsSnapshot.tryDecode(raw);
      if (snapshot == null || snapshot.assistantId == assistantId) {
        doomed.add(key);
      }
    }
    for (final key in doomed) {
      await box.delete(key);
    }
    return doomed.length;
  }

  // ---------------------------------------------------------------------------
  // Digest anchors
  // ---------------------------------------------------------------------------

  Future<RecentChatsDigestAnchor?> loadAnchor(String conversationId) async {
    final box = await _ensureBox();
    final key = _anchorKey(conversationId);
    final raw = box.get(key);
    if (raw == null) return null;
    final anchor = RecentChatsDigestAnchor.tryDecode(raw);
    if (anchor == null) {
      await box.delete(key);
      FlutterLogger.log(
        'Discarded corrupt recent-chats digest anchor for $conversationId.',
        tag: 'recent-chats',
      );
    }
    return anchor;
  }

  Future<void> saveAnchor(RecentChatsDigestAnchor anchor) async {
    final box = await _ensureBox();
    await box.put(_anchorKey(anchor.conversationId), anchor.encodeToString());
  }

  Future<void> deleteAnchor(String conversationId) async {
    final box = await _ensureBox();
    await box.delete(_anchorKey(conversationId));
  }

  // ---------------------------------------------------------------------------
  // Lifecycle
  // ---------------------------------------------------------------------------

  /// Removes everything. Called by `_afterClearRows` (full reset and backup
  /// restore) so a restored conversation can never inherit the previous
  /// installation's titles or digests.
  Future<void> clearAll() async {
    final box = await _ensureBox();
    await box.clear();
  }

  /// Removes both records for one conversation (`deleteConversation`).
  Future<void> deleteConversation(String conversationId) async {
    final box = await _ensureBox();
    await box.delete(_snapshotKey(conversationId));
    await box.delete(_anchorKey(conversationId));
  }

  Future<void> close() async {
    final box = _box;
    _box = null;
    if (box != null && box.isOpen) {
      await box.close();
    }
  }

  @visibleForTesting
  Future<void> debugReset() async {
    await close();
    try {
      await Hive.deleteBoxFromDisk(_boxName);
    } catch (_) {}
  }
}
