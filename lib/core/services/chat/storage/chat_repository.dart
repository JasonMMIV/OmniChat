import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../models/answer_review.dart';
import '../../../models/chat_message.dart';
import '../../../models/context_checkpoint.dart';
import '../../../models/conversation.dart';
import '../../../models/file_record.dart';
import '../../../models/workspace_config.dart';
import 'app_database.dart';
import 'message_part_codec.dart';
import 'video_part_row.dart';
import '../todo_models.dart';

/// Thrown when a mature database contains a part that violates the replay
/// contract (for example a `completed` row with null content). Never repaired
/// silently.
class ChatStorageCorruptionException implements Exception {
  const ChatStorageCorruptionException(this.message);

  final String message;

  @override
  String toString() => 'ChatStorageCorruptionException: $message';
}

/// Typed repository over `chat_v2.sqlite`. Every multi-row mutation runs in a
/// transaction; children cascade from `conversations`.
class ChatRepository {
  ChatRepository(this.db);

  final AppDatabase db;

  // ---------------------------------------------------------------------------
  // Conversations
  // ---------------------------------------------------------------------------

  Future<List<Conversation>> listConversations() async {
    final rows = await (db.select(
      db.conversationRows,
    )..orderBy([(t) => OrderingTerm.desc(t.updatedAtMs)])).get();
    final idsByConversation = await _messageIdsByConversation();
    return [
      for (final row in rows)
        _conversationFromRow(
          row,
          idsByConversation[row.id] ?? const <String>[],
        ),
    ];
  }

