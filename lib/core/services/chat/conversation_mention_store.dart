import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../logging/flutter_logger.dart';
import 'conversation_mentions.dart';

/// Device-local Hive sidecar for the `@conv:` reference ids.
///
/// One record per user message: `ref:<messageId>` → JSON list of
/// `{id, label}`. The id is resolved when the message is sent, so a later
/// rename (or a title collision that changes) no longer loses the reference.
/// The label is kept so the old token can still be stripped from the prompt.
///
/// Not part of `chats.json` backup/restore, same as the recent-chats sidecar:
/// it is rebuildable from the message text whenever titles did not change, and
/// a stale reference restored from another installation would point at a
/// conversation this device never received.
///
/// Precedent: `RecentChatsSnapshotStore`.
class ConversationMentionStore {
  ConversationMentionStore({this._boxName = defaultBoxName});

  static final ConversationMentionStore instance = ConversationMentionStore();

  static const String defaultBoxName = 'conversation_mentions_v1';

  static String _key(String messageId) => 'ref:$messageId';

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

  /// Frozen references for one message. Missing or corrupt entries yield an
  /// empty list, which makes the caller fall back to live title resolution.
  /// The box, or null when Hive is not available (unit tests, broken disk).
  /// References are an aid: a missing sidecar falls back to title resolution.
  Future<Box<dynamic>?> _tryEnsureBox() async {
    try {
      return await _ensureBox();
    } catch (e) {
      FlutterLogger.log(
        'conversation-mention sidecar unavailable: $e',
        tag: 'conversation-mentions',
      );
      return null;
    }
  }

  Future<List<FrozenConversationMention>> load(String messageId) async {
    final box = await _tryEnsureBox();
    if (box == null) return const <FrozenConversationMention>[];
    final key = _key(messageId);
    final raw = box.get(key);
    final parsed = _decode(raw);
    if (parsed == null) {
      if (raw != null) {
        await box.delete(key);
        FlutterLogger.log(
          'Discarded corrupt conversation-mention refs for $messageId.',
          tag: 'conversation-mentions',
        );
      }
      return const <FrozenConversationMention>[];
    }
    return parsed;
  }

  /// Loads every entry in one box pass; ids without a record are absent.
  Future<Map<String, List<FrozenConversationMention>>> loadMany(
    Iterable<String> messageIds,
  ) async {
    final ids = <String>{
      for (final id in messageIds)
        if (id.isNotEmpty) id,
    };
    if (ids.isEmpty) return const <String, List<FrozenConversationMention>>{};
    final box = await _tryEnsureBox();
    if (box == null) return const <String, List<FrozenConversationMention>>{};
    final out = <String, List<FrozenConversationMention>>{};
    for (final id in ids) {
      final parsed = _decode(box.get(_key(id)));
      if (parsed == null || parsed.isEmpty) continue;
      out[id] = parsed;
    }
    return out;
  }

  Future<void> save(
    String messageId,
    List<FrozenConversationMention> refs,
  ) async {
    if (messageId.isEmpty || refs.isEmpty) return;
    final box = await _tryEnsureBox();
    if (box == null) return;
    await box.put(
      _key(messageId),
      jsonEncode(<Map<String, dynamic>>[
        for (final ref in refs) ref.toJson(),
      ]),
    );
  }

  Future<void> deleteForMessage(String messageId) async {
    if (messageId.isEmpty) return;
    final box = await _tryEnsureBox();
    if (box == null) return;
    await box.delete(_key(messageId));
  }

  Future<void> deleteForMessages(Iterable<String> messageIds) async {
    final ids = <String>[
      for (final id in messageIds)
        if (id.isNotEmpty) id,
    ];
    if (ids.isEmpty) return;
    final box = await _tryEnsureBox();
    if (box == null) return;
    await box.deleteAll(<String>[for (final id in ids) _key(id)]);
  }

  /// Removes everything (full reset / backup restore).
  Future<void> clearAll() async {
    final box = await _tryEnsureBox();
    if (box == null) return;
    await box.clear();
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

  static List<FrozenConversationMention>? _decode(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      final out = <FrozenConversationMention>[];
      for (final item in decoded) {
        if (item is! Map) continue;
        final id = item['id'];
        final label = item['label'];
        if (id is! String || id.isEmpty) continue;
        out.add(
          FrozenConversationMention(
            id: id,
            label: label is String && label.isNotEmpty ? label : id,
          ),
        );
      }
      return out;
    } catch (_) {
      return null;
    }
  }
}