  Future<Conversation?> getConversation(String id) async {
    final row = await (db.select(
      db.conversationRows,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    if (row == null) return null;
    final ids = await messageIdsFor(id);
    return _conversationFromRow(row, ids);
  }

  Future<List<String>> messageIdsFor(String conversationId) async {
    final query = db.selectOnly(db.messageRows)
      ..addColumns([db.messageRows.id])
      ..where(db.messageRows.conversationId.equals(conversationId))
      ..orderBy([OrderingTerm.asc(db.messageRows.ordinal)]);
    final rows = await query.get();
    return [
      for (final row in rows)
        if (row.read(db.messageRows.id) != null) row.read(db.messageRows.id)!,
    ];
  }

  Future<Map<String, List<String>>> _messageIdsByConversation() async {
    final query = db.selectOnly(db.messageRows)
      ..addColumns([
        db.messageRows.id,
        db.messageRows.conversationId,
        db.messageRows.ordinal,
      ])
      ..orderBy([
        OrderingTerm.asc(db.messageRows.conversationId),
        OrderingTerm.asc(db.messageRows.ordinal),
      ]);
    final rows = await query.get();
    final result = <String, List<String>>{};
    for (final row in rows) {
      final conversationId = row.read(db.messageRows.conversationId);
      final id = row.read(db.messageRows.id);
      if (conversationId == null || id == null) continue;
      (result[conversationId] ??= <String>[]).add(id);
    }
    return result;
  }

  /// Inserts or updates a conversation. [isRecovered] is only written when
  /// explicitly supplied, so a generic save of a recovered conversation does
  /// not clear the recovery flag (deferred review R4).
  Future<void> upsertConversation(
    Conversation conversation, {
    bool? isRecovered,
  }) async {
    final row = _conversationRow(conversation, isRecovered ?? false);
    final companion = ConversationRowsCompanion(
      id: Value(row.id),
      title: Value(row.title),
      createdAtMs: Value(row.createdAtMs),
      updatedAtMs: Value(row.updatedAtMs),
      assistantId: Value(row.assistantId),
      isPinned: Value(row.isPinned),
      truncateIndex: Value(row.truncateIndex),
      compactBeforeIndex: Value(row.compactBeforeIndex),
      summary: Value(row.summary),
      lastSummarizedMessageCount: Value(row.lastSummarizedMessageCount),
      mcpServerIdsJson: Value(row.mcpServerIdsJson),
      versionSelectionsJson: Value(row.versionSelectionsJson),
      isRecovered: isRecovered == null
          ? const Value.absent()
          : Value(isRecovered),
    );
    await db.into(db.conversationRows).insertOnConflictUpdate(companion);
  }

  Future<void> renameConversation(String id, String title) async {
    await (db.update(db.conversationRows)..where((t) => t.id.equals(id))).write(
      ConversationRowsCompanion(
        title: Value(title),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> setConversationPinned(String id, bool pinned) async {
    await (db.update(db.conversationRows)..where((t) => t.id.equals(id))).write(
      ConversationRowsCompanion(isPinned: Value(pinned)),
    );
  }

  Future<void> setConversationAssistant(String id, String? assistantId) async {
    await (db.update(db.conversationRows)..where((t) => t.id.equals(id))).write(
      ConversationRowsCompanion(
        assistantId: Value(assistantId),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> setConversationMcpServers(
    String id,
    List<String> serverIds,
  ) async {
    await (db.update(db.conversationRows)..where((t) => t.id.equals(id))).write(
      ConversationRowsCompanion(
        mcpServerIdsJson: Value(jsonEncode(serverIds)),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> setConversationSummary(
    String id,
    String? summary,
    int lastSummarizedMessageCount,
  ) async {
    await (db.update(db.conversationRows)..where((t) => t.id.equals(id))).write(
      ConversationRowsCompanion(
        summary: Value(summary),
        lastSummarizedMessageCount: Value(lastSummarizedMessageCount),
      ),
    );
  }

  Future<void> setConversationIndexes(
    String id, {
    required int truncateIndex,
    required int compactBeforeIndex,
  }) async {
    await (db.update(db.conversationRows)..where((t) => t.id.equals(id))).write(
      ConversationRowsCompanion(
        truncateIndex: Value(truncateIndex),
        compactBeforeIndex: Value(compactBeforeIndex),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<void> setVersionSelections(
    String conversationId,
    Map<String, int> selections,
  ) async {
    await (db.update(
      db.conversationRows,
    )..where((t) => t.id.equals(conversationId))).write(
      ConversationRowsCompanion(
        versionSelectionsJson: Value(jsonEncode(selections)),
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  Future<int> deleteConversation(String id) async {
    return (db.delete(db.conversationRows)..where((t) => t.id.equals(id))).go();
  }

  Future<int> deleteConversations(Iterable<String> ids) async {
    final unique = ids.where((id) => id.isNotEmpty).toSet().toList();
    if (unique.isEmpty) return 0;
    return db.transaction(() async {
      var deleted = 0;
      for (final id in unique) {
        deleted += await deleteConversation(id);
      }
      return deleted;
    });
  }

  // ---------------------------------------------------------------------------
  // Messages
  // ---------------------------------------------------------------------------

  Future<List<ChatMessage>> getMessages(String conversationId) async {
    final rows =
        await (db.select(db.messageRows)
              ..where((t) => t.conversationId.equals(conversationId))
              ..orderBy([(t) => OrderingTerm.asc(t.ordinal)]))
            .get();
    return rows.map(_messageFromRow).toList();
  }

  Future<ChatMessage?> getMessage(String id) async {
    final row = await (db.select(
      db.messageRows,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
    return row == null ? null : _messageFromRow(row);
  }

  /// Lightweight read for the cross-conversation reference tools.
  ///
  /// Reads only the `messages` table (no message_parts / tool bodies) and
  /// never marks the conversation as loaded in the facade cache. The caller
  /// applies `versionSelections` through the shared collapse helper.
  Future<List<ChatMessage>> readMessagesForReference(String conversationId) =>
      getMessages(conversationId);

  /// Narrow content scan over the messages of [conversationIds].
  ///
  /// [query] is matched literally (case-insensitive for ASCII via
  /// SQLite `instr`); no wildcard expansion happens. The result is a
  /// candidate set only: the caller filters old retry versions against the
  /// conversation's `versionSelections`, re-checks the sanitised text (raw
  /// rows can contain reasoning blocks or local paths), and then applies its
  /// own limit.
  Future<List<ChatMessage>> searchMessagesForReference({
    required List<String> conversationIds,
    required String query,
    required int limit,
  }) async {
    if (conversationIds.isEmpty || limit <= 0) return const <ChatMessage>[];
    final placeholders = List<String>.filled(
      conversationIds.length,
      '?',
    ).join(',');
    final rows = await db
        .customSelect(
          'SELECT id FROM messages WHERE conversation_id IN ($placeholders) '
          r"AND instr(lower(content), lower(?)) > 0 "
          'ORDER BY timestamp DESC LIMIT ?',
          variables: <Variable<Object>>[
            for (final id in conversationIds) Variable<String>(id),
            Variable<String>(query),
            Variable<int>(limit),
          ],
        )
        .get();
    final ids = <String>[for (final row in rows) row.read<String>('id')];
    if (ids.isEmpty) return const <ChatMessage>[];
    final messageRows = await (db.select(
      db.messageRows,
    )..where((t) => t.id.isIn(ids))).get();
    final byId = <String, MessageRow>{
      for (final row in messageRows) row.id: row,
    };
    return <ChatMessage>[
      for (final id in ids)
        if (byId[id] != null) _messageFromRow(byId[id]!),
    ];
  }

  /// Every message in the database ordered by conversation and ordinal. The
  /// storage facade uses this once at startup to preserve the synchronous
  /// `getMessages` API while never loading tool bodies eagerly.
  /// Contents that can reference upload files. The SQL filter avoids loading
  /// ordinary message bodies just to run orphan-upload cleanup.
  Future<List<String>> attachmentBearingMessageContents() async {
    final rows = await db
        .customSelect(
          "SELECT content FROM messages WHERE content LIKE ? "
          "OR content LIKE ?",
          variables: <Variable<Object>>[
            const Variable<String>('%[image:%'),
            const Variable<String>('%[file:%'),
          ],
        )
        .get();
    return [for (final row in rows) row.read<String>('content')];
  }

  Future<List<ChatMessage>> allMessages() async {
    final rows =
        await (db.select(db.messageRows)..orderBy([
              (t) => OrderingTerm.asc(t.conversationId),
              (t) => OrderingTerm.asc(t.ordinal),
            ]))
            .get();
    return rows.map(_messageFromRow).toList();
  }

  /// Restores a conversation and its messages in one transaction. Messages
  /// whose conversation id differs are attached to the restored conversation
  /// (a backup can carry a stale id), and rows no longer present are removed.
  Future<void> restoreConversation(
    Conversation conversation,
    List<ChatMessage> messages,
  ) async {
    await db.transaction(() async {
      await upsertConversation(conversation);
      final keep = messages.map((m) => m.id).toSet();
      final existing = await (db.select(
        db.messageRows,
      )..where((t) => t.conversationId.equals(conversation.id))).get();
      for (final row in existing) {
        if (keep.contains(row.id)) continue;
        await (db.delete(
          db.messageRows,
        )..where((t) => t.id.equals(row.id))).go();
      }
      for (var i = 0; i < messages.length; i++) {
        final message = messages[i].conversationId == conversation.id
            ? messages[i]
            : messages[i].copyWith(conversationId: conversation.id);
        await _insertMessage(message, i);
      }
    });
  }

  Future<int> messageCount(String conversationId) async {
    final row = await db
        .customSelect(
          'SELECT COUNT(*) AS c FROM messages WHERE conversation_id = ?',
          variables: [Variable.withString(conversationId)],
        )
        .getSingle();
    return row.read<int>('c');
  }

  /// Appends a message at `max(ordinal)+1` and touches the conversation in one
  /// transaction.
  Future<ChatMessage> appendMessage(
    ChatMessage message, {
    bool touchConversation = true,
  }) async {
    return db.transaction(() async {
      final next = await _nextOrdinal(message.conversationId);
      await _insertMessage(message, next);
      if (touchConversation) {
        await _touchConversation(message.conversationId);
      }
      return message;
    });
  }

  /// Import path: explicit ordinal and no `updated_at` bump.
  Future<void> insertMessageAt(ChatMessage message, int ordinal) async {
    await _insertMessage(message, ordinal);
  }

  /// Moves [messageId] immediately before [beforeMessageId] in conversation
  /// order (steering echo reflow, turn-queue plan F15).
  ///
  /// Rebuilds the ordinal sequence instead of swapping two values so the
  /// operation is idempotent and correct even when other rows sit between the
  /// two messages. `UNIQUE(conversation_id, ordinal)` is respected with the
  /// same two-phase renumber trick as [_renumberMessages].
  Future<bool> moveMessageBefore({
    required String conversationId,
    required String messageId,
    required String beforeMessageId,
  }) async {
    if (messageId == beforeMessageId) return false;
    return db.transaction(() async {
      final rows =
          await (db.select(db.messageRows)
                ..where((t) => t.conversationId.equals(conversationId))
                ..orderBy([(t) => OrderingTerm.asc(t.ordinal)]))
              .get();
      final ids = <String>[for (final row in rows) row.id];
      final from = ids.indexOf(messageId);
      final to = ids.indexOf(beforeMessageId);
      if (from < 0 || to < 0) return false;
      if (from < to) return true; // already before the target — idempotent

      ids.removeAt(from);
      ids.insert(to, messageId);

      // Park everything on negative ordinals first so the unique index can
      // never collide mid-update, then assign the canonical 0..n-1 range.
      for (var i = 0; i < ids.length; i++) {
        await (db.update(db.messageRows)..where((t) => t.id.equals(ids[i])))
            .write(MessageRowsCompanion(ordinal: Value(-1 - i)));
      }
      for (var i = 0; i < ids.length; i++) {
        await (db.update(db.messageRows)..where((t) => t.id.equals(ids[i])))
            .write(MessageRowsCompanion(ordinal: Value(i)));
      }
      return true;
    });
  }

  Future<void> updateMessage(
    String messageId, {
    String? content,
    int? totalTokens,
    int? promptTokens,
    int? completionTokens,
    int? cachedTokens,
    bool? isStreaming,
    String? reasoningText,
    DateTime? reasoningStartAt,
    DateTime? reasoningFinishedAt,
    DateTime? processFinishedAt,
    DateTime? processStartedAt,
    String? translation,
    String? reasoningSegmentsJson,
    String? aiTeamProposalsJson,
  }) async {
    final companion = MessageRowsCompanion(
      content: content == null ? const Value.absent() : Value(content),
      totalTokens: totalTokens == null
          ? const Value.absent()
          : Value(totalTokens),
      promptTokens: promptTokens == null
          ? const Value.absent()
          : Value(promptTokens),
      completionTokens: completionTokens == null
          ? const Value.absent()
          : Value(completionTokens),
      cachedTokens: cachedTokens == null
          ? const Value.absent()
          : Value(cachedTokens),
      isStreaming: isStreaming == null
          ? const Value.absent()
          : Value(isStreaming),
      reasoningText: reasoningText == null
          ? const Value.absent()
          : Value(reasoningText),
      reasoningStartAtMs: reasoningStartAt == null
          ? const Value.absent()
          : Value(reasoningStartAt.millisecondsSinceEpoch),
      reasoningFinishedAtMs: reasoningFinishedAt == null
          ? const Value.absent()
          : Value(reasoningFinishedAt.millisecondsSinceEpoch),
      processFinishedAtMs: processFinishedAt == null
          ? const Value.absent()
          : Value(processFinishedAt.millisecondsSinceEpoch),
      processStartedAtMs: processStartedAt == null
          ? const Value.absent()
          : Value(processStartedAt.millisecondsSinceEpoch),
      translation: translation == null
          ? const Value.absent()
          : Value(translation),
      reasoningSegmentsJson: reasoningSegmentsJson == null
          ? const Value.absent()
          : Value(reasoningSegmentsJson),
      aiTeamProposalsJson: aiTeamProposalsJson == null
          ? const Value.absent()
          : Value(aiTeamProposalsJson),
    );
    await (db.update(
      db.messageRows,
    )..where((t) => t.id.equals(messageId))).write(companion);
  }

  /// Deletes one version of a message group, moves a remaining version into the
  /// removed slot, renumbers contiguously, and clamps both conversation
  /// indices in one transaction.
  Future<bool> deleteMessage(String messageId) async {
    return db.transaction(() async {
      final row = await (db.select(
        db.messageRows,
      )..where((t) => t.id.equals(messageId))).getSingleOrNull();
      if (row == null) return false;

      final conversationId = row.conversationId;
      final ids = await messageIdsFor(conversationId);
      final removedIndex = ids.indexOf(messageId);
      final groupId = row.groupId ?? row.id;

      await (db.delete(
        db.messageRows,
      )..where((t) => t.id.equals(messageId))).go();

      var finalIds = List<String>.of(ids)..remove(messageId);
      // Only promote a remaining version that sits at or after the removed
      // slot. An earlier version must never jump across an intervening reply
      // in a non-contiguous group (deferred review R1).
      if (removedIndex >= 0 && removedIndex < finalIds.length) {
        for (var i = removedIndex; i < finalIds.length; i++) {
          final candidate = finalIds[i];
          final candidateRow = await (db.select(
            db.messageRows,
          )..where((t) => t.id.equals(candidate))).getSingleOrNull();
          if (candidateRow == null) continue;
          if ((candidateRow.groupId ?? candidateRow.id) != groupId) continue;
          finalIds.removeAt(i);
          finalIds.insert(removedIndex, candidate);
          break;
        }
      }

      await _renumberMessages(conversationId, finalIds);

      final conversation = await (db.select(
        db.conversationRows,
      )..where((t) => t.id.equals(conversationId))).getSingleOrNull();
      if (conversation != null) {
        final count = finalIds.length;
        final newTruncate = _clampIndex(
          conversation.truncateIndex,
          removedIndex,
          count,
        );
        final newCompact = _clampIndex(
          conversation.compactBeforeIndex,
          removedIndex,
          count,
        );
        // A selection pointing at the deleted version must not survive it
        // (deferred review R2): choose the nearest lower remaining version,
        // then the nearest higher, then clear the group entry.
        final selections = decodeIntMap(conversation.versionSelectionsJson);
        if (selections.containsKey(groupId)) {
          final remaining =
              await (db.select(db.messageRows)..where(
                    (t) =>
                        t.conversationId.equals(conversationId) &
                        (t.groupId.equals(groupId) |
                            (t.groupId.isNull() & t.id.equals(groupId))),
                  ))
                  .get();
          if (remaining.isEmpty) {
            selections.remove(groupId);
          } else if (selections[groupId] == row.version) {
            final lower =
                remaining
                    .where((candidate) => candidate.version < row.version)
                    .toList()
                  ..sort((a, b) => b.version.compareTo(a.version));
            final higher =
                remaining
                    .where((candidate) => candidate.version > row.version)
                    .toList()
                  ..sort((a, b) => a.version.compareTo(b.version));
            selections[groupId] =
                (lower.isNotEmpty ? lower.first : higher.first).version;
          }
        }
        await (db.update(
          db.conversationRows,
        )..where((t) => t.id.equals(conversationId))).write(
          ConversationRowsCompanion(
            truncateIndex: Value(newTruncate),
            compactBeforeIndex: Value(newCompact),
            versionSelectionsJson: Value(jsonEncode(selections)),
          ),
        );
      }
      return true;
    });
  }

  Future<void> appendMessageVersion({
    required String groupId,
    required ChatMessage message,
  }) async {
    await db.transaction(() async {
      final next = await _nextOrdinal(message.conversationId);
      // The caller's group id is authoritative; a message carrying a null or
      // different group id must not land outside the requested group (R3).
      final normalized = message.groupId == groupId
          ? message
          : message.copyWith(groupId: groupId);
      await _insertMessage(normalized, next);
      final conversation = await (db.select(
        db.conversationRows,
      )..where((t) => t.id.equals(message.conversationId))).getSingleOrNull();
      if (conversation != null) {
        final selections = decodeIntMap(conversation.versionSelectionsJson);
        selections[groupId] = normalized.version;
        await (db.update(
          db.conversationRows,
        )..where((t) => t.id.equals(message.conversationId))).write(
          ConversationRowsCompanion(
            versionSelectionsJson: Value(jsonEncode(selections)),
            updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Tool parts (message_parts)
  // ---------------------------------------------------------------------------

  /// Mirrors `ChatService.upsertToolEvent` on top of independently addressable
  /// rows: id match first, then the first `pending` same-name placeholder.
  /// Interrupted/denied rows are never reused by the no-id fallback.
  /// Ordinal of the single review row. Kept far above tool ordinals so tool
  /// rewrites (`replaceToolEvents`) never collide with it and review always
  /// sorts last.
  static const int answerReviewPartOrdinal = 1000000000;

  /// Inserts or updates the single `kind='answer_review'` row for a message.
  /// [draft] is only required on the first write; later metadata updates may
  /// pass null to keep the stored draft.
  Future<MessagePartRow> upsertAnswerReviewPart({
    required String messageId,
    required AnswerReviewReport report,
    required String status,
    String? draft,
  }) async {
    assert(
      status == kPartStatusPending ||
          status == kPartStatusCompleted ||
          status == kPartStatusInterrupted,
      'invalid answer-review status: $status',
    );
    final now = DateTime.now().millisecondsSinceEpoch;
    // The draft is UI/export-only and never replayed to the model, so there
    // is no character cap: store the complete text. `draftTruncated` is kept
    // only for legacy rows written before the cap was removed.
    final content = draft;
    final metadata = canonicalJsonEncode(
      report
          .copyWith(
            draftChars: draft?.length ?? report.draftChars,
            draftTruncated: report.draftTruncated,
          )
          .toJson(),
    );
    // The schema forbids `completed` without content. If the first
    // (reviewing) write was lost, a terminal write without a draft must not
    // throw and silently lose the card; store it as interrupted instead.
    final insertStatus = status == kPartStatusCompleted && content == null
        ? kPartStatusInterrupted
        : status;

    return db.transaction(() async {
      final existing =
          await (db.select(db.messageParts)
                ..where(
                  (t) =>
                      t.messageId.equals(messageId) &
                      t.kind.equals(kAnswerReviewPartKind),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.ordinal)])
                ..limit(1))
              .getSingleOrNull();

      if (existing != null) {
        await (db.update(
          db.messageParts,
        )..where((t) => t.partId.equals(existing.partId))).write(
          MessagePartsCompanion(
            content: content == null ? const Value.absent() : Value(content),
            status: Value(status),
            metadataJson: Value(metadata),
            updatedAtMs: Value(now),
          ),
        );
        return (await (db.select(
          db.messageParts,
        )..where((t) => t.partId.equals(existing.partId))).getSingle());
      }

      final partId = await db
          .into(db.messageParts)
          .insert(
            MessagePartsCompanion.insert(
              messageId: messageId,
              ordinal: answerReviewPartOrdinal,
              kind: kAnswerReviewPartKind,
              content: Value(content),
              status: Value(insertStatus),
              metadataJson: Value(metadata),
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );
      return (await (db.select(
        db.messageParts,
      )..where((t) => t.partId.equals(partId))).getSingle());
    });
  }

  /// All review rows for a bounded set of messages (one row per message).
  Future<List<MessagePartRow>> getAnswerReviewParts(
    Iterable<String> messageIds,
  ) async {
    final ids = messageIds.where((id) => id.isNotEmpty).toSet().toList();
    final result = <MessagePartRow>[];
    for (var start = 0; start < ids.length; start += 500) {
      final chunk = ids.sublist(
        start,
        start + 500 > ids.length ? ids.length : start + 500,
      );
      final rows =
          await (db.select(db.messageParts)
                ..where(
                  (t) =>
                      t.messageId.isIn(chunk) &
                      t.kind.equals(kAnswerReviewPartKind),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.messageId)]))
              .get();
      result.addAll(rows);
    }
    return result;
  }

  Future<MessagePartRow?> getAnswerReviewPart(String messageId) async {
    return (db.select(db.messageParts)
          ..where(
            (t) =>
                t.messageId.equals(messageId) &
                t.kind.equals(kAnswerReviewPartKind),
          )
          ..limit(1))
        .getSingleOrNull();
  }

  Future<MessagePartRow> upsertToolEvent({
    required String assistantMessageId,
    required String id,
    required String name,
    required Map<String, dynamic> arguments,
    String? content,
    String? approvalState,
    Map<String, dynamic>? extras,
  }) async {
    return db.transaction(() async {
      final cleanId = id.trim();
      MessagePartRow? existing;

      if (cleanId.isNotEmpty) {
        existing =
            await (db.select(db.messageParts)
                  ..where(
                    (t) =>
                        t.messageId.equals(assistantMessageId) &
                        t.toolCallId.equals(cleanId),
                  )
                  ..orderBy([(t) => OrderingTerm.asc(t.ordinal)])
                  ..limit(1))
                .getSingleOrNull();
      }
      existing ??=
          await (db.select(db.messageParts)
                ..where(
                  (t) =>
                      t.messageId.equals(assistantMessageId) &
                      t.toolName.equals(name) &
                      t.status.equals(kPartStatusPending) &
                      (t.content.isNull() | t.content.equals('')),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.ordinal)])
                ..limit(1))
              .getSingleOrNull();

      final now = DateTime.now().millisecondsSinceEpoch;
      final resolvedApproval = normalizeApprovalState(
        approvalState ?? existing?.approvalState,
      );
      final existingMetadata = decodeJsonMap(existing?.metadataJson)
        ..remove('legacyKeys')
        ..remove('legacyArguments')
        ..remove('legacyContentSerialized');

      final mergedMetadata = <String, dynamic>{...existingMetadata};
      if (extras != null) {
        for (final key in kPreservedToolEventExtraKeys) {
          final value = extras[key];
          if (value == null) continue;
          mergedMetadata[key] = value;
        }
      }
      for (final key in kToolEventColumnKeys) {
        mergedMetadata.remove(key);
      }

      // Preserve the no-id placeholder's id when the incoming upsert has none,
      // so a later id-aware result lands on the same row.
      final resolvedId = cleanId.isNotEmpty
          ? cleanId
          : (existing?.toolCallId ?? '');
      final status = deriveRuntimeToolPartStatus(
        approvalState: resolvedApproval,
        content: content,
      );

      if (existing != null) {
        await (db.update(
          db.messageParts,
        )..where((t) => t.partId.equals(existing!.partId))).write(
          MessagePartsCompanion(
            toolCallId: Value(resolvedId.isEmpty ? null : resolvedId),
            toolName: Value(name),
            argumentsJson: Value(canonicalJsonEncode(arguments)),
            content: Value(content),
            status: Value(status),
            approvalState: Value(resolvedApproval),
            metadataJson: Value(
              mergedMetadata.isEmpty
                  ? null
                  : canonicalJsonEncode(mergedMetadata),
            ),
            updatedAtMs: Value(now),
          ),
        );
        return (await (db.select(
          db.messageParts,
        )..where((t) => t.partId.equals(existing!.partId))).getSingle());
      }

      final nextOrdinal = await _nextPartOrdinal(assistantMessageId);
      final partId = await db
          .into(db.messageParts)
          .insert(
            MessagePartsCompanion.insert(
              messageId: assistantMessageId,
              ordinal: nextOrdinal,
              kind: kToolPartKind,
              toolCallId: Value(resolvedId.isEmpty ? null : resolvedId),
              toolName: Value(name),
              argumentsJson: Value(canonicalJsonEncode(arguments)),
              content: Value(content),
              status: Value(status),
              approvalState: Value(resolvedApproval),
              metadataJson: Value(
                mergedMetadata.isEmpty
                    ? null
                    : canonicalJsonEncode(mergedMetadata),
              ),
              createdAtMs: now,
              updatedAtMs: now,
            ),
          );
      return (await (db.select(
        db.messageParts,
      )..where((t) => t.partId.equals(partId))).getSingle());
    });
  }

  Future<bool> setToolEventApprovalState({
    required String assistantMessageId,
    required String id,
    required String approvalState,
    String? content,
  }) async {
    return db.transaction(() async {
      MessagePartRow? row;
      final cleanId = id.trim();
      if (cleanId.isEmpty) {
        // Legacy no-id events are stored with a NULL tool_call_id. Prefer the
        // newest pending row, then the newest no-id row of any status.
        row =
            await (db.select(db.messageParts)
                  ..where(
                    (t) =>
                        t.messageId.equals(assistantMessageId) &
                        (t.toolCallId.isNull() | t.toolCallId.equals('')) &
                        t.status.equals(kPartStatusPending),
                  )
                  ..orderBy([(t) => OrderingTerm.desc(t.ordinal)])
                  ..limit(1))
                .getSingleOrNull();
        row ??=
            await (db.select(db.messageParts)
                  ..where(
                    (t) =>
                        t.messageId.equals(assistantMessageId) &
                        (t.toolCallId.isNull() | t.toolCallId.equals('')),
                  )
                  ..orderBy([(t) => OrderingTerm.desc(t.ordinal)])
                  ..limit(1))
                .getSingleOrNull();
      } else {
        row =
            await (db.select(db.messageParts)
                  ..where(
                    (t) =>
                        t.messageId.equals(assistantMessageId) &
                        t.toolCallId.equals(cleanId),
                  )
                  ..orderBy([(t) => OrderingTerm.asc(t.ordinal)])
                  ..limit(1))
                .getSingleOrNull();
      }
      if (row == null) return false;
      final current = row;

      final normalized = normalizeApprovalState(approvalState);
      final newContent = content ?? current.content;
      final status = deriveRuntimeToolPartStatus(
        approvalState: normalized,
        content: newContent,
      );
      await (db.update(
        db.messageParts,
      )..where((t) => t.partId.equals(current.partId))).write(
        MessagePartsCompanion(
          approvalState: Value(normalized),
          content: Value(newContent),
          status: Value(status),
          updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
        ),
      );
      return true;
    });
  }

  /// Replaces the whole part list for a message (`setToolEvents`). Runtime
  /// callers use this for import/restore paths where the source list is
  /// authoritative; rows are inserted at their list index.
  Future<void> replaceToolEvents(
    String messageId,
    List<ToolPartDraft> drafts,
  ) async {
    await db.transaction(() async {
      // Only tool rows participate in the replacement. The per-message
      // answer-review row is a different `kind` and must survive every tool
      // rewrite (docs/answer_review_cards_plan.md §4.3).
      final existing =
          (await (db.select(db.messageParts)
                ..where(
                  (t) =>
                      t.messageId.equals(messageId) &
                      t.kind.equals(kToolPartKind),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.ordinal)]))
              .get());

      // Match each draft to an existing row so repeated streaming writes keep
      // the row (and part_id) stable instead of delete-then-insert. Prefer a
      // non-empty tool_call_id, then the same-name no-id placeholder.
      final used = <int>{};
      final matches = List<MessagePartRow?>.filled(drafts.length, null);
      for (var i = 0; i < drafts.length; i++) {
        final draft = drafts[i];
        MessagePartRow? match;
        final id = draft.toolCallId;
        if (id != null && id.isNotEmpty) {
          for (final row in existing) {
            if (used.contains(row.partId)) continue;
            if (row.toolCallId == id) {
              match = row;
              break;
            }
          }
        }
        if (match == null) {
          for (final row in existing) {
            if (used.contains(row.partId)) continue;
            if ((row.toolCallId == null || row.toolCallId!.isEmpty) &&
                row.toolName == draft.toolName) {
              match = row;
              break;
            }
          }
        }
        if (match != null) used.add(match.partId);
        matches[i] = match;
      }

      for (final row in existing) {
        if (used.contains(row.partId)) continue;
        await (db.delete(
          db.messageParts,
        )..where((t) => t.partId.equals(row.partId))).go();
      }

      final now = DateTime.now().millisecondsSinceEpoch;
      const tempOrdinalOffset = 1000000;
      for (final row in existing) {
        if (!used.contains(row.partId)) continue;
        await (db.update(
          db.messageParts,
        )..where((t) => t.partId.equals(row.partId))).write(
          MessagePartsCompanion(ordinal: Value(tempOrdinalOffset + row.partId)),
        );
      }

      for (var i = 0; i < drafts.length; i++) {
        final draft = drafts[i];
        final match = matches[i];
        if (match != null) {
          await (db.update(
            db.messageParts,
          )..where((t) => t.partId.equals(match.partId))).write(
            MessagePartsCompanion(
              ordinal: Value(i),
              toolCallId: Value(draft.toolCallId),
              toolName: Value(draft.toolName),
              argumentsJson: Value(draft.argumentsJson),
              content: Value(draft.content),
              status: Value(draft.status),
              approvalState: Value(draft.approvalState),
              metadataJson: Value(draft.metadataJson),
              updatedAtMs: Value(now),
            ),
          );
          continue;
        }
        await db
            .into(db.messageParts)
            .insert(
              MessagePartsCompanion.insert(
                messageId: messageId,
                ordinal: i,
                kind: kToolPartKind,
                toolCallId: Value(draft.toolCallId),
                toolName: Value(draft.toolName),
                argumentsJson: Value(draft.argumentsJson),
                content: Value(draft.content),
                status: Value(draft.status),
                approvalState: Value(draft.approvalState),
                metadataJson: Value(draft.metadataJson),
                createdAtMs: now,
                updatedAtMs: now,
              ),
            );
      }
    });
  }

  /// Full legacy-shaped events for model replay, ordered by ordinal.
  Future<List<Map<String, dynamic>>> getToolEvents(
    String assistantMessageId,
  ) async {
    final rows =
        await (db.select(db.messageParts)
              ..where(
                (t) =>
                    t.messageId.equals(assistantMessageId) &
                    t.kind.equals(kToolPartKind),
              )
              ..orderBy([(t) => OrderingTerm.asc(t.ordinal)]))
            .get();
    return [
      for (final row in rows)
        toolEventFromStoredPart(
          toolCallId: row.toolCallId,
          toolName: row.toolName,
          argumentsJson: row.argumentsJson,
          content: row.content,
          approvalState: row.approvalState ?? kApprovalAuto,
          metadataJson: row.metadataJson,
        ),
    ];
  }

  /// The latest `write_todos` part of a conversation (any status), newest
  /// first. Used by the tool handler (a clear reports `changed` only when a
  /// previous plan existed) and by the todo_v1 migration. Never loads more
  /// than one row.
  ///
  /// Deliberate simplification: this is conversation-scoped, NOT branch
  /// aware (`versionSelections` is ignored). The result only feeds the
  /// informational `changed` flag on an explicit clear; the authoritative
  /// projection is always branch-exact (§2.1.2).
  Future<Map<String, dynamic>?> getLatestTodoEvent(
    String conversationId,
  ) async {
    final query = db.selectOnly(db.messageParts)
      ..addColumns([
        db.messageParts.toolCallId,
        db.messageParts.argumentsJson,
        db.messageParts.content,
        db.messageParts.status,
        db.messageParts.updatedAtMs,
      ])
      ..join([
        innerJoin(
          db.messageRows,
          db.messageRows.id.equalsExp(db.messageParts.messageId),
        ),
      ])
      ..where(
        db.messageRows.conversationId.equals(conversationId) &
            db.messageParts.kind.equals(kToolPartKind) &
            db.messageParts.toolName.equals(todoToolName),
      )
      ..orderBy([OrderingTerm.desc(db.messageParts.updatedAtMs)])
      ..limit(1);
    final rows = await query.get();
    if (rows.isEmpty) return null;
    final row = rows.first;
    return <String, dynamic>{
      'id': row.read(db.messageParts.toolCallId) ?? '',
      'argumentsJson': row.read(db.messageParts.argumentsJson),
      'content': row.read(db.messageParts.content),
      'status': row.read(db.messageParts.status) ?? '',
      'updatedAtMs': row.read(db.messageParts.updatedAtMs) ?? 0,
    };
  }

  /// Whether the conversation carries at least one SUCCESSFUL `write_todos`
  /// event (plan §2.5.3: a stored event wins over a legacy `todo_v1` box
  /// entry during the one-time migration).
  Future<bool> hasCompletedTodoEvent(String conversationId) async {
    final query = db.selectOnly(db.messageParts)
      ..addColumns([db.messageParts.partId])
      ..join([
        innerJoin(
          db.messageRows,
          db.messageRows.id.equalsExp(db.messageParts.messageId),
        ),
      ])
      ..where(
        db.messageRows.conversationId.equals(conversationId) &
            db.messageParts.kind.equals(kToolPartKind) &
            db.messageParts.toolName.equals(todoToolName) &
            db.messageParts.status.equals(kPartStatusCompleted),
      )
      ..limit(1);
    final rows = await query.get();
    return rows.isNotEmpty;
  }

  Future<List<Map<String, dynamic>>> getSearchCitations(
    String assistantMessageId,
  ) async {
    final rows =
        await (db.select(db.messageParts)
              ..where(
                (t) =>
                    t.messageId.equals(assistantMessageId) &
                    t.toolName.isIn(const ['search_web', 'builtin_search']) &
                    t.status.equals(kPartStatusCompleted),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.ordinal)]))
            .get();
    final out = <Map<String, dynamic>>[];
    final seen = <String>{};
    for (final row in rows) {
      final content = row.content;
      if (content == null || content.isEmpty) continue;
      try {
        final decoded = jsonDecode(content);
        if (decoded is! Map) continue;
        final items = decoded['items'];
        if (items is! List) continue;
        for (final item in items) {
          if (item is! Map) continue;
          final map = item.map((k, v) => MapEntry(k.toString(), v));
          final key = (map['id'] ?? map['url'] ?? '').toString();
          if (key.isNotEmpty && !seen.add(key)) continue;
          out.add(map);
        }
      } catch (_) {}
    }
    return out;
  }

  /// Summary-only view for the timeline. Completed bodies never leave SQLite.
  Future<List<ToolPartSummary>> getToolPartSummaries(
    String assistantMessageId,
  ) async {
    final contentLength = FunctionCallExpression<int>('length', [
      db.messageParts.content,
    ]);
    final argumentsLength = FunctionCallExpression<int>('length', [
      db.messageParts.argumentsJson,
    ]);
    final argumentsPreview = FunctionCallExpression<String>('substr', [
      db.messageParts.argumentsJson,
      const Constant(1),
      const Constant(256),
    ]);
    const eagerContent = CustomExpression<String>(
      "CASE WHEN message_parts.status IN ('pending', 'denied') "
      "OR message_parts.tool_name IN ('ask_user', 'write_todos') "
      'THEN message_parts.content END',
    );
    const eagerArguments = CustomExpression<String>(
      "CASE WHEN message_parts.status IN ('pending', 'denied') "
      "OR message_parts.tool_name IN ('ask_user', 'write_todos') "
      'THEN message_parts.arguments_json END',
    );
    final searchProvider = _metadataText(r'$.searchProvider');
    final searchFallbackFrom = _metadataText(r'$.searchFallbackFrom');
    final webFetchSource = _metadataText(r'$.webFetchSource');
    final diffAdded = _metadataInt(r'$.diffAdded');
    final diffRemoved = _metadataInt(r'$.diffRemoved');
    final imagePath = _metadataText(r'$.imagePath');
    final imageSend = _metadataText(r'$.imageSend');
    final subagentTrace = _metadataText(r'$.subagentTrace');
    final query = db.selectOnly(db.messageParts)
      ..addColumns([
        db.messageParts.partId,
        db.messageParts.messageId,
        db.messageParts.ordinal,
        db.messageParts.toolCallId,
        db.messageParts.toolName,
        db.messageParts.approvalState,
        db.messageParts.status,
        db.messageParts.updatedAtMs,
        eagerContent,
        eagerArguments,
        searchProvider,
        searchFallbackFrom,
        webFetchSource,
        diffAdded,
        diffRemoved,
        imagePath,
        imageSend,
        subagentTrace,
        contentLength,
        argumentsLength,
        argumentsPreview,
      ])
      ..where(
        db.messageParts.messageId.equals(assistantMessageId) &
            db.messageParts.kind.equals(kToolPartKind),
      )
      ..orderBy([OrderingTerm.asc(db.messageParts.ordinal)]);

    final rows = await query.get();
    return [
      for (final row in rows)
        _summaryFromRow(
          row,
          contentLength: contentLength,
          argumentsLength: argumentsLength,
          argumentsPreview: argumentsPreview,
          eagerContent: eagerContent,
          eagerArguments: eagerArguments,
          searchProvider: searchProvider,
          searchFallbackFrom: searchFallbackFrom,
          webFetchSource: webFetchSource,
          diffAdded: diffAdded,
          diffRemoved: diffRemoved,
          imagePath: imagePath,
          imageSend: imageSend,
          subagentTrace: subagentTrace,
        ),
    ];
  }

  FunctionCallExpression<String> _metadataText(String path) {
    return FunctionCallExpression<String>('json_extract', [
      db.messageParts.metadataJson,
      Constant(path),
    ]);
  }

  FunctionCallExpression<int> _metadataInt(String path) {
    return FunctionCallExpression<int>('json_extract', [
      db.messageParts.metadataJson,
      Constant(path),
    ]);
  }

  Map<String, dynamic>? _jsonMap(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final decoded = decodeJsonMap(raw);
    return decoded.isEmpty ? null : decoded;
  }

  Future<List<ToolPartSummary>> getToolPartSummariesForMessages(
    Iterable<String> messageIds,
  ) async {
    final ids = messageIds.where((id) => id.isNotEmpty).toSet().toList();
    if (ids.isEmpty) return const <ToolPartSummary>[];
    final contentLength = FunctionCallExpression<int>('length', [
      db.messageParts.content,
    ]);
    final argumentsLength = FunctionCallExpression<int>('length', [
      db.messageParts.argumentsJson,
    ]);
    final argumentsPreview = FunctionCallExpression<String>('substr', [
      db.messageParts.argumentsJson,
      const Constant(1),
      const Constant(256),
    ]);
    const eagerContent = CustomExpression<String>(
      "CASE WHEN message_parts.status IN ('pending', 'denied') "
      "OR message_parts.tool_name IN ('ask_user', 'write_todos') "
      'THEN message_parts.content END',
    );
    const eagerArguments = CustomExpression<String>(
      "CASE WHEN message_parts.status IN ('pending', 'denied') "
      "OR message_parts.tool_name IN ('ask_user', 'write_todos') "
      'THEN message_parts.arguments_json END',
    );
    final searchProvider = _metadataText(r'$.searchProvider');
    final searchFallbackFrom = _metadataText(r'$.searchFallbackFrom');
    final webFetchSource = _metadataText(r'$.webFetchSource');
    final diffAdded = _metadataInt(r'$.diffAdded');
    final diffRemoved = _metadataInt(r'$.diffRemoved');
    final imagePath = _metadataText(r'$.imagePath');
    final imageSend = _metadataText(r'$.imageSend');
    final subagentTrace = _metadataText(r'$.subagentTrace');

    final result = <ToolPartSummary>[];
    for (var start = 0; start < ids.length; start += 500) {
      final chunk = ids.sublist(
        start,
        start + 500 > ids.length ? ids.length : start + 500,
      );
      final query = db.selectOnly(db.messageParts)
        ..addColumns([
          db.messageParts.partId,
          db.messageParts.messageId,
          db.messageParts.ordinal,
          db.messageParts.toolCallId,
          db.messageParts.toolName,
          db.messageParts.approvalState,
          db.messageParts.status,
          db.messageParts.updatedAtMs,
          eagerContent,
          eagerArguments,
          searchProvider,
          searchFallbackFrom,
          webFetchSource,
          diffAdded,
          diffRemoved,
          imagePath,
          imageSend,
          subagentTrace,
          contentLength,
          argumentsLength,
          argumentsPreview,
        ])
        ..where(
          db.messageParts.messageId.isIn(chunk) &
              db.messageParts.kind.equals(kToolPartKind),
        )
        ..orderBy([
          OrderingTerm.asc(db.messageParts.messageId),
          OrderingTerm.asc(db.messageParts.ordinal),
        ]);
      final rows = await query.get();
      result.addAll([
        for (final row in rows)
          _summaryFromRow(
            row,
            contentLength: contentLength,
            argumentsLength: argumentsLength,
            argumentsPreview: argumentsPreview,
            eagerContent: eagerContent,
            eagerArguments: eagerArguments,
            searchProvider: searchProvider,
            searchFallbackFrom: searchFallbackFrom,
            webFetchSource: webFetchSource,
            diffAdded: diffAdded,
            diffRemoved: diffRemoved,
            imagePath: imagePath,
            imageSend: imageSend,
            subagentTrace: subagentTrace,
          ),
      ]);
    }
    return result;
  }

  /// Loads a single part's full arguments and content on expand. Accepts a part
  /// id or a tool call id (first match by ordinal).
  Future<Map<String, dynamic>?> loadToolEventDetail({
    required String assistantMessageId,
    int? partId,
    String? toolCallId,
  }) async {
    if (partId == null && toolCallId == null) return null;
    final query = db.select(db.messageParts)
      ..where((t) {
        if (partId != null) {
          return t.messageId.equals(assistantMessageId) &
              t.partId.equals(partId) &
              t.kind.equals(kToolPartKind);
        }
        return t.messageId.equals(assistantMessageId) &
            t.toolCallId.equals(toolCallId!) &
            t.kind.equals(kToolPartKind);
      })
      ..orderBy([(t) => OrderingTerm.asc(t.ordinal)])
      ..limit(1);
    final row = await query.getSingleOrNull();
    if (row == null) return null;
    return toolEventFromStoredPart(
      toolCallId: row.toolCallId,
      toolName: row.toolName,
      argumentsJson: row.argumentsJson,
      content: row.content,
      approvalState: row.approvalState ?? kApprovalAuto,
      metadataJson: row.metadataJson,
    );
  }

  /// Full replayable parts for a bounded set of message ids, ordered.
  Future<Map<String, List<MessagePartRow>>> replayablePartsForMessages(
    Iterable<String> messageIds,
  ) async {
    final ids = messageIds.where((id) => id.isNotEmpty).toSet().toList();
    final result = <String, List<MessagePartRow>>{};
    if (ids.isEmpty) return result;
    for (var start = 0; start < ids.length; start += 500) {
      final chunk = ids.sublist(
        start,
        start + 500 > ids.length ? ids.length : start + 500,
      );
      final rows =
          await (db.select(db.messageParts)
                ..where(
                  (t) =>
                      t.messageId.isIn(chunk) &
                      t.status.isIn([kPartStatusCompleted, kPartStatusDenied]),
                )
                ..orderBy([
                  (t) => OrderingTerm.asc(t.messageId),
                  (t) => OrderingTerm.asc(t.ordinal),
                ]))
              .get();
      for (final row in rows) {
        (result[row.messageId] ??= <MessagePartRow>[]).add(row);
      }
    }
    return result;
  }

  Future<int> _nextPartOrdinal(String messageId) async {
    final row = await db
        .customSelect(
          'SELECT COALESCE(MAX(ordinal), -1) + 1 AS next FROM message_parts '
          'WHERE message_id = ? AND kind = ?',
          variables: [
            Variable.withString(messageId),
            Variable.withString(kToolPartKind),
          ],
        )
        .getSingle();
    return row.read<int>('next');
  }

  ToolPartSummary _summaryFromRow(
    TypedResult row, {
    required Expression<int> contentLength,
    required Expression<int> argumentsLength,
    required Expression<String> argumentsPreview,
    required Expression<String> eagerContent,
    required Expression<String> eagerArguments,
    required Expression<String> searchProvider,
    required Expression<String> searchFallbackFrom,
    required Expression<String> webFetchSource,
    required Expression<int> diffAdded,
    required Expression<int> diffRemoved,
    required Expression<String> imagePath,
    required Expression<String> imageSend,
    required Expression<String> subagentTrace,
  }) {
    final status = row.read(db.messageParts.status) ?? kPartStatusPending;
    final contentChars = row.read(contentLength) ?? 0;
    final approval = row.read(db.messageParts.approvalState) ?? kApprovalAuto;
    final eager = row.read(eagerContent);
    return ToolPartSummary(
      partId: row.read(db.messageParts.partId)!,
      messageId: row.read(db.messageParts.messageId)!,
      ordinal: row.read(db.messageParts.ordinal)!,
      toolCallId: row.read(db.messageParts.toolCallId),
      toolName: row.read(db.messageParts.toolName),
      approvalState: approval,
      status: status,
      contentLengthChars: contentChars,
      argumentsLengthChars: row.read(argumentsLength) ?? 0,
      argumentsPreview: row.read(argumentsPreview),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        row.read(db.messageParts.updatedAtMs) ?? 0,
      ),
      eagerContent: eager,
      eagerArgumentsJson: row.read(eagerArguments),
      searchProvider: row.read(searchProvider),
      searchFallbackFrom: row.read(searchFallbackFrom),
      webFetchSource: row.read(webFetchSource),
      diffAdded: row.read(diffAdded),
      diffRemoved: row.read(diffRemoved),
      imagePath: row.read(imagePath),
      imageSend: _jsonMap(row.read(imageSend)),
      subagentTrace: _jsonMap(row.read(subagentTrace)),
    );
  }

  // ---------------------------------------------------------------------------
  // Provider artifacts (Gemini thought signature)
  // ---------------------------------------------------------------------------

  Future<String?> getProviderArtifact(String messageId, String kind) async {
    final row =
        await (db.select(db.providerArtifacts)..where(
              (t) => t.messageId.equals(messageId) & t.kind.equals(kind),
            ))
            .getSingleOrNull();
    return row?.payload;
  }

  /// All artifacts of one kind (currently the Gemini thought signatures) for
  /// the startup cache.
  Future<Map<String, String>> allProviderArtifactsOfKind(String kind) async {
    final rows = await (db.select(
      db.providerArtifacts,
    )..where((t) => t.kind.equals(kind))).get();
    return {for (final row in rows) row.messageId: row.payload};
  }

  /// Artifacts of one kind for specific message ids, chunked to stay below
  /// SQLite's bound-variable limit. Used by per-conversation lazy loading.
  Future<Map<String, String>> providerArtifactsForMessages(
    String kind,
    Iterable<String> messageIds,
  ) async {
    final ids = messageIds
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList(growable: false);
    if (ids.isEmpty) return const <String, String>{};
    final out = <String, String>{};
    const batchSize = 400;
    for (var i = 0; i < ids.length; i += batchSize) {
      final end = i + batchSize > ids.length ? ids.length : i + batchSize;
      final chunk = ids.sublist(i, end);
      final rows = await (db.select(
        db.providerArtifacts,
      )..where((t) => t.kind.equals(kind) & t.messageId.isIn(chunk))).get();
      for (final row in rows) {
        out[row.messageId] = row.payload;
      }
    }
    return out;
  }

  Future<int> countProviderArtifactsOfKind(String kind) async {
    final row = await db
        .customSelect(
          'SELECT COUNT(*) AS c FROM provider_artifacts WHERE kind = ?',
          variables: [Variable.withString(kind)],
        )
        .getSingle();
    return row.read<int>('c');
  }

  Future<void> setProviderArtifact(
    String messageId,
    String kind,
    String payload,
  ) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db
        .into(db.providerArtifacts)
        .insertOnConflictUpdate(
          ProviderArtifactRow(
            messageId: messageId,
            kind: kind,
            payload: payload,
            createdAtMs: now,
            updatedAtMs: now,
          ),
        );
  }

  Future<void> deleteProviderArtifact(String messageId, String kind) async {
    await (db.delete(
      db.providerArtifacts,
    )..where((t) => t.messageId.equals(messageId) & t.kind.equals(kind))).go();
  }

  // ---------------------------------------------------------------------------
  // File records
  // ---------------------------------------------------------------------------

  Future<List<FileRecord>> getFileRecords(String messageId) async {
    final rows =
        await (db.select(db.messageFileRecords)
              ..where((t) => t.messageId.equals(messageId))
              ..orderBy([(t) => OrderingTerm.asc(t.ordinal)]))
            .get();
    return [
      for (final row in rows)
        FileRecord(
          path: row.path,
          fileName: row.fileName ?? '',
          sizeBytes: row.sizeBytes,
          createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAtMs),
        ),
    ];
  }

  /// All file records grouped by message for the startup cache.
  Future<Map<String, List<FileRecord>>> allFileRecordsGrouped() async {
    final rows =
        await (db.select(db.messageFileRecords)..orderBy([
              (t) => OrderingTerm.asc(t.messageId),
              (t) => OrderingTerm.asc(t.ordinal),
            ]))
            .get();
    final result = <String, List<FileRecord>>{};
    for (final row in rows) {
      (result[row.messageId] ??= <FileRecord>[]).add(
        FileRecord(
          path: row.path,
          fileName: row.fileName ?? '',
          sizeBytes: row.sizeBytes,
          createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAtMs),
        ),
      );
    }
    return result;
  }

  Future<void> upsertFileRecord(String messageId, FileRecord record) async {
    await db.transaction(() async {
      final existing =
          await (db.select(db.messageFileRecords)..where(
                (t) =>
                    t.messageId.equals(messageId) & t.path.equals(record.path),
              ))
              .getSingleOrNull();
      if (existing != null) {
        await (db.update(
          db.messageFileRecords,
        )..where((t) => t.id.equals(existing.id))).write(
          MessageFileRecordsCompanion(
            fileName: Value(record.fileName),
            sizeBytes: Value(record.sizeBytes),
            createdAtMs: Value(record.createdAt.millisecondsSinceEpoch),
          ),
        );
        return;
      }
      final ordinalRow = await db
          .customSelect(
            'SELECT COALESCE(MAX(ordinal), -1) + 1 AS next '
            'FROM message_file_records WHERE message_id = ?',
            variables: [Variable.withString(messageId)],
          )
          .getSingle();
      await db
          .into(db.messageFileRecords)
          .insert(
            MessageFileRecordsCompanion.insert(
              messageId: messageId,
              ordinal: ordinalRow.read<int>('next'),
              path: record.path,
              fileName: Value(record.fileName),
              sizeBytes: Value(record.sizeBytes),
              createdAtMs: record.createdAt.millisecondsSinceEpoch,
            ),
          );
    });
  }

  Future<void> replaceFileRecords(
    String messageId,
    List<FileRecord> records,
  ) async {
    await db.transaction(() async {
      await (db.delete(
        db.messageFileRecords,
      )..where((t) => t.messageId.equals(messageId))).go();
      for (var i = 0; i < records.length; i++) {
        final record = records[i];
        await db
            .into(db.messageFileRecords)
            .insert(
              MessageFileRecordsCompanion.insert(
                messageId: messageId,
                ordinal: i,
                path: record.path,
                fileName: Value(record.fileName),
                sizeBytes: Value(record.sizeBytes),
                createdAtMs: record.createdAt.millisecondsSinceEpoch,
              ),
            );
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Workspace bindings
  // ---------------------------------------------------------------------------

  Future<WorkspaceConfig?> getWorkspaceBinding(String conversationId) async {
    final row = await (db.select(
      db.conversationWorkspaceBindings,
    )..where((t) => t.conversationId.equals(conversationId))).getSingleOrNull();
    if (row == null) return null;
    try {
      return WorkspaceConfig.fromJson(jsonDecode(row.configJson));
    } catch (_) {
      return null;
    }
  }

  /// All workspace bindings for the startup cache.
  Future<Map<String, WorkspaceConfig>> allWorkspaceBindings() async {
    final rows = await db.select(db.conversationWorkspaceBindings).get();
    final result = <String, WorkspaceConfig>{};
    for (final row in rows) {
      try {
        result[row.conversationId] = WorkspaceConfig.fromJson(
          jsonDecode(row.configJson),
        );
      } catch (_) {
        // A malformed binding is skipped; the conversation falls back to the
        // project/default workspace chain.
      }
    }
    return result;
  }

  Future<void> setWorkspaceBinding(
    String conversationId,
    WorkspaceConfig config,
  ) async {
    await db
        .into(db.conversationWorkspaceBindings)
        .insertOnConflictUpdate(
          ConversationWorkspaceBindingRow(
            conversationId: conversationId,
            configJson: jsonEncode(config.toJson()),
            updatedAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> deleteWorkspaceBinding(String conversationId) async {
    await (db.delete(
      db.conversationWorkspaceBindings,
    )..where((t) => t.conversationId.equals(conversationId))).go();
  }

  // ---------------------------------------------------------------------------
  // Manual context checkpoints (schema v2)
  // ---------------------------------------------------------------------------

  Future<List<ContextCheckpoint>> listContextCheckpoints(
    String conversationId,
  ) async {
    final rows =
        await (db.select(db.contextCheckpointRows)
              ..where((t) => t.conversationId.equals(conversationId))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAtMs)]))
            .get();
    return [for (final row in rows) _contextCheckpointFromRow(row)];
  }

  /// Every checkpoint row, ordered by conversation and creation time. Used to
  /// populate the startup metadata cache (checkpoints are small).
  Future<List<ContextCheckpoint>> allContextCheckpoints() async {
    final rows =
        await (db.select(db.contextCheckpointRows)..orderBy([
              (t) => OrderingTerm.asc(t.conversationId),
              (t) => OrderingTerm.asc(t.createdAtMs),
            ]))
            .get();
    return [for (final row in rows) _contextCheckpointFromRow(row)];
  }

  Future<ContextCheckpoint?> getActiveContextCheckpoint(
    String conversationId,
  ) async {
    final row =
        await (db.select(db.contextCheckpointRows)
              ..where(
                (t) =>
                    t.conversationId.equals(conversationId) &
                    t.status.equals(ContextCheckpointStatus.active.dbValue),
              )
              ..orderBy([(t) => OrderingTerm.desc(t.createdAtMs)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : _contextCheckpointFromRow(row);
  }

  Future<void> upsertContextCheckpoint(ContextCheckpoint checkpoint) async {
    await db.transaction(() async {
      if (checkpoint.status == ContextCheckpointStatus.active) {
        // The invariant is one active checkpoint per conversation. This also
        // keeps restore/import paths from creating two live summaries.
        await (db.update(db.contextCheckpointRows)..where(
              (t) =>
                  t.conversationId.equals(checkpoint.conversationId) &
                  t.status.equals(ContextCheckpointStatus.active.dbValue) &
                  t.id.equals(checkpoint.id).not(),
            ))
            .write(
              ContextCheckpointRowsCompanion(
                status: Value(ContextCheckpointStatus.superseded.dbValue),
                supersedeReason: Value(
                  ContextCheckpointSupersedeReason.progressive.dbValue,
                ),
                updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
              ),
            );
      }
      await db
          .into(db.contextCheckpointRows)
          .insertOnConflictUpdate(_contextCheckpointRow(checkpoint));
    });
  }

  Future<bool> updateContextCheckpointSummary({
    required String id,
    required String summary,
    int? summaryTokens,
  }) async {
    final updated =
        await (db.update(
          db.contextCheckpointRows,
        )..where((t) => t.id.equals(id))).write(
          ContextCheckpointRowsCompanion(
            summary: Value(summary),
            summaryTokens: summaryTokens == null
                ? const Value.absent()
                : Value(summaryTokens),
            updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
    return updated > 0;
  }

  Future<bool> setContextCheckpointStatus(
    String id,
    ContextCheckpointStatus status, {
    ContextCheckpointSupersedeReason? supersedeReason,
  }) async {
    final updated =
        await (db.update(
          db.contextCheckpointRows,
        )..where((t) => t.id.equals(id))).write(
          ContextCheckpointRowsCompanion(
            status: Value(status.dbValue),
            supersedeReason: Value(supersedeReason?.dbValue),
            updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
          ),
        );
    return updated > 0;
  }

  /// Inserts [next] as the single active checkpoint and marks every previously
  /// active checkpoint as superseded with [reason], in one transaction.
  Future<void> applyNewCheckpointSupersedingPrevious(
    ContextCheckpoint next, {
    required ContextCheckpointSupersedeReason reason,
  }) async {
    assert(
      next.status == ContextCheckpointStatus.active,
      'a newly applied checkpoint must be active',
    );
    await db.transaction(() async {
      final now = DateTime.now().millisecondsSinceEpoch;
      await (db.update(db.contextCheckpointRows)..where(
            (t) =>
                t.conversationId.equals(next.conversationId) &
                t.status.equals(ContextCheckpointStatus.active.dbValue),
          ))
          .write(
            ContextCheckpointRowsCompanion(
              status: Value(ContextCheckpointStatus.superseded.dbValue),
              supersedeReason: Value(reason.dbValue),
              updatedAtMs: Value(now),
            ),
          );
      await db
          .into(db.contextCheckpointRows)
          .insertOnConflictUpdate(_contextCheckpointRow(next));
    });
  }

  /// Makes a revoked/superseded checkpoint active again. The currently active
  /// checkpoint (if any) is superseded as `progressive` so the hierarchy stays
  /// a single active chain.
  Future<void> restoreContextCheckpoint(String id) async {
    await db.transaction(() async {
      final row = await (db.select(
        db.contextCheckpointRows,
      )..where((t) => t.id.equals(id))).getSingleOrNull();
      if (row == null) return;
      final now = DateTime.now().millisecondsSinceEpoch;
      await (db.update(db.contextCheckpointRows)..where(
            (t) =>
                t.conversationId.equals(row.conversationId) &
                t.status.equals(ContextCheckpointStatus.active.dbValue),
          ))
          .write(
            ContextCheckpointRowsCompanion(
              status: Value(ContextCheckpointStatus.superseded.dbValue),
              supersedeReason: Value(
                ContextCheckpointSupersedeReason.progressive.dbValue,
              ),
              updatedAtMs: Value(now),
            ),
          );
      await (db.update(
        db.contextCheckpointRows,
      )..where((t) => t.id.equals(id))).write(
        ContextCheckpointRowsCompanion(
          status: Value(ContextCheckpointStatus.active.dbValue),
          supersedeReason: const Value<String?>(null),
          updatedAtMs: Value(now),
        ),
      );
    });
  }

  Future<bool> deleteContextCheckpointPermanently(String id) async {
    final deleted = await (db.delete(
      db.contextCheckpointRows,
    )..where((t) => t.id.equals(id))).go();
    return deleted > 0;
  }

  /// Clones every checkpoint row for a conversation fork, preserving the
  /// stable group-id anchors (the cloned messages keep their group ids).
  Future<void> cloneContextCheckpoints({
    required String sourceConversationId,
    required String targetConversationId,
    bool Function(ContextCheckpoint checkpoint)? include,
  }) async {
    final rows =
        await (db.select(db.contextCheckpointRows)
              ..where((t) => t.conversationId.equals(sourceConversationId))
              ..orderBy([(t) => OrderingTerm.asc(t.createdAtMs)]))
            .get();
    if (rows.isEmpty) return;
    await db.transaction(() async {
      final idMap = <String, String>{};
      for (final row in rows) {
        final source = _contextCheckpointFromRow(row);
        if (include != null && !include(source)) continue;
        final cloneId = const Uuid().v4();
        idMap[source.id] = cloneId;
        final clone = source.copyWith(
          id: cloneId,
          conversationId: targetConversationId,
          updatedAt: DateTime.now(),
          clearSupersedes: true,
        );
        await db
            .into(db.contextCheckpointRows)
            .insertOnConflictUpdate(_contextCheckpointRow(clone));
      }
      // Re-point supersede links to the cloned ids so a fork never points at
      // a row in another conversation.
      final rowsById = <String, ContextCheckpointRow>{
        for (final row in rows) row.id: row,
      };
      for (final entry in idMap.entries) {
        final oldSupersedes = rowsById[entry.key]?.supersedesId;
        final newSupersedes = oldSupersedes == null
            ? null
            : idMap[oldSupersedes];
        if (newSupersedes == null) continue;
        await (db.update(
          db.contextCheckpointRows,
        )..where((t) => t.id.equals(entry.value))).write(
          ContextCheckpointRowsCompanion(supersedesId: Value(newSupersedes)),
        );
      }
    });
  }

  ContextCheckpointRow _contextCheckpointRow(ContextCheckpoint checkpoint) {
    return ContextCheckpointRow(
      id: checkpoint.id,
      conversationId: checkpoint.conversationId,
      summary: checkpoint.summary,
      originalSummary: checkpoint.originalSummary,
      sourceStartGroupId: checkpoint.sourceStartGroupId,
      sourceEndGroupId: checkpoint.sourceEndGroupId,
      keepFromGroupId: checkpoint.keepFromGroupId,
      sourceFingerprint: checkpoint.sourceFingerprint,
      templateId: checkpoint.templateId,
      focus: checkpoint.focus,
      modelProvider: checkpoint.modelProvider,
      modelId: checkpoint.modelId,
      sourceTokens: checkpoint.sourceTokens,
      summaryTokens: checkpoint.summaryTokens,
      status: checkpoint.status.dbValue,
      supersedesId: checkpoint.supersedesId,
      supersedeReason: checkpoint.supersedeReason?.dbValue,
      createdAtMs: checkpoint.createdAt.millisecondsSinceEpoch,
      updatedAtMs: checkpoint.updatedAt.millisecondsSinceEpoch,
    );
  }

  ContextCheckpoint _contextCheckpointFromRow(ContextCheckpointRow row) {
    return ContextCheckpoint(
      id: row.id,
      conversationId: row.conversationId,
      summary: row.summary,
      originalSummary: row.originalSummary,
      sourceStartGroupId: row.sourceStartGroupId,
      sourceEndGroupId: row.sourceEndGroupId,
      keepFromGroupId: row.keepFromGroupId,
      sourceFingerprint: row.sourceFingerprint,
      templateId: row.templateId,
      focus: row.focus,
      modelProvider: row.modelProvider,
      modelId: row.modelId,
      sourceTokens: row.sourceTokens,
      summaryTokens: row.summaryTokens,
      status: ContextCheckpointStatus.fromDbValue(row.status),
      supersedesId: row.supersedesId,
      supersedeReason: ContextCheckpointSupersedeReason.fromDbValue(
        row.supersedeReason,
      ),
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAtMs),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAtMs),
    );
  }

  // ---------------------------------------------------------------------------
  // Forking
  // ---------------------------------------------------------------------------

  /// Clones messages, parts, provider artifacts, file records, and the
  /// workspace binding with fresh ids/ordinals in one transaction. Unlike the
  /// Hive implementation this includes tool parts (§9.4).
  Future<Conversation> forkConversation({
    required String title,
    required String? assistantId,
    required List<ChatMessage> sourceMessages,
    Map<String, int>? versionSelections,
    List<ContextCheckpoint> contextCheckpoints = const <ContextCheckpoint>[],
  }) async {
    return db.transaction(() async {
      final sourceConversationId = sourceMessages.isEmpty
          ? null
          : sourceMessages.first.conversationId;
      final now = DateTime.now();
      final convo = Conversation(
        title: title,
        assistantId: assistantId,
        createdAt: now,
        updatedAt: now,
        versionSelections: Map<String, int>.from(
          versionSelections ?? const <String, int>{},
        ),
      );
      await upsertConversation(convo);
      final clonedIds = <String>[];

      for (var i = 0; i < sourceMessages.length; i++) {
        final src = sourceMessages[i];
        final clone = ChatMessage(
          role: src.role,
          content: src.content,
          timestamp: src.timestamp,
          modelId: src.modelId,
          providerId: src.providerId,
          totalTokens: src.totalTokens,
          promptTokens: src.promptTokens,
          completionTokens: src.completionTokens,
          cachedTokens: src.cachedTokens,
          conversationId: convo.id,
          isStreaming: false,
          reasoningText: src.reasoningText,
          reasoningStartAt: src.reasoningStartAt,
          reasoningFinishedAt: src.reasoningFinishedAt,
          translation: src.translation,
          reasoningSegmentsJson: src.reasoningSegmentsJson,
          groupId: src.groupId ?? src.id,
          version: src.version,
          aiTeamProposalsJson: src.aiTeamProposalsJson,
          processStartedAt: src.processStartedAt,
          processFinishedAt: src.processFinishedAt,
          usageMetaJson: src.usageMetaJson,
        );
        await _insertMessage(clone, i);
        clonedIds.add(clone.id);

        final parts =
            await (db.select(db.messageParts)
                  ..where((t) => t.messageId.equals(src.id))
                  ..orderBy([(t) => OrderingTerm.asc(t.ordinal)]))
                .get();
        for (final part in parts) {
          await db
              .into(db.messageParts)
              .insert(
                MessagePartsCompanion.insert(
                  messageId: clone.id,
                  ordinal: part.ordinal,
                  kind: part.kind,
                  toolCallId: Value(part.toolCallId),
                  toolName: Value(part.toolName),
                  argumentsJson: Value(part.argumentsJson),
                  content: Value(part.content),
                  status: Value(part.status),
                  approvalState: Value(part.approvalState),
                  metadataJson: Value(part.metadataJson),
                  createdAtMs: part.createdAtMs,
                  updatedAtMs: part.updatedAtMs,
                ),
              );
        }
        final artifacts = await (db.select(
          db.providerArtifacts,
        )..where((t) => t.messageId.equals(src.id))).get();
        for (final artifact in artifacts) {
          await setProviderArtifact(clone.id, artifact.kind, artifact.payload);
        }
        final records =
            await (db.select(db.messageFileRecords)
                  ..where((t) => t.messageId.equals(src.id))
                  ..orderBy([(t) => OrderingTerm.asc(t.ordinal)]))
                .get();
        for (final record in records) {
          await upsertFileRecord(
            clone.id,
            FileRecord(
              path: record.path,
              fileName: record.fileName ?? '',
              sizeBytes: record.sizeBytes,
              createdAt: DateTime.fromMillisecondsSinceEpoch(
                record.createdAtMs,
              ),
            ),
          );
        }
      }

      if (sourceConversationId != null) {
        final binding = await getWorkspaceBinding(sourceConversationId);
        if (binding != null) {
          await setWorkspaceBinding(convo.id, binding);
        }
      }
      // Clone manual checkpoints inside the same transaction as the messages,
      // so a fork never exposes a summary whose anchor set is half-copied.
      for (final checkpoint in contextCheckpoints) {
        final clone = checkpoint.copyWith(
          id: const Uuid().v4(),
          conversationId: convo.id,
          clearSupersedes: true,
          updatedAt: now,
        );
        await db
            .into(db.contextCheckpointRows)
            .insertOnConflictUpdate(_contextCheckpointRow(clone));
      }
      // The Hive facade returns a conversation with its messageIds populated;
      // callers navigate straight to the fork, so an empty list would render
      // an empty conversation until a reload.
      return convo.copyWith(messageIds: clonedIds);
    });
  }

  // ---------------------------------------------------------------------------
  // Startup repair
  // ---------------------------------------------------------------------------

  /// Clears stale streaming flags and interrupts parts with no result. A part
  /// still waiting for approval is never flipped.
  Future<({int messages, int parts})> repairStaleStreaming() async {
    final messages = await db.customUpdate(
      'UPDATE messages SET is_streaming = 0 WHERE is_streaming = 1',
      updates: {db.messageRows},
    );
    final parts = await db.customUpdate(
      "UPDATE message_parts SET status = 'interrupted' "
      'WHERE content IS NULL '
      "AND status <> 'denied' "
      "AND (approval_state IS NULL OR approval_state <> 'pending')",
      updates: {db.messageParts},
    );
    // A crash mid-review leaves a `pending` answer-review row with its draft
    // already written (so the generic null-content repair above never sees
    // it). Normalize the row itself, not just the in-memory view, so every
    // later load sees a terminal card.
    final reviewParts = await db.customUpdate(
      "UPDATE message_parts SET status = 'interrupted', "
      "metadata_json = json_set(metadata_json, "
      "'\$.phase', 'interrupted', "
      "'\$.failReason', 'interrupted', "
      "'\$.reviewed', json('false')) "
      "WHERE kind = 'answer_review' AND status = 'pending'",
      updates: {db.messageParts},
    );
    return (messages: messages, parts: parts + reviewParts);
  }

  // ---------------------------------------------------------------------------
  // Migration metadata and quarantine
  // ---------------------------------------------------------------------------

  Future<Map<String, String>> readMigrationMeta() async {
    final rows = await db.select(db.migrationMeta).get();
    return {for (final row in rows) row.key: row.value};
  }

  Future<void> putMigrationMeta(Map<String, String> values) async {
    await db.transaction(() async {
      for (final entry in values.entries) {
        await db
            .into(db.migrationMeta)
            .insertOnConflictUpdate(
              MigrationMetaRow(key: entry.key, value: entry.value),
            );
      }
    });
  }

  Future<int> insertQuarantine({
    required String sourceBox,
    String? sourceKey,
    String? payloadJson,
    String? payloadSha256,
    required String error,
  }) async {
    return db
        .into(db.legacyQuarantine)
        .insert(
          LegacyQuarantineCompanion.insert(
            sourceBox: sourceBox,
            sourceKey: Value(sourceKey),
            payloadJson: Value(payloadJson),
            payloadSha256: Value(payloadSha256),
            error: error,
            createdAtMs: DateTime.now().millisecondsSinceEpoch,
          ),
        );
  }

  Future<int> quarantineCount() async {
    final row = await db
        .customSelect('SELECT COUNT(*) AS c FROM legacy_quarantine')
        .getSingle();
    return row.read<int>('c');
  }

  Future<List<LegacyQuarantineRow>> readQuarantine() async {
    return db.select(db.legacyQuarantine).get();
  }

  // ---------------------------------------------------------------------------
  // Aggregates for migration validation
  // ---------------------------------------------------------------------------

  Future<ChatStorageCounts> counts() async {
    Future<int> count(String table) async {
      final row = await db
          .customSelect('SELECT COUNT(*) AS c FROM $table')
          .getSingle();
      return row.read<int>('c');
    }

    return ChatStorageCounts(
      conversations: await count('conversations'),
      messages: await count('messages'),
      parts: await count('message_parts'),
      providerArtifacts: await count('provider_artifacts'),
      fileRecords: await count('message_file_records'),
      workspaceBindings: await count('conversation_workspace_bindings'),
      quarantined: await count('legacy_quarantine'),
      contextCheckpoints: await count('context_checkpoints'),
    );
  }

  Future<PayloadByteSums> payloadByteSums() async {
    Future<int> sum(String sql) async {
      final row = await db.customSelect(sql).getSingle();
      return row.read<int>('s');
    }

    return PayloadByteSums(
      messageContentBytes: await sum(
        'SELECT COALESCE(SUM(length(CAST(content AS BLOB))), 0) AS s '
        'FROM messages',
      ),
      partContentBytes: await sum(
        'SELECT COALESCE(SUM(length(CAST(content AS BLOB))), 0) AS s '
        'FROM message_parts',
      ),
      argumentBytes: await sum(
        'SELECT COALESCE(SUM(length(CAST(arguments_json AS BLOB))), 0) AS s '
        'FROM message_parts',
      ),
    );
  }

  Future<int> maxMessageOrdinal(String conversationId) async {
    final row = await db
        .customSelect(
          'SELECT COALESCE(MAX(ordinal), -1) AS m FROM messages '
          'WHERE conversation_id = ?',
          variables: [Variable.withString(conversationId)],
        )
        .getSingle();
    return row.read<int>('m');
  }

  Future<List<MessageRow>> allMessageRows() =>
      (db.select(db.messageRows)..orderBy([
            (t) => OrderingTerm.asc(t.conversationId),
            (t) => OrderingTerm.asc(t.ordinal),
          ]))
          .get();

  Future<List<MessagePartRow>> partsForMessage(String messageId) =>
      (db.select(db.messageParts)
            ..where((t) => t.messageId.equals(messageId))
            ..orderBy([(t) => OrderingTerm.asc(t.ordinal)]))
          .get();

  /// Tool-only parts for a bounded set of messages. Used by the conversation
  /// preload so a large persisted review draft is not read just to build the
  /// tool timeline.
  Future<List<MessagePartRow>> toolPartsForMessages(
    Iterable<String> messageIds,
  ) async {
    final ids = messageIds.where((id) => id.isNotEmpty).toSet().toList();
    final result = <MessagePartRow>[];
    for (var start = 0; start < ids.length; start += 500) {
      final chunk = ids.sublist(
        start,
        start + 500 > ids.length ? ids.length : start + 500,
      );
      final rows =
          await (db.select(db.messageParts)
                ..where(
                  (t) => t.messageId.isIn(chunk) & t.kind.equals(kToolPartKind),
                )
                ..orderBy([
                  (t) => OrderingTerm.asc(t.messageId),
                  (t) => OrderingTerm.asc(t.ordinal),
                ]))
              .get();
      result.addAll(rows);
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // Video generation parts (kind='video_generation')
  // ---------------------------------------------------------------------------

  /// Inserts or updates the single `video_generation` row for an assistant
  /// message. Never touches tool rows, never adds a new schema column.
  Future<MessagePartRow> upsertVideoGenerationPart({
    required String assistantMessageId,
    required String argumentsJson,
    required String metadataJson,
    required String status,
    String? content,
    int? createdAtMs,
    int? updatedAtMs,
  }) async {
    final effectiveStatus = status == kPartStatusCompleted && content == null
        ? kPartStatusInterrupted
        : status;
    return db.transaction(() async {
      final existing =
          await (db.select(db.messageParts)
                ..where(
                  (t) =>
                      t.messageId.equals(assistantMessageId) &
                      t.kind.equals(kVideoGenerationPartKind),
                )
                ..orderBy([(t) => OrderingTerm.asc(t.ordinal)])
                ..limit(1))
              .getSingleOrNull();
      final now = DateTime.now().millisecondsSinceEpoch;
      final effectiveUpdatedAt = updatedAtMs ?? now;
      if (existing != null) {
        await (db.update(
          db.messageParts,
        )..where((t) => t.partId.equals(existing.partId))).write(
          MessagePartsCompanion(
            argumentsJson: Value(argumentsJson),
            content: Value(content),
            status: Value(effectiveStatus),
            metadataJson: Value(metadataJson),
            updatedAtMs: Value(effectiveUpdatedAt),
          ),
        );
        return (await (db.select(
          db.messageParts,
        )..where((t) => t.partId.equals(existing.partId))).getSingle());
      }
      final maxOrdinal = await db
          .customSelect(
            'SELECT COALESCE(MAX(ordinal), -1) AS m FROM message_parts '
            'WHERE message_id = ?',
            variables: [Variable.withString(assistantMessageId)],
          )
          .getSingle();
      final nextOrdinal = maxOrdinal.read<int>('m') + 1;
      final partId = await db
          .into(db.messageParts)
          .insert(
            MessagePartsCompanion.insert(
              messageId: assistantMessageId,
              ordinal: nextOrdinal,
              kind: kVideoGenerationPartKind,
              argumentsJson: Value(argumentsJson),
              content: Value(content),
              status: Value(effectiveStatus),
              metadataJson: Value(metadataJson),
              createdAtMs: createdAtMs ?? now,
              updatedAtMs: effectiveUpdatedAt,
            ),
          );
      return (await (db.select(
        db.messageParts,
      )..where((t) => t.partId.equals(partId))).getSingle());
    });
  }

  Future<int> deleteVideoGenerationPart(String assistantMessageId) async {
    return (db.delete(db.messageParts)..where(
          (t) =>
              t.messageId.equals(assistantMessageId) &
              t.kind.equals(kVideoGenerationPartKind),
        ))
        .go();
  }

  Future<List<MessagePartRow>> videoPartsForMessages(
    Iterable<String> messageIds,
  ) async {
    final ids = messageIds.where((id) => id.isNotEmpty).toSet().toList();
    final result = <MessagePartRow>[];
    for (var start = 0; start < ids.length; start += 500) {
      final chunk = ids.sublist(
        start,
        start + 500 > ids.length ? ids.length : start + 500,
      );
      final rows =
          await (db.select(db.messageParts)
                ..where(
                  (t) =>
                      t.messageId.isIn(chunk) &
                      t.kind.equals(kVideoGenerationPartKind),
                )
                ..orderBy([
                  (t) => OrderingTerm.asc(t.messageId),
                  (t) => OrderingTerm.asc(t.ordinal),
                ]))
              .get();
      result.addAll(rows);
    }
    return result;
  }

  Future<List<MessagePartRow>> allVideoGenerationParts() =>
      (db.select(db.messageParts)
            ..where((t) => t.kind.equals(kVideoGenerationPartKind))
            ..orderBy([
              (t) => OrderingTerm.asc(t.messageId),
              (t) => OrderingTerm.asc(t.ordinal),
            ]))
          .get();

  /// Pending video parts across all conversations (startup resume scan).
  Future<List<StoredVideoPart>> pendingVideoGenerationParts() async {
    final joined =
        await (db.select(db.messageParts).join([
                innerJoin(
                  db.messageRows,
                  db.messageRows.id.equalsExp(db.messageParts.messageId),
                ),
              ])
              ..where(
                db.messageParts.kind.equals(kVideoGenerationPartKind) &
                    db.messageParts.status.equals(kPartStatusPending),
              )
              ..orderBy([
                OrderingTerm.asc(db.messageRows.timestampMs),
                OrderingTerm.asc(db.messageParts.ordinal),
              ]))
            .get();
    return [
      for (final row in joined)
        _storedVideoPart(
          row.readTable(db.messageParts),
          row.readTable(db.messageRows),
        ),
    ];
  }

  /// Video parts for one conversation (backup export), ordered by message.
  Future<List<StoredVideoPart>> videoGenerationPartsForConversation(
    String conversationId,
  ) async {
    final joined =
        await (db.select(db.messageParts).join([
                innerJoin(
                  db.messageRows,
                  db.messageRows.id.equalsExp(db.messageParts.messageId),
                ),
              ])
              ..where(
                db.messageRows.conversationId.equals(conversationId) &
                    db.messageParts.kind.equals(kVideoGenerationPartKind),
              )
              ..orderBy([
                OrderingTerm.asc(db.messageRows.ordinal),
                OrderingTerm.asc(db.messageParts.ordinal),
              ]))
            .get();
    return [
      for (final row in joined)
        _storedVideoPart(
          row.readTable(db.messageParts),
          row.readTable(db.messageRows),
        ),
    ];
  }

  StoredVideoPart _storedVideoPart(MessagePartRow part, MessageRow message) {
    return StoredVideoPart(
      partId: part.partId,
      messageId: part.messageId,
      conversationId: message.conversationId,
      messageRole: message.role,
      messageOrdinal: message.ordinal,
      ordinal: part.ordinal,
      status: part.status,
      argumentsJson: part.argumentsJson,
      metadataJson: part.metadataJson,
      content: part.content,
      createdAtMs: part.createdAtMs,
      updatedAtMs: part.updatedAtMs,
    );
  }

  Future<List<MessagePartRow>> allPartsBatch(List<String> messageIds) async {
    final result = <MessagePartRow>[];
    for (var start = 0; start < messageIds.length; start += 500) {
      final chunk = messageIds.sublist(
        start,
        start + 500 > messageIds.length ? messageIds.length : start + 500,
      );
      final rows =
          await (db.select(db.messageParts)
                ..where((t) => t.messageId.isIn(chunk))
                ..orderBy([
                  (t) => OrderingTerm.asc(t.messageId),
                  (t) => OrderingTerm.asc(t.ordinal),
                ]))
              .get();
      result.addAll(rows);
    }
    return result;
  }

  Future<List<String>> duplicateMessageOrdinals() async {
    final rows = await db
        .customSelect(
          'SELECT conversation_id, ordinal, COUNT(*) AS c FROM messages '
          'GROUP BY conversation_id, ordinal HAVING c > 1',
        )
        .get();
    return [
      for (final row in rows)
        '${row.read<String>('conversation_id')}#${row.read<int>('ordinal')}',
    ];
  }

  Future<List<String>> duplicatePartOrdinals() async {
    final rows = await db
        .customSelect(
          'SELECT message_id, ordinal, COUNT(*) AS c FROM message_parts '
          'GROUP BY message_id, ordinal HAVING c > 1',
        )
        .get();
    return [
      for (final row in rows)
        '${row.read<String>('message_id')}#${row.read<int>('ordinal')}',
    ];
  }

  Future<List<String>> invalidConversationIndexes() async {
    final rows = await db
        .customSelect(
          'SELECT c.id AS id, c.truncate_index AS t, c.compact_before_index AS b, '
          '(SELECT COUNT(*) FROM messages m WHERE m.conversation_id = c.id) AS n '
          'FROM conversations c',
        )
        .get();
    final bad = <String>[];
    for (final row in rows) {
      final id = row.read<String>('id');
      final t = row.read<int>('t');
      final b = row.read<int>('b');
      final n = row.read<int>('n');
      final tOk = t == -1 || (t >= 0 && t <= n);
      final bOk = b == -1 || (b >= 0 && b <= n);
      if (!tOk || !bOk) bad.add('$id (truncate=$t, compact=$b, messages=$n)');
    }
    return bad;
  }

  // ---------------------------------------------------------------------------
  // Internals
  // ---------------------------------------------------------------------------

  Future<int> _nextOrdinal(String conversationId) async {
    final row = await db
        .customSelect(
          'SELECT COALESCE(MAX(ordinal), -1) + 1 AS next FROM messages '
          'WHERE conversation_id = ?',
          variables: [Variable.withString(conversationId)],
        )
        .getSingle();
    return row.read<int>('next');
  }

  Future<void> _insertMessage(ChatMessage message, int ordinal) async {
    await db
        .into(db.messageRows)
        .insertOnConflictUpdate(_messageRow(message, ordinal));
    final usage = message.usageMeta;
    if (usage != null) {
      await setProviderArtifact(
        message.id,
        kOpenCodeUsageKind,
        jsonEncode(usage.toJson()),
      );
    } else {
      // A restore/upsert of a message without cost must not leave a stale
      // artifact from an earlier version of the same row.
      await deleteProviderArtifact(message.id, kOpenCodeUsageKind);
    }
  }

  Future<void> _touchConversation(String conversationId) async {
    await (db.update(
      db.conversationRows,
    )..where((t) => t.id.equals(conversationId))).write(
      ConversationRowsCompanion(
        updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
      ),
    );
  }

  /// Two-phase renumber: shift by a temporary offset, then assign 0..n-1, so
  /// `UNIQUE(conversation_id, ordinal)` can never collide mid-update.
  Future<void> _renumberMessages(
    String conversationId,
    List<String> orderedIds,
  ) async {
    const offset = 1000000;
    await db.customUpdate(
      'UPDATE messages SET ordinal = ordinal + ? WHERE conversation_id = ?',
      variables: [
        Variable.withInt(offset),
        Variable.withString(conversationId),
      ],
      updates: {db.messageRows},
    );
    for (var i = 0; i < orderedIds.length; i++) {
      await db.customUpdate(
        'UPDATE messages SET ordinal = ? WHERE id = ?',
        variables: [Variable.withInt(i), Variable.withString(orderedIds[i])],
        updates: {db.messageRows},
      );
    }
  }

  int _clampIndex(int index, int removedIndex, int newCount) {
    if (index < 0) return -1;
    if (newCount == 0) return -1;
    var value = removedIndex >= 0 && index > removedIndex ? index - 1 : index;
    if (value > newCount) value = newCount;
    if (value < 0) value = 0;
    return value;
  }

  ConversationRow _conversationRow(Conversation c, bool isRecovered) {
    return ConversationRow(
      id: c.id,
      title: c.title,
      createdAtMs: c.createdAt.millisecondsSinceEpoch,
      updatedAtMs: c.updatedAt.millisecondsSinceEpoch,
      assistantId: c.assistantId,
      isPinned: c.isPinned,
      truncateIndex: c.truncateIndex,
      compactBeforeIndex: c.compactBeforeIndex,
      summary: c.summary,
      lastSummarizedMessageCount: c.lastSummarizedMessageCount,
      mcpServerIdsJson: jsonEncode(c.mcpServerIds),
      versionSelectionsJson: jsonEncode(c.versionSelections),
      isRecovered: isRecovered,
    );
  }

  MessageRow _messageRow(ChatMessage m, int ordinal) {
    return MessageRow(
      id: m.id,
      conversationId: m.conversationId,
      ordinal: ordinal,
      role: m.role,
      content: m.content,
      timestampMs: m.timestamp.millisecondsSinceEpoch,
      modelId: m.modelId,
      providerId: m.providerId,
      totalTokens: m.totalTokens,
      promptTokens: m.promptTokens,
      completionTokens: m.completionTokens,
      cachedTokens: m.cachedTokens,
      // The importer normalizes this to false; live placeholders keep their
      // streaming flag so the UI can show the in-progress state.
      isStreaming: m.isStreaming,
      reasoningText: m.reasoningText,
      reasoningStartAtMs: m.reasoningStartAt?.millisecondsSinceEpoch,
      reasoningFinishedAtMs: m.reasoningFinishedAt?.millisecondsSinceEpoch,
      translation: m.translation,
      reasoningSegmentsJson: m.reasoningSegmentsJson,
      groupId: m.groupId,
      version: m.version,
      aiTeamProposalsJson: m.aiTeamProposalsJson,
      processStartedAtMs: m.processStartedAt?.millisecondsSinceEpoch,
      processFinishedAtMs: m.processFinishedAt?.millisecondsSinceEpoch,
    );
  }

  Conversation _conversationFromRow(
    ConversationRow row,
    List<String> messageIds,
  ) {
    return Conversation(
      id: row.id,
      title: row.title,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row.createdAtMs),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAtMs),
      messageIds: List<String>.of(messageIds),
      isPinned: row.isPinned,
      mcpServerIds: decodeStringList(row.mcpServerIdsJson),
      assistantId: row.assistantId,
      truncateIndex: row.truncateIndex,
      versionSelections: decodeIntMap(row.versionSelectionsJson),
      summary: row.summary,
      lastSummarizedMessageCount: row.lastSummarizedMessageCount,
      compactBeforeIndex: row.compactBeforeIndex,
    );
  }

  ChatMessage _messageFromRow(MessageRow row) {
    return ChatMessage(
      id: row.id,
      role: row.role,
      content: row.content,
      timestamp: DateTime.fromMillisecondsSinceEpoch(row.timestampMs),
      modelId: row.modelId,
      providerId: row.providerId,
      totalTokens: row.totalTokens,
      promptTokens: row.promptTokens,
      completionTokens: row.completionTokens,
      cachedTokens: row.cachedTokens,
      conversationId: row.conversationId,
      isStreaming: row.isStreaming,
      reasoningText: row.reasoningText,
      reasoningStartAt: row.reasoningStartAtMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.reasoningStartAtMs!),
      reasoningFinishedAt: row.reasoningFinishedAtMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.reasoningFinishedAtMs!),
      translation: row.translation,
      reasoningSegmentsJson: row.reasoningSegmentsJson,
      groupId: row.groupId,
      version: row.version,
      aiTeamProposalsJson: row.aiTeamProposalsJson,
      processStartedAt: row.processStartedAtMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.processStartedAtMs!),
      processFinishedAt: row.processFinishedAtMs == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(row.processFinishedAtMs!),
    );
  }
}

Map<String, dynamic> _decodeMapOrEmpty(String? raw) {
  final decoded = decodeJsonValue(raw);
  if (decoded is! Map) return <String, dynamic>{};
  return decoded.map((key, value) => MapEntry(key.toString(), value));
}

List<String> decodeStringList(String? raw) {
  final decoded = decodeJsonValue(raw);
  if (decoded is! List) return const <String>[];
  return [for (final value in decoded) value.toString()];
}

Map<String, int> decodeIntMap(String? raw) {
  final map = _decodeMapOrEmpty(raw);
  final result = <String, int>{};
  map.forEach((key, value) {
    if (value is num) result[key] = value.toInt();
  });
  return result;
}

class ChatStorageCounts {
  const ChatStorageCounts({
    required this.conversations,
    required this.messages,
    required this.parts,
    required this.providerArtifacts,
    required this.fileRecords,
    required this.workspaceBindings,
    required this.quarantined,
    this.contextCheckpoints = 0,
  });

  final int conversations;
  final int messages;
  final int parts;
  final int providerArtifacts;
  final int fileRecords;
  final int workspaceBindings;
  final int quarantined;

  /// Manual-compression checkpoints. Optional so older callers/tests that
  /// construct counts keep compiling.
  final int contextCheckpoints;

  Map<String, int> toJson() => {
    'conversations': conversations,
    'messages': messages,
    'parts': parts,
    'provider_artifacts': providerArtifacts,
    'file_records': fileRecords,
    'workspace_bindings': workspaceBindings,
    'quarantined': quarantined,
    'context_checkpoints': contextCheckpoints,
  };
}

class PayloadByteSums {
  const PayloadByteSums({
    required this.messageContentBytes,
    required this.partContentBytes,
    required this.argumentBytes,
  });

  final int messageContentBytes;
  final int partContentBytes;
  final int argumentBytes;

  Stream<int> get values => Stream<int>.fromIterable([
    messageContentBytes,
    partContentBytes,
    argumentBytes,
  ]);

  Map<String, int> toJson() => {
    'message_content_bytes': messageContentBytes,
    'part_content_bytes': partContentBytes,
    'argument_bytes': argumentBytes,
  };
}
