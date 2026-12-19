import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:sqlite3/sqlite3.dart';

import '../../logging/flutter_logger.dart';
import '../../../models/answer_review.dart';
import '../../../models/chat_message.dart';
import '../../../models/context_checkpoint.dart';
import '../../../models/conversation.dart';
import '../../../models/message_usage.dart';
import '../../../models/file_record.dart';
import '../../../models/workspace_config.dart';
import 'app_database.dart';
import 'chat_database_files.dart';
import 'chat_maintenance_lock.dart';
import 'chat_repository.dart';
import 'chat_storage.dart';
import 'database_installation_gate.dart';
import 'message_part_codec.dart';
import 'video_part_row.dart';
import '../../video/video_model_capabilities.dart';

/// SQLite-backed [ChatStorage] backed by `ChatRepository` (§9.2).
///
/// Startup loads conversation metadata, file records, workspace bindings, and
/// Gemini signatures. Message bodies and tool parts are loaded per conversation
/// by [ensureConversationLoaded]; [getMessages] and [getToolEvents] fail closed
/// for anything never loaded. Full-history operations call
/// [ensureAllMessagesLoaded].
///
/// Every write updates the repository and the in-memory cache in the same
/// operation, so the synchronous read API never observes a stale row.
class SqliteChatStorage extends ChatStorage {
  SqliteChatStorage({
    required this.directory,
    required this.appVersion,
    this.background = true,
    bool hadNonEmptyWalAtOpen = false,
  }) : _hadNonEmptyWalAtOpen = hadNonEmptyWalAtOpen,
       files = ChatDatabaseFiles(directory);

  final Directory directory;
  final String appVersion;
  final bool background;

  /// Measured by [ChatService] before the installation gate opened the file.
  /// A non-empty WAL means the previous process did not shut down cleanly;
  /// the deferred patrol uses it to run one early check. Cleared when the
  /// storage reopens a freshly reset/restored database.
  bool _hadNonEmptyWalAtOpen;
  final ChatDatabaseFiles files;

  late AppDatabase _db;
  late ChatRepository _repo;
  bool _initialized = false;

  Timer? _integrityTimer;
  Future<void>? _integrityInflight;
  int _integrityGeneration = 0;
  int _debugIntegrityScanCount = 0;

  static const String _lastIntegrityCheckMetaKey =
      'last_integrity_check_at_utc';
  static const String _lastIntegrityErrorMetaKey = 'last_integrity_error';
  static const Duration _integrityCheckInterval = Duration(days: 7);
  static const Duration _integrityCheckDelay = Duration(seconds: 60);
  static const Duration _uncleanShutdownCheckDelay = Duration(seconds: 20);

  /// Delay before the deferred patrol runs; an unclean WAL shortens it.
  Duration get integrityCheckDelay =>
      _hadNonEmptyWalAtOpen ? _uncleanShutdownCheckDelay : _integrityCheckDelay;

  /// Test seam: run the whole-file patrol immediately (bypasses the timer).
  @visibleForTesting
  Future<void> debugRunIntegrityCheckNow() =>
      _runIntegrityCheck(_integrityGeneration);

  /// Test seam: how many times a read-only scan was actually started.
  @visibleForTesting
  int get debugIntegrityScanCount => _debugIntegrityScanCount;

  final Map<String, Conversation> _conversations = <String, Conversation>{};
  final Map<String, List<ChatMessage>> _messages =
      <String, List<ChatMessage>>{};
  final Set<String> _loadedMessageConversations = <String>{};
  final Map<String, ChatMessage> _messageById = <String, ChatMessage>{};
  final Map<String, List<FileRecord>> _fileRecords =
      <String, List<FileRecord>>{};
  final Map<String, WorkspaceConfig> _workspaceConfigs =
      <String, WorkspaceConfig>{};
  final Map<String, String> _signatures = <String, String>{};
  final Map<String, MessageUsage> _openCodeUsage = <String, MessageUsage>{};
  final Set<String> _loadedUsageConversations = <String>{};
  final Map<String, List<Map<String, dynamic>>> _toolEvents =
      <String, List<Map<String, dynamic>>>{};
  final Set<String> _loadedToolEventMessages = <String>{};
  final Map<String, List<ToolPartSummary>> _toolSummaries =
      <String, List<ToolPartSummary>>{};
  final Set<String> _loadedSummaryMessages = <String>{};
  final Map<String, AnswerReviewRecord> _answerReviews =
      <String, AnswerReviewRecord>{};
  final Set<String> _loadedAnswerReviewMessages = <String>{};
  final Map<String, List<ContextCheckpoint>> _contextCheckpoints =
      <String, List<ContextCheckpoint>>{};
  final Map<String, VideoGenerationUIPart> _videoParts =
      <String, VideoGenerationUIPart>{};
  final Map<String, String> _videoPartUserIndex = <String, String>{};
  final Set<String> _loadedVideoPartMessages = <String>{};

  @override
  ChatStorageBackend get backend => ChatStorageBackend.sqlite;

  ChatRepository get repository => _repo;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _db = AppDatabase.open(files.database, background: background);
    // Structural admission only: the installation gate already verified this
    // exact file moments ago. A deep scan here read every page a second time
    // before the first conversation could render.
    await _db.verifyHealthy(deep: false);
    _repo = ChatRepository(_db);

    // A process kill between the streaming placeholder and its finish write
    // leaves `is_streaming = 1`; at startup no stream owns any row. The SQLite
    // equivalent also interrupts result-less parts, never a pending approval.
    await _repo.repairStaleStreaming();

    await _reloadAll();
    _initialized = true;
    _scheduleIntegrityCheck();
  }

  @override
  Future<void> dispose() async {
    // Windows refuses rename/delete while a read-only handle is open. Restore
    // disposes the storage before swapping the database family, so this wait
    // must not time out: a surviving handle would fail the swap.
    await suspendIntegrityPatrol();
    if (!_initialized) return;
    _initialized = false;
    await _db.close();
  }

  /// Cancels the deferred patrol and waits for an in-flight read-only scan to
  /// close its file handle.
  ///
  /// Reset/restore/VACUUM must await this before touching the database family:
  /// on Windows an open handle (even read-only) makes rename/delete fail with
  /// `ERROR_SHARING_VIOLATION`. Only the read-only scan is tracked; its
  /// follow-up metadata write uses the live connection and may fail during
  /// shutdown (logged, never persisted as corruption).
  Future<void> suspendIntegrityPatrol() async {
    _integrityGeneration++;
    _integrityTimer?.cancel();
    _integrityTimer = null;
    final inflight = _integrityInflight;
    if (inflight == null) return;
    try {
      await inflight;
    } catch (_) {}
  }

  void _scheduleIntegrityCheck() {
    _integrityTimer?.cancel();
    _integrityTimer = null;
    // In-process (`background: false`) storages are test/temporary instances;
    // a long-lived timer would outlive them and hold a read handle.
    if (!_initialized || !background) return;
    final generation = ++_integrityGeneration;
    _integrityTimer = Timer(integrityCheckDelay, () {
      if (generation != _integrityGeneration) return;
      unawaited(_runIntegrityCheck(generation));
    });
  }

  Future<void> _runIntegrityCheck(int generation) async {
    _integrityTimer = null;
    if (!_initialized || generation != _integrityGeneration) return;
    // Never compete with a migration/reset/restore/VACUUM.
    if (ChatMaintenanceLock.isHeld) return;
    try {
      final meta = await _repo.readMigrationMeta();
      final lastRaw = meta[_lastIntegrityCheckMetaKey];
      final last = lastRaw == null ? null : DateTime.tryParse(lastRaw);
      final isRecent =
          last != null &&
          DateTime.now().toUtc().difference(last.toUtc()) <
              _integrityCheckInterval;
      // A non-empty WAL means the last shutdown was unclean. Force one check,
      // rate-limited so a lingering WAL cannot scan on every launch.
      final uncleanDue =
          _hadNonEmptyWalAtOpen &&
          (last == null ||
              DateTime.now().toUtc().difference(last.toUtc()) >
                  const Duration(hours: 6));
      if (isRecent && !uncleanDue) return;

      // The metadata read is a suspension point. A maintenance operation may
      // have started while we were waiting, and its suspendIntegrityPatrol()
      // returned immediately because no scan was in flight yet. Re-check now:
      // opening a read-only handle after that point defeats the Windows
      // rename/delete protection (ERROR_SHARING_VIOLATION) and makes VACUUM
      // fail with SQLITE_BUSY.
      if (!_initialized || generation != _integrityGeneration) return;
      if (ChatMaintenanceLock.isHeld) return;

      final path = files.database.path;
      // Keep this a plain increment: an assert closure here captures `this`,
      // which makes the `Isolate.run` closure below share an unsendable
      // context (FfiDatabase). The counter is tiny; leave it in release.
      _debugIntegrityScanCount++;
      final future = Isolate.run(() => _verifyDatabaseFileReadOnly(path));
      _integrityInflight = future.then<void>((_) {}, onError: (Object _) {});
      String? error;
      try {
        error = await future;
      } finally {
        _integrityInflight = null;
      }
      if (!_initialized || generation != _integrityGeneration) return;
      if (ChatMaintenanceLock.isHeld) return;
      final now = DateTime.now().toUtc().toIso8601String();
      final metaValues = <String, String>{_lastIntegrityCheckMetaKey: now};
      if (meta[_lastIntegrityErrorMetaKey] != (error ?? '')) {
        metaValues[_lastIntegrityErrorMetaKey] = error ?? '';
      }
      await _repo.putMigrationMeta(metaValues);
      if (error == null) {
        FlutterLogger.log(
          'Chat database integrity check passed.',
          tag: 'chat-storage',
        );
      } else {
        FlutterLogger.log(
          'Chat database integrity check failed: $error',
          tag: 'chat-storage',
        );
      }
    } catch (e) {
      // Opening/reading can fail transiently (busy file, antivirus lock,
      // family swap during shutdown). Log only: persisting this class as
      // `last_integrity_error` would show a corruption warning for a week.
      // Only integrity/foreign-key findings are persisted above.
      if (!_initialized || generation != _integrityGeneration) return;
      FlutterLogger.log(
        'Chat database integrity check could not run: $e',
        tag: 'chat-storage',
      );
    }
  }

  /// Re-reads the startup cache after an explicit legacy re-import merged
  /// rows through [repository]. Tool bodies stay lazy.
  Future<void> refreshCache() async {
    if (!_initialized) return;
    final loaded = Set<String>.of(_loadedMessageConversations);
    await _reloadAll();
    for (final conversationId in loaded) {
      if (_conversations.containsKey(conversationId)) {
        await ensureConversationLoaded(conversationId);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Reads
  // ---------------------------------------------------------------------------

  @override
  List<Conversation> listConversations() {
    final conversations = _conversations.values.toList();
    conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return conversations;
  }

  @override
  Conversation? getConversation(String id) => _conversations[id];

  @override
  Future<List<ChatMessage>> readMessagesForReference(String conversationId) =>
      _repo.readMessagesForReference(conversationId);

  @override
  Future<List<ChatMessage>> searchMessagesForReference({
    required List<String> conversationIds,
    required String query,
    required int limit,
  }) => _repo.searchMessagesForReference(
    conversationIds: conversationIds,
    query: query,
    limit: limit,
  );

  @override
  List<ChatMessage> getMessages(String conversationId) {
    if (!_conversations.containsKey(conversationId)) {
      return const <ChatMessage>[];
    }
    if (_loadedMessageConversations.contains(conversationId)) {
      return _messages[conversationId] ?? const <ChatMessage>[];
    }
    throw ChatStorageNotLoadedException(
      'messages for conversation $conversationId',
    );
  }

  @override
  Iterable<ChatMessage> allMessages() sync* {
    for (final conversationId in _loadedMessageConversations) {
      yield* _messages[conversationId] ?? const <ChatMessage>[];
    }
  }

  @override
  bool get allMessagesLoaded {
    for (final conversationId in _conversations.keys) {
      if (!_loadedMessageConversations.contains(conversationId)) return false;
    }
    return true;
  }

  @override
  bool isConversationLoaded(String conversationId) =>
      _loadedMessageConversations.contains(conversationId);

  @override
  Future<Iterable<String>> attachmentBearingMessageContents() =>
      _repo.attachmentBearingMessageContents();

  @override
  List<Map<String, dynamic>> getToolEvents(String assistantMessageId) {
    if (!_loadedToolEventMessages.contains(assistantMessageId)) {
      throw ChatStorageNotLoadedException(
        'tool events for message $assistantMessageId',
      );
    }
    final events = _toolEvents[assistantMessageId];
    if (events == null) return const <Map<String, dynamic>>[];
    // Hand out fresh top-level maps (the Hive backend has always done this);
    // callers must not be able to mutate the cache in place.
    return [for (final event in events) Map<String, dynamic>.of(event)];
  }

  @override
  List<ToolPartSummary> getToolPartSummaries(String assistantMessageId) {
    if (!_loadedSummaryMessages.contains(assistantMessageId)) {
      throw ChatStorageNotLoadedException(
        'tool summaries for message $assistantMessageId',
      );
    }
    return _toolSummaries[assistantMessageId] ?? const <ToolPartSummary>[];
  }

  @override
  AnswerReviewRecord? getAnswerReview(String messageId) =>
      _answerReviews[messageId];

  @override
  VideoGenerationUIPart? getVideoGenerationPart(String assistantMessageId) =>
      _videoParts[assistantMessageId];

  @override
  VideoGenerationUIPart? findVideoPartByUserMessage(String userMessageId) {
    final assistantId = _videoPartUserIndex[userMessageId];
    if (assistantId == null) return null;
    return _videoParts[assistantId];
  }

  @override
  Future<void> upsertVideoGenerationPart({
    required String assistantMessageId,
    required String argumentsJson,
    required String metadataJson,
    required String status,
    String? content,
    int? createdAtMs,
    int? updatedAtMs,
  }) async {
    final row = await _repo.upsertVideoGenerationPart(
      assistantMessageId: assistantMessageId,
      argumentsJson: argumentsJson,
      metadataJson: metadataJson,
      status: status,
      content: content,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs,
    );
    _setVideoPartFromRow(row);
    _loadedVideoPartMessages.add(assistantMessageId);
  }

  @override
  Future<int> deleteVideoGenerationPart(String assistantMessageId) async {
    final deleted = await _repo.deleteVideoGenerationPart(assistantMessageId);
    _removeVideoPartCache(assistantMessageId);
    return deleted;
  }

  @override
  Future<Set<String>> referencedVideoPaths() async {
    final rows = await _repo.allVideoGenerationParts();
    final out = <String>{};
    for (final row in rows) {
      final meta = VideoGenerationJobMetadata.fromJson(
        decodeJsonMap(row.metadataJson),
        fallbackMessageId: row.messageId,
        fallbackJobId: 'job_${row.messageId}',
      );
      if (meta.resultPath != null && meta.resultPath!.trim().isNotEmpty) {
        out.add(meta.resultPath!.trim());
      }
      if (meta.posterPath != null && meta.posterPath!.trim().isNotEmpty) {
        out.add(meta.posterPath!.trim());
      }
      final result = VideoGenerationResult.tryFromJson(
        decodeJsonValue(row.content),
      );
      if (result != null) {
        if (result.path.trim().isNotEmpty) out.add(result.path.trim());
        if (result.posterPath != null && result.posterPath!.trim().isNotEmpty) {
          out.add(result.posterPath!.trim());
        }
      }
    }
    return out;
  }

  @override
  Future<List<VideoGenerationUIPart>> videoPartsForMessages(
    Iterable<String> messageIds,
  ) async {
    final rows = await _repo.videoPartsForMessages(messageIds);
    return [for (final row in rows) _videoUIPartFromRow(row)];
  }

  @override
  Future<List<StoredVideoPart>> listPendingVideoGenerationParts() =>
      _repo.pendingVideoGenerationParts();

  @override
  Future<List<StoredVideoPart>> videoGenerationPartsForConversation(
    String conversationId,
  ) => _repo.videoGenerationPartsForConversation(conversationId);

  @override
  String? getConversationIdForMessage(String messageId) =>
      _messageById[messageId]?.conversationId;

  VideoGenerationUIPart _videoUIPartFromRow(MessagePartRow row) =>
      videoGenerationUIPartFromStored(
        messageId: row.messageId,
        status: row.status,
        argumentsJson: row.argumentsJson,
        metadataJson: row.metadataJson,
        content: row.content,
      );

  void _setVideoPartFromRow(MessagePartRow row) {
    final part = _videoUIPartFromRow(row);
    _removeVideoPartCache(row.messageId);
    _videoParts[row.messageId] = part;
    if (part.userMessageId.isNotEmpty) {
      _videoPartUserIndex[part.userMessageId] = row.messageId;
    }
  }

  void _removeVideoPartCache(String assistantMessageId) {
    final previous = _videoParts.remove(assistantMessageId);
    if (previous != null && previous.userMessageId.isNotEmpty) {
      if (_videoPartUserIndex[previous.userMessageId] == assistantMessageId) {
        _videoPartUserIndex.remove(previous.userMessageId);
      }
    }
  }

  @override
  Map<String, AnswerReviewRecord> getAnswerReviews(
    Iterable<String> messageIds,
  ) {
    final out = <String, AnswerReviewRecord>{};
    for (final id in messageIds) {
      final record = _answerReviews[id];
      if (record != null) out[id] = record;
    }
    return out;
  }

  @override
  Future<void> upsertAnswerReviewPart({
    required String messageId,
    required AnswerReviewReport report,
    required String status,
    String? draft,
  }) async {
    final row = await _repo.upsertAnswerReviewPart(
      messageId: messageId,
      report: report,
      status: status,
      draft: draft,
    );
    _answerReviews[messageId] = _answerReviewFromRow(
      row,
      normalizePending: false,
    );
    _loadedAnswerReviewMessages.add(messageId);
  }

  @override
  Future<Map<String, dynamic>?> loadToolEventDetail({
    required String assistantMessageId,
    required String toolCallId,
  }) async {
    final detail = await _repo.loadToolEventDetail(
      assistantMessageId: assistantMessageId,
      toolCallId: toolCallId,
    );
    if (detail == null) return null;
    // If the message's full event list is already cached, keep it in sync so a
    // second expand or a copy action does not re-read the row. An unloaded
    // message stays unloaded: one detail must not mark the whole list loaded.
    final cached = _toolEvents[assistantMessageId];
    if (cached != null) {
      final index = cached.indexWhere(
        (event) => (event['id']?.toString() ?? '') == toolCallId,
      );
      if (index >= 0) cached[index] = detail;
    }
    return detail;
  }

  @override
  Future<List<Map<String, dynamic>>> getSearchCitations(
    String assistantMessageId,
  ) => _repo.getSearchCitations(assistantMessageId);

  @override
  String? getGeminiThoughtSignature(String assistantMessageId) =>
      _signatures[assistantMessageId];

  @override
  MessageUsage? getOpenCodeUsage(String messageId) =>
      _openCodeUsage[messageId] ?? _messageById[messageId]?.usageMeta;

  @override
  Future<void> setOpenCodeUsage(String messageId, MessageUsage usage) async {
    await _repo.setProviderArtifact(
      messageId,
      kOpenCodeUsageKind,
      jsonEncode(usage.toJson()),
    );
    _openCodeUsage[messageId] = usage;
    _applyUsageToCache(messageId, usage);
  }

  @override
  Future<void> removeOpenCodeUsage(String messageId) async {
    await _repo.deleteProviderArtifact(messageId, kOpenCodeUsageKind);
    _openCodeUsage.remove(messageId);
    _applyUsageToCache(messageId, null);
  }

  @override
  List<FileRecord> getFileRecords(String messageId) =>
      _fileRecords[messageId] ?? const <FileRecord>[];

  @override
  WorkspaceConfig? getWorkspaceConfig(String conversationId) =>
      _workspaceConfigs[conversationId];

  @override
  List<ContextCheckpoint> getContextCheckpoints(String conversationId) =>
      List<ContextCheckpoint>.of(
        _contextCheckpoints[conversationId] ?? const <ContextCheckpoint>[],
      );

  // ---------------------------------------------------------------------------
  // Preloads
  // ---------------------------------------------------------------------------

  @override
  Future<void> ensureConversationLoaded(String conversationId) async {
    if (!_conversations.containsKey(conversationId)) return;
    if (!_loadedMessageConversations.contains(conversationId)) {
      await _reloadMessages(conversationId);
    }
    if (!_loadedUsageConversations.contains(conversationId)) {
      await _loadUsageForConversation(conversationId);
    }
    final messages = _messages[conversationId] ?? const <ChatMessage>[];
    final missing = <String>{
      for (final message in messages)
        if (message.role == 'assistant' &&
            !_loadedSummaryMessages.contains(message.id))
          message.id,
    };
    if (missing.isNotEmpty) {
      final summaries = await _repo.getToolPartSummariesForMessages(missing);
      final grouped = <String, List<ToolPartSummary>>{};
      for (final summary in summaries) {
        (grouped[summary.messageId] ??= <ToolPartSummary>[]).add(summary);
      }
      for (final id in missing) {
        _toolSummaries[id] = grouped[id] ?? const <ToolPartSummary>[];
        _loadedSummaryMessages.add(id);
      }
    }

    // Review rows ride with the same conversation preload (one extra query).
    // The draft can be large, but only reviewed messages have a row; all
    // other ids are marked loaded with no record.
    await _loadAnswerReviews(
      messages
          .where((message) => message.role == 'assistant')
          .map((message) => message.id),
    );
    await _loadVideoParts(
      messages
          .where((message) => message.role == 'assistant')
          .map((message) => message.id),
    );
  }

  Future<void> _loadVideoParts(Iterable<String> messageIds) async {
    final missing = <String>{
      for (final id in messageIds)
        if (id.isNotEmpty && !_loadedVideoPartMessages.contains(id)) id,
    };
    if (missing.isEmpty) return;
    final rows = await _repo.videoPartsForMessages(missing);
    final byMessage = <String, MessagePartRow>{};
    for (final row in rows) {
      byMessage[row.messageId] = row;
    }
    for (final id in missing) {
      _removeVideoPartCache(id);
      final row = byMessage[id];
      if (row != null) {
        _videoParts[id] = _videoUIPartFromRow(row);
        final userId = _videoParts[id]!.userMessageId;
        if (userId.isNotEmpty) _videoPartUserIndex[userId] = id;
      }
      _loadedVideoPartMessages.add(id);
    }
  }

  Future<void> _loadAnswerReviews(Iterable<String> messageIds) async {
    final missing = <String>{
      for (final id in messageIds)
        if (id.isNotEmpty && !_loadedAnswerReviewMessages.contains(id)) id,
    };
    if (missing.isEmpty) return;
    final rows = await _repo.getAnswerReviewParts(missing);
    for (final row in rows) {
      _answerReviews[row.messageId] = _answerReviewFromRow(row);
    }
    _loadedAnswerReviewMessages.addAll(missing);
  }

  AnswerReviewRecord _answerReviewFromRow(
    MessagePartRow row, {
    bool normalizePending = true,
  }) {
    final report = AnswerReviewReport.fromJson(decodeJsonMap(row.metadataJson));
    final status = normalizePending && row.status == kPartStatusPending
        ? kPartStatusInterrupted
        : row.status;
    final normalized =
        status == kPartStatusInterrupted &&
            !AnswerReviewPhase.terminal.contains(report.phase)
        ? report.copyWith(phase: AnswerReviewPhase.interrupted)
        : report;
    return AnswerReviewRecord(
      report: normalized,
      draft: row.content,
      partId: row.partId,
      status: status,
    );
  }

  @override
  Future<void> ensureToolEventsLoaded(Iterable<String> messageIds) async {
    final missing = <String>{
      for (final id in messageIds)
        if (id.isNotEmpty && !_loadedToolEventMessages.contains(id)) id,
    };
    if (missing.isEmpty) return;
    await _reloadToolEvents(missing);
  }

  @override
  Future<void> ensureAllMessagesLoaded() async {
    if (allMessagesLoaded) return;
    final messages = await _repo.allMessages();
    final usageRaw = await _repo.providerArtifactsForMessages(
      kOpenCodeUsageKind,
      messages.map((m) => m.id),
    );
    _messages.clear();
    _messageById.clear();
    _loadedMessageConversations.clear();
    _openCodeUsage
      ..clear()
      ..addAll(_parseUsageArtifacts(usageRaw));
    _loadedUsageConversations
      ..clear()
      ..addAll(_conversations.keys);
    for (final conversationId in _conversations.keys) {
      _messages[conversationId] = <ChatMessage>[];
      _loadedMessageConversations.add(conversationId);
    }
    for (final message in messages) {
      final decorated = _decorateUsage(message);
      (_messages[message.conversationId] ??= <ChatMessage>[]).add(decorated);
      _messageById[message.id] = decorated;
    }
  }

  @override
  Future<void> ensureAllToolEventsLoaded() async {
    final ids = <String>{
      for (final messages in _messages.values)
        for (final message in messages)
          if (message.role == 'assistant' && message.id.isNotEmpty) message.id,
    };
    await ensureToolEventsLoaded(ids);
    // Backup/export reads every review card too; load them with the same
    // full-history preload so the sync getter does not silently miss rows.
    await _loadAnswerReviews(ids);
  }

  // ---------------------------------------------------------------------------
  // Conversation writes
  // ---------------------------------------------------------------------------

  @override
  Future<void> putConversation(Conversation conversation) async {
    final isNew = !_conversations.containsKey(conversation.id);
    await _repo.upsertConversation(conversation);
    _conversations[conversation.id] = conversation;
    if (isNew) {
      _messages[conversation.id] = <ChatMessage>[];
      _loadedMessageConversations.add(conversation.id);
    }
  }

  @override
  Future<void> deleteConversation(String id) async {
    await _repo.deleteConversation(id);
    _dropConversationCache(id);
  }

  @override
  Future<int> deleteConversations(Iterable<String> ids) async {
    final unique = ids.where((id) => id.isNotEmpty).toSet().toList();
    if (unique.isEmpty) return 0;
    final deleted = await _repo.deleteConversations(unique);
    for (final id in unique) {
      _dropConversationCache(id);
    }
    return deleted;
  }

  @override
  Future<void> renameConversation(String id, String title) async {
    await _repo.renameConversation(id, title);
    final conversation = _conversations[id];
    if (conversation != null) {
      _conversations[id] = conversation.copyWith(
        title: title,
        updatedAt: DateTime.now(),
      );
    }
  }

  @override
  Future<void> setConversationPinned(String id, bool pinned) async {
    await _repo.setConversationPinned(id, pinned);
    final conversation = _conversations[id];
    if (conversation != null) {
      _conversations[id] = conversation.copyWith(isPinned: pinned);
    }
  }

  @override
  Future<void> setConversationSummary(
    String id,
    String? summary,
    int lastSummarizedMessageCount,
  ) async {
    await _repo.setConversationSummary(id, summary, lastSummarizedMessageCount);
    final conversation = _conversations[id];
    if (conversation != null) {
      _conversations[id] = conversation.copyWith(
        clearSummary: summary == null,
        summary: summary,
        lastSummarizedMessageCount: lastSummarizedMessageCount,
      );
    }
  }

  @override
  Future<void> setConversationAssistant(String id, String? assistantId) async {
    await _repo.setConversationAssistant(id, assistantId);
    final conversation = _conversations[id];
    if (conversation != null) {
      _conversations[id] = conversation.copyWith(
        assistantId: assistantId,
        updatedAt: DateTime.now(),
      );
    }
  }

  @override
  Future<void> setConversationMcpServers(
    String id,
    List<String> serverIds,
  ) async {
    await _repo.setConversationMcpServers(id, serverIds);
    final conversation = _conversations[id];
    if (conversation != null) {
      _conversations[id] = conversation.copyWith(
        mcpServerIds: List.of(serverIds),
        updatedAt: DateTime.now(),
      );
    }
  }

  @override
  Future<void> setConversationIndexes(
    String id, {
    required int truncateIndex,
    required int compactBeforeIndex,
  }) async {
    await _repo.setConversationIndexes(
      id,
      truncateIndex: truncateIndex,
      compactBeforeIndex: compactBeforeIndex,
    );
    final conversation = _conversations[id];
    if (conversation != null) {
      _conversations[id] = conversation.copyWith(
        truncateIndex: truncateIndex,
        compactBeforeIndex: compactBeforeIndex,
        updatedAt: DateTime.now(),
      );
    }
  }

  @override
  Future<void> setVersionSelections(
    String id,
    Map<String, int> selections,
  ) async {
    await _repo.setVersionSelections(id, selections);
    final conversation = _conversations[id];
    if (conversation != null) {
      _conversations[id] = conversation.copyWith(
        versionSelections: Map<String, int>.from(selections),
        updatedAt: DateTime.now(),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Message writes
  // ---------------------------------------------------------------------------

  @override
  Future<ChatMessage> appendMessage(
    ChatMessage message, {
    bool touchConversation = true,
  }) async {
    await _repo.appendMessage(message, touchConversation: touchConversation);
    final usage = message.usageMeta;
    if (usage != null) {
      _openCodeUsage[message.id] = usage;
    } else {
      _openCodeUsage.remove(message.id);
    }
    final list = _messages[message.conversationId];
    if (list != null && !list.any((m) => m.id == message.id)) {
      list.add(message);
    }
    _messageById[message.id] = message;
    final conversation = _conversations[message.conversationId];
    if (conversation != null) {
      final ids = List<String>.of(conversation.messageIds);
      if (!ids.contains(message.id)) ids.add(message.id);
      if (touchConversation) {
        _conversations[message.conversationId] = conversation.copyWith(
          messageIds: ids,
          updatedAt: DateTime.now(),
        );
      } else if (!ids.contains(message.id)) {
        _conversations[message.conversationId] = conversation.copyWith(
          messageIds: ids,
        );
      }
    } else {
      await _reloadConversation(message.conversationId);
    }
    _markToolEventsLoadedEmpty(message.id);
    return message;
  }

  @override
  Future<void> insertMessageAt(ChatMessage message, int ordinal) async {
    await _repo.insertMessageAt(message, ordinal);
    await _reloadMessages(message.conversationId);
    _loadedToolEventMessages.remove(message.id);
    _loadedAnswerReviewMessages.remove(message.id);
  }

  @override
  Future<bool> moveMessageBefore({
    required String conversationId,
    required String messageId,
    required String beforeMessageId,
  }) async {
    final moved = await _repo.moveMessageBefore(
      conversationId: conversationId,
      messageId: messageId,
      beforeMessageId: beforeMessageId,
    );
    if (!moved) return false;
    final list = _messages[conversationId];
    if (list != null) {
      final from = list.indexWhere((m) => m.id == messageId);
      final to = list.indexWhere((m) => m.id == beforeMessageId);
      if (from >= 0 && to >= 0 && from != to) {
        final message = list.removeAt(from);
        list.insert(to > from ? to - 1 : to, message);
      }
    }
    final conversation = _conversations[conversationId];
    if (conversation != null && conversation.messageIds.contains(messageId)) {
      final ids = List<String>.of(conversation.messageIds);
      ids.remove(messageId);
      final target = ids.indexOf(beforeMessageId);
      ids.insert(target < 0 ? ids.length : target, messageId);
      _conversations[conversationId] = conversation.copyWith(messageIds: ids);
    }
    return true;
  }

  @override
  Future<void> addMessageDirectly(
    String conversationId,
    ChatMessage message,
  ) async {
    await _repo.appendMessage(message, touchConversation: false);
    final usage = message.usageMeta;
    if (usage != null) {
      _openCodeUsage[message.id] = usage;
    } else {
      _openCodeUsage.remove(message.id);
    }
    final list = _messages[conversationId];
    if (list != null && !list.any((m) => m.id == message.id)) {
      list.add(message);
    }
    _messageById[message.id] = message;
    final conversation = _conversations[conversationId];
    if (conversation != null) {
      if (!conversation.messageIds.contains(message.id)) {
        _conversations[conversationId] = conversation.copyWith(
          messageIds: [...conversation.messageIds, message.id],
        );
      }
    }
    _markToolEventsLoadedEmpty(message.id);
  }

  @override
  Future<void> restoreConversation(
    Conversation conversation,
    List<ChatMessage> messages,
  ) async {
    await _repo.restoreConversation(conversation, messages);
    // Drop cache entries for rows the restore replaced/deleted.
    final previous = _messages[conversation.id];
    if (previous != null) {
      for (final message in previous) {
        _messageById.remove(message.id);
        _toolEvents.remove(message.id);
        _loadedToolEventMessages.remove(message.id);
        _toolSummaries.remove(message.id);
        _loadedSummaryMessages.remove(message.id);
        _answerReviews.remove(message.id);
        _loadedAnswerReviewMessages.remove(message.id);
        _removeVideoPartCache(message.id);
        _loadedVideoPartMessages.remove(message.id);
        _fileRecords.remove(message.id);
        _signatures.remove(message.id);
        _openCodeUsage.remove(message.id);
      }
    }
    _conversations[conversation.id] =
        await _repo.getConversation(conversation.id) ??
        conversation.copyWith(messageIds: messages.map((m) => m.id).toList());
    _loadedMessageConversations.add(conversation.id);
    final decorated = <ChatMessage>[];
    for (final message in messages) {
      final usage = message.usageMeta;
      if (usage == null) {
        _openCodeUsage.remove(message.id);
      } else {
        _openCodeUsage[message.id] = usage;
      }
      final next = _decorateUsage(message);
      decorated.add(next);
      _messageById[message.id] = next;
      _loadedToolEventMessages.remove(message.id);
      _loadedAnswerReviewMessages.remove(message.id);
      _removeVideoPartCache(message.id);
      _loadedVideoPartMessages.remove(message.id);
    }
    _messages[conversation.id] = decorated;
  }

  @override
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
    MessageUsage? usageMeta,
  }) async {
    await _repo.updateMessage(
      messageId,
      content: content,
      totalTokens: totalTokens,
      promptTokens: promptTokens,
      completionTokens: completionTokens,
      cachedTokens: cachedTokens,
      isStreaming: isStreaming,
      reasoningText: reasoningText,
      reasoningStartAt: reasoningStartAt,
      reasoningFinishedAt: reasoningFinishedAt,
      processFinishedAt: processFinishedAt,
      processStartedAt: processStartedAt,
      translation: translation,
      reasoningSegmentsJson: reasoningSegmentsJson,
      aiTeamProposalsJson: aiTeamProposalsJson,
    );

    if (usageMeta != null) {
      await _repo.setProviderArtifact(
        messageId,
        kOpenCodeUsageKind,
        jsonEncode(usageMeta.toJson()),
      );
      _openCodeUsage[messageId] = usageMeta;
    }

    final cached = _messageById[messageId];
    if (cached != null) {
      final messages = _messages[cached.conversationId];
      final index = messages?.indexWhere((m) => m.id == messageId) ?? -1;
      if (messages != null && index >= 0) {
        final message = messages[index];
        messages[index] = message.copyWith(
          content: content ?? message.content,
          totalTokens: totalTokens ?? message.totalTokens,
          promptTokens: promptTokens ?? message.promptTokens,
          completionTokens: completionTokens ?? message.completionTokens,
          cachedTokens: cachedTokens ?? message.cachedTokens,
          isStreaming: isStreaming ?? message.isStreaming,
          reasoningText: reasoningText ?? message.reasoningText,
          reasoningStartAt: reasoningStartAt ?? message.reasoningStartAt,
          reasoningFinishedAt:
              reasoningFinishedAt ?? message.reasoningFinishedAt,
          processFinishedAt: processFinishedAt ?? message.processFinishedAt,
          processStartedAt: processStartedAt ?? message.processStartedAt,
          translation: translation ?? message.translation,
          reasoningSegmentsJson:
              reasoningSegmentsJson ?? message.reasoningSegmentsJson,
          aiTeamProposalsJson:
              aiTeamProposalsJson ?? message.aiTeamProposalsJson,
          usageMetaJson: usageMeta == null
              ? message.usageMetaJson
              : jsonEncode(usageMeta.toJson()),
        );
        _messageById[messageId] = messages[index];
      }
    }
  }

  @override
  Future<bool> deleteMessage(String messageId) async {
    var removed = _messageById[messageId];
    removed ??= await _repo.getMessage(messageId);
    final deleted = await _repo.deleteMessage(messageId);
    if (!deleted) return false;
    if (removed != null) {
      final conversationId = removed.conversationId;
      if (_loadedMessageConversations.contains(conversationId)) {
        await _reloadMessages(conversationId);
      } else {
        final conversation = await _repo.getConversation(conversationId);
        if (conversation != null) {
          _conversations[conversationId] = conversation;
        }
      }
    }
    _messageById.remove(messageId);
    _openCodeUsage.remove(messageId);
    _toolEvents.remove(messageId);
    _loadedToolEventMessages.remove(messageId);
    _answerReviews.remove(messageId);
    _loadedAnswerReviewMessages.remove(messageId);
    _removeVideoPartCache(messageId);
    _loadedVideoPartMessages.remove(messageId);
    _fileRecords.remove(messageId);
    _signatures.remove(messageId);
    return true;
  }

  @override
  Future<ChatMessage?> appendMessageVersion({
    required String messageId,
    required String content,
  }) async {
    final original = _messageById[messageId];
    if (original == null) return null;

    final conversation = _conversations[original.conversationId];
    if (conversation == null) return null;

    final groupId = original.groupId ?? original.id;
    var maxVersion = -1;
    for (final message
        in _messages[original.conversationId] ?? const <ChatMessage>[]) {
      if ((message.groupId ?? message.id) == groupId &&
          message.version > maxVersion) {
        maxVersion = message.version;
      }
    }

    final newMessage = ChatMessage(
      role: original.role,
      content: content,
      conversationId: original.conversationId,
      modelId: original.modelId,
      providerId: original.providerId,
      totalTokens: null,
      isStreaming: false,
      groupId: groupId,
      version: maxVersion + 1,
    );

    await _repo.appendMessageVersion(groupId: groupId, message: newMessage);
    final list = _messages[original.conversationId];
    if (list != null) list.add(newMessage);
    _messageById[newMessage.id] = newMessage;
    _conversations[original.conversationId] = conversation.copyWith(
      messageIds: [...conversation.messageIds, newMessage.id],
      versionSelections: {
        ...conversation.versionSelections,
        groupId: newMessage.version,
      },
      updatedAt: DateTime.now(),
    );
    _markToolEventsLoadedEmpty(newMessage.id);
    return newMessage;
  }

  // ---------------------------------------------------------------------------
  // Tool parts / artifacts
  // ---------------------------------------------------------------------------

  @override
  Future<void> setToolEvents(
    String assistantMessageId,
    List<Map<String, dynamic>> events,
  ) async {
    // During a live turn the assistant row is streaming and a result-less
    // placeholder is still pending. A restored/migrated history is not
    // streaming: an approved/auto part without a result was interrupted.
    final live = _findCachedMessage(assistantMessageId)?.isStreaming ?? false;
    final drafts = <ToolPartDraft>[];
    for (final event in events) {
      final draft = toolPartDraftFromLegacyEvent(event);
      drafts.add(
        live
            ? ToolPartDraft(
                toolCallId: draft.toolCallId,
                toolName: draft.toolName,
                argumentsJson: draft.argumentsJson,
                content: draft.content,
                approvalState: draft.approvalState,
                status: deriveRuntimeToolPartStatus(
                  approvalState: draft.approvalState,
                  content: draft.content,
                ),
                metadataJson: draft.metadataJson,
              )
            : draft,
      );
    }
    await _repo.replaceToolEvents(assistantMessageId, drafts);
    await _reloadToolEvents([assistantMessageId]);
  }

  @override
  Future<void> upsertToolEvent(
    String assistantMessageId, {
    required String id,
    required String name,
    required Map<String, dynamic> arguments,
    String? content,
    String? approvalState,
    Map<String, dynamic>? extras,
  }) async {
    await _repo.upsertToolEvent(
      assistantMessageId: assistantMessageId,
      id: id,
      name: name,
      arguments: arguments,
      content: content,
      approvalState: approvalState,
      extras: extras,
    );
    await _reloadToolEvents([assistantMessageId]);
  }

  @override
  Future<Map<String, dynamic>?> getLatestTodoEvent(String conversationId) {
    return _repo.getLatestTodoEvent(conversationId);
  }

  @override
  Future<bool> hasCompletedTodoEvent(String conversationId) {
    return _repo.hasCompletedTodoEvent(conversationId);
  }

  @override
  Future<bool> setToolEventApprovalState(
    String assistantMessageId, {
    required String id,
    required String approvalState,
    String? content,
  }) async {
    // The approval path can supply a result (approve) or a denial message;
    // apply the same file_read persisted-preview policy as the other writers.
    String? boundedContent = content;
    if (content != null && id.trim().isNotEmpty) {
      final detail = await _repo.loadToolEventDetail(
        assistantMessageId: assistantMessageId,
        toolCallId: id,
      );
      boundedContent = boundPersistedToolResult(
        detail?['name']?.toString() ?? '',
        content,
      );
    }
    final updated = await _repo.setToolEventApprovalState(
      assistantMessageId: assistantMessageId,
      id: id,
      approvalState: approvalState,
      content: boundedContent,
    );
    if (!updated) return false;
    await _reloadToolEvents([assistantMessageId]);
    return true;
  }

  @override
  Future<void> setGeminiThoughtSignature(
    String assistantMessageId,
    String signature,
  ) async {
    await _repo.setProviderArtifact(
      assistantMessageId,
      kGeminiThoughtSignatureKind,
      signature,
    );
    _signatures[assistantMessageId] = signature;
  }

  @override
  Future<void> removeGeminiThoughtSignature(String assistantMessageId) async {
    await _repo.deleteProviderArtifact(
      assistantMessageId,
      kGeminiThoughtSignatureKind,
    );
    _signatures.remove(assistantMessageId);
  }

  @override
  Future<void> addFileRecord(String messageId, FileRecord record) async {
    await _repo.upsertFileRecord(messageId, record);
    final records = List<FileRecord>.of(getFileRecords(messageId))
      ..removeWhere((item) => item.path == record.path)
      ..add(record);
    _fileRecords[messageId] = records;
  }

  @override
  Future<void> setWorkspaceConfig(
    String conversationId,
    WorkspaceConfig? config,
  ) async {
    if (config == null || config.mode == WorkspaceMode.inheritProject) {
      await _repo.deleteWorkspaceBinding(conversationId);
      _workspaceConfigs.remove(conversationId);
      return;
    }
    await _repo.setWorkspaceBinding(conversationId, config);
    _workspaceConfigs[conversationId] = config;
  }

  @override
  Future<void> upsertContextCheckpoint(ContextCheckpoint checkpoint) async {
    await _repo.upsertContextCheckpoint(checkpoint);
    await _reloadContextCheckpointsFor(checkpoint.conversationId);
  }

  @override
  Future<void> updateContextCheckpointSummary({
    required String id,
    required String summary,
    int? summaryTokens,
  }) async {
    await _repo.updateContextCheckpointSummary(
      id: id,
      summary: summary,
      summaryTokens: summaryTokens,
    );
    await _reloadAllContextCheckpoints();
  }

  @override
  Future<void> applyNewCheckpointSupersedingPrevious(
    ContextCheckpoint next, {
    required ContextCheckpointSupersedeReason reason,
  }) async {
    await _repo.applyNewCheckpointSupersedingPrevious(next, reason: reason);
    await _reloadContextCheckpointsFor(next.conversationId);
  }

  @override
  Future<void> setContextCheckpointStatus(
    String id,
    ContextCheckpointStatus status, {
    ContextCheckpointSupersedeReason? supersedeReason,
  }) async {
    await _repo.setContextCheckpointStatus(
      id,
      status,
      supersedeReason: supersedeReason,
    );
    await _reloadAllContextCheckpoints();
  }

  @override
  Future<void> restoreContextCheckpoint(String id) async {
    await _repo.restoreContextCheckpoint(id);
    await _reloadAllContextCheckpoints();
  }

  @override
  Future<void> deleteContextCheckpointPermanently(String id) async {
    await _repo.deleteContextCheckpointPermanently(id);
    await _reloadAllContextCheckpoints();
  }

  // ---------------------------------------------------------------------------
  // Fork / reset
  // ---------------------------------------------------------------------------

  @override
  Future<Conversation> forkConversation({
    required String title,
    required String? assistantId,
    required List<ChatMessage> sourceMessages,
    Map<String, int>? versionSelections,
    List<ContextCheckpoint> contextCheckpoints = const <ContextCheckpoint>[],
  }) async {
    final conversation = await _repo.forkConversation(
      title: title,
      assistantId: assistantId,
      sourceMessages: sourceMessages,
      versionSelections: versionSelections,
      contextCheckpoints: contextCheckpoints,
    );
    _conversations[conversation.id] = conversation;
    final cloned = await _repo.getMessages(conversation.id);
    final decorated = <ChatMessage>[];
    for (final message in cloned) {
      decorated.add(_decorateUsage(message));
    }
    _messages[conversation.id] = decorated;
    _loadedMessageConversations.add(conversation.id);
    for (final message in decorated) {
      _messageById[message.id] = message;
    }
    _loadedUsageConversations.remove(conversation.id);

    for (var i = 0; i < sourceMessages.length && i < cloned.length; i++) {
      final records = getFileRecords(sourceMessages[i].id);
      if (records.isNotEmpty) {
        _fileRecords[cloned[i].id] = List<FileRecord>.of(records);
      }
    }
    // Manual checkpoints were cloned inside the fork transaction; refresh the
    // in-memory cache so the new conversation can render the summary at once.
    await _reloadContextCheckpointsFor(conversation.id);
    // The fork copies parts, so the new conversation must be usable
    // immediately (the UI switches to it without a reload).
    await ensureConversationLoaded(conversation.id);
    return conversation;
  }

  @override
  Future<void> optimize() async {
    // VACUUM needs an exclusive lock; a concurrent read-only patrol would make
    // it return SQLITE_BUSY (and its handle would block family swaps below).
    await suspendIntegrityPatrol();
    try {
      final lock = await ChatMaintenanceLock.acquire(
        directory,
        purpose: 'vacuum',
      );
      try {
        await _db.checkpointAndTruncate();
        await _db.customStatement('VACUUM');
        await _db.checkpointAndTruncate();
        await _reloadAll();
      } finally {
        await lock.release();
      }
    } finally {
      // Resume the patrol even when VACUUM failed or could not take the lock.
      _scheduleIntegrityCheck();
    }
  }

  @override
  Future<void> clearAllRows() async {
    await _db.transaction(() async {
      // Cascades messages, parts, artifacts, file records, and bindings.
      await _db.delete(_db.conversationRows).go();
    });
    await _reloadAll();
  }

  @override
  Future<void> clearAllData() async {
    // Must run before `_db.close()`: the gate below deletes/renames the family
    // and Windows will not do that while the patrol still holds a handle.
    await suspendIntegrityPatrol();
    await _db.close();
    _initialized = false;
    final lock = await ChatMaintenanceLock.acquire(
      directory,
      purpose: 'clear-all-data',
    );
    try {
      // §8.10: write the reset marker before deleting anything. The marker
      // means "never import Hive"; the installation gate owns the deletion and
      // the post-reset empty database.
      await files.writeJsonAtomically(files.resetMarker, <String, dynamic>{
        'format': 1,
        'requestedAtUtc': DateTime.now().toUtc().toIso8601String(),
        'databaseId': (await probeDatabase(files.database)).databaseId,
      });
      final result = await DatabaseInstallationGate(
        directory: directory,
        appVersion: appVersion,
      ).ensureReady();
      if (!result.isReady) {
        throw StateError('Chat storage reset failed: ${result.message}');
      }
      await _openAndLoad();
    } catch (_) {
      // Never leave a populated cache over a closed/deleted database. Try to
      // reopen; if that also fails the facade is marked uninitialized so the
      // next init() re-runs admission instead of serving stale rows.
      try {
        await _openAndLoad();
      } catch (_) {
        _initialized = false;
      }
      rethrow;
    } finally {
      await lock.release();
    }
  }

  Future<void> _openAndLoad() async {
    _db = AppDatabase.open(files.database, background: background);
    // Reset/restore paths; full verification is intentional here (rare).
    await _db.verifyHealthy();
    _repo = ChatRepository(_db);
    await _reloadAll();
    _initialized = true;
    // This is a fresh/restored database; the launch-time WAL measurement no
    // longer describes it.
    _hadNonEmptyWalAtOpen = false;
    _scheduleIntegrityCheck();
  }

  // ---------------------------------------------------------------------------
  // Cache internals
  // ---------------------------------------------------------------------------

  Future<void> _reloadAll() async {
    _conversations.clear();
    _messages.clear();
    _loadedMessageConversations.clear();
    _messageById.clear();
    _fileRecords.clear();
    _workspaceConfigs.clear();
    _signatures.clear();
    _openCodeUsage.clear();
    _loadedUsageConversations.clear();
    _toolEvents.clear();
    _loadedToolEventMessages.clear();
    _toolSummaries.clear();
    _loadedSummaryMessages.clear();
    _answerReviews.clear();
    _loadedAnswerReviewMessages.clear();
    _videoParts.clear();
    _videoPartUserIndex.clear();
    _loadedVideoPartMessages.clear();
    _contextCheckpoints.clear();

    final conversations = await _repo.listConversations();
    for (final conversation in conversations) {
      _conversations[conversation.id] = conversation;
    }

    _fileRecords.addAll(await _repo.allFileRecordsGrouped());
    _workspaceConfigs.addAll(await _repo.allWorkspaceBindings());
    _signatures.addAll(
      await _repo.allProviderArtifactsOfKind(kGeminiThoughtSignatureKind),
    );
    await _reloadAllContextCheckpoints();
  }

  Future<void> _reloadAllContextCheckpoints() async {
    _contextCheckpoints.clear();
    for (final checkpoint in await _repo.allContextCheckpoints()) {
      (_contextCheckpoints[checkpoint.conversationId] ??= <ContextCheckpoint>[])
          .add(checkpoint);
    }
  }

  Future<void> _reloadContextCheckpointsFor(String conversationId) async {
    final rows = await _repo.listContextCheckpoints(conversationId);
    if (rows.isEmpty) {
      _contextCheckpoints.remove(conversationId);
    } else {
      _contextCheckpoints[conversationId] = rows;
    }
  }

  ChatMessage _decorateUsage(ChatMessage message) {
    final usage = message.usageMeta ?? _openCodeUsage[message.id];
    if (usage == null) return message;
    return message.copyWith(usageMetaJson: jsonEncode(usage.toJson()));
  }

  Future<void> _loadUsageForConversation(String conversationId) async {
    final messages = _messages[conversationId] ?? const <ChatMessage>[];
    final ids = <String>[
      for (final message in messages)
        if (message.id.isNotEmpty) message.id,
    ];
    final raw = ids.isEmpty
        ? const <String, String>{}
        : await _repo.providerArtifactsForMessages(kOpenCodeUsageKind, ids);
    final parsed = _parseUsageArtifacts(raw);
    final idSet = ids.toSet();
    _openCodeUsage.removeWhere(
      (key, _) =>
          _messageById[key]?.conversationId == conversationId &&
          !idSet.contains(key),
    );
    _openCodeUsage.addAll(parsed);
    final decorated = <ChatMessage>[];
    for (final message in messages) {
      final next = _decorateUsage(message);
      decorated.add(next);
      _messageById[next.id] = next;
    }
    _messages[conversationId] = decorated;
    _loadedUsageConversations.add(conversationId);
  }

  Map<String, MessageUsage> _parseUsageArtifacts(Map<String, String> raw) {
    final parsed = <String, MessageUsage>{};
    for (final entry in raw.entries) {
      final usage = MessageUsage.tryParse(entry.value);
      if (usage != null) parsed[entry.key] = usage;
    }
    return parsed;
  }

  void _applyUsageToCache(String messageId, MessageUsage? usage) {
    final cached = _messageById[messageId];
    if (cached == null) return;
    final updated = cached.copyWith(
      usageMetaJson: usage == null ? null : jsonEncode(usage.toJson()),
    );
    _messageById[messageId] = updated;
    final messages = _messages[cached.conversationId];
    final index = messages?.indexWhere((m) => m.id == messageId) ?? -1;
    if (messages != null && index >= 0) {
      messages[index] = updated;
    }
  }

  Future<void> _reloadConversation(String conversationId) async {
    final conversation = await _repo.getConversation(conversationId);
    if (conversation == null) {
      final previous = _messages.remove(conversationId);
      if (previous != null) {
        for (final message in previous) {
          _openCodeUsage.remove(message.id);
        }
      }
      _loadedMessageConversations.remove(conversationId);
      _loadedUsageConversations.remove(conversationId);
      _conversations.remove(conversationId);
      return;
    }
    _conversations[conversationId] = conversation;
    await _reloadMessages(conversationId);
  }

  Future<void> _reloadMessages(String conversationId) async {
    final hadUsageLoaded = _loadedUsageConversations.remove(conversationId);
    final previous = _messages[conversationId];
    if (previous != null) {
      for (final message in previous) {
        _messageById.remove(message.id);
        _toolEvents.remove(message.id);
        _loadedToolEventMessages.remove(message.id);
        _toolSummaries.remove(message.id);
        _loadedSummaryMessages.remove(message.id);
        _answerReviews.remove(message.id);
        _loadedAnswerReviewMessages.remove(message.id);
        _removeVideoPartCache(message.id);
        _loadedVideoPartMessages.remove(message.id);
        _fileRecords.remove(message.id);
        _signatures.remove(message.id);
      }
    }
    final messages = await _repo.getMessages(conversationId);
    // Drop usage entries only for rows that genuinely disappeared from this
    // conversation. The artifact map is also the source for decorating the
    // freshly loaded messages, so purging every previous id here would erase
    // cost after any reload of an already-loaded conversation.
    if (previous != null) {
      final currentIds = messages.map((m) => m.id).toSet();
      for (final message in previous) {
        if (!currentIds.contains(message.id)) {
          _openCodeUsage.remove(message.id);
        }
      }
    }
    final decorated = <ChatMessage>[];
    for (final message in messages) {
      decorated.add(_decorateUsage(message));
    }
    _messages[conversationId] = decorated;
    _loadedMessageConversations.add(conversationId);
    for (final message in decorated) {
      _messageById[message.id] = message;
    }
    final conversation = await _repo.getConversation(conversationId);
    if (conversation != null) {
      _conversations[conversationId] = conversation;
    }
    if (hadUsageLoaded) {
      await _loadUsageForConversation(conversationId);
    }
  }

  Future<void> _reloadToolEvents(Iterable<String> messageIds) async {
    final ids = messageIds.where((id) => id.isNotEmpty).toSet().toList();
    if (ids.isEmpty) return;
    final parts = await _repo.toolPartsForMessages(ids);
    final byMessage = <String, List<MessagePartRow>>{};
    for (final part in parts) {
      (byMessage[part.messageId] ??= <MessagePartRow>[]).add(part);
    }
    for (final id in ids) {
      final rows = byMessage[id] ?? const <MessagePartRow>[];
      final events = <Map<String, dynamic>>[];
      final summaries = <ToolPartSummary>[];
      for (final row in rows) {
        if (row.kind != kToolPartKind) continue;
        final event = toolEventFromStoredPart(
          toolCallId: row.toolCallId,
          toolName: row.toolName,
          argumentsJson: row.argumentsJson,
          content: row.content,
          approvalState: row.approvalState ?? kApprovalAuto,
          metadataJson: row.metadataJson,
        );
        events.add(event);
        summaries.add(
          ToolPartSummary(
            partId: row.partId,
            messageId: id,
            ordinal: row.ordinal,
            toolCallId: row.toolCallId,
            toolName: row.toolName,
            approvalState: row.approvalState ?? kApprovalAuto,
            status: row.status,
            contentLengthChars: row.content?.length ?? 0,
            argumentsLengthChars: row.argumentsJson?.length ?? 0,
            argumentsPreview: (row.argumentsJson ?? '').length <= 256
                ? row.argumentsJson
                : row.argumentsJson!.substring(0, 256),
            updatedAt: DateTime.fromMillisecondsSinceEpoch(row.updatedAtMs),
            eagerContent:
                (row.status == kPartStatusPending ||
                    row.status == kPartStatusDenied ||
                    row.toolName == 'ask_user')
                ? row.content
                : null,
            eagerArgumentsJson:
                (row.status == kPartStatusPending ||
                    row.status == kPartStatusDenied ||
                    (row.toolName != null &&
                        kEagerSummaryToolNames.contains(row.toolName)))
                ? row.argumentsJson
                : null,
            searchProvider: _metadataValue(row.metadataJson, 'searchProvider'),
            searchFallbackFrom: _metadataValue(
              row.metadataJson,
              'searchFallbackFrom',
            ),
            webFetchSource: _metadataValue(row.metadataJson, 'webFetchSource'),
            diffAdded: _metadataIntValue(row.metadataJson, 'diffAdded'),
            diffRemoved: _metadataIntValue(row.metadataJson, 'diffRemoved'),
            imagePath: _metadataValue(row.metadataJson, 'imagePath'),
            generatedImagePath: _metadataValue(
              row.metadataJson,
              'generatedImagePath',
            ),
            generatedImageCount: _metadataIntValue(
              row.metadataJson,
              'generatedImageCount',
            ),
            imageSend: _metadataMap(row.metadataJson, 'imageSend'),
            subagentTrace: _metadataMap(row.metadataJson, 'subagentTrace'),
          ),
        );
      }
      _toolEvents[id] = events;
      _loadedToolEventMessages.add(id);
      _toolSummaries[id] = summaries;
      _loadedSummaryMessages.add(id);
    }
  }

  String? _metadataValue(String? metadataJson, String key) {
    final map = decodeJsonMap(metadataJson);
    return map[key]?.toString();
  }

  Map<String, dynamic>? _metadataMap(String? metadataJson, String key) {
    final raw = decodeJsonMap(metadataJson)[key];
    if (raw is Map) {
      return raw.map((k, v) => MapEntry(k.toString(), v));
    }
    return null;
  }

  int? _metadataIntValue(String? metadataJson, String key) {
    final raw = decodeJsonMap(metadataJson)[key];
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '');
  }

  ChatMessage? _findCachedMessage(String messageId) => _messageById[messageId];

  void _markToolEventsLoadedEmpty(String messageId) {
    _toolEvents.putIfAbsent(messageId, () => const <Map<String, dynamic>>[]);
    _loadedToolEventMessages.add(messageId);
    _toolSummaries.putIfAbsent(messageId, () => const <ToolPartSummary>[]);
    _loadedSummaryMessages.add(messageId);
    _loadedAnswerReviewMessages.add(messageId);
  }

  void _dropConversationCache(String id) {
    _conversations.remove(id);
    _loadedMessageConversations.remove(id);
    _loadedUsageConversations.remove(id);
    final messages = _messages.remove(id);
    if (messages != null) {
      for (final message in messages) {
        _messageById.remove(message.id);
        _openCodeUsage.remove(message.id);
        _toolEvents.remove(message.id);
        _loadedToolEventMessages.remove(message.id);
        _toolSummaries.remove(message.id);
        _loadedSummaryMessages.remove(message.id);
        _answerReviews.remove(message.id);
        _loadedAnswerReviewMessages.remove(message.id);
        _removeVideoPartCache(message.id);
        _loadedVideoPartMessages.remove(message.id);
        _fileRecords.remove(message.id);
        _signatures.remove(message.id);
      }
    }
    _contextCheckpoints.remove(id);
    _workspaceConfigs.remove(id);
  }
}

/// Read-only whole-file check for the deferred patrol.
///
/// Runs in its own isolate so a multi-hundred-MB scan never blocks the live
/// Drift connection, and always closes its handle (including on failure).
///
/// Returns null when healthy and an integrity/foreign-key finding otherwise.
/// Throws when the file cannot be opened or read; the caller logs that class
/// instead of persisting it as corruption.
String? _verifyDatabaseFileReadOnly(String path) {
  Database? db;
  try {
    db = sqlite3.open(path, mode: OpenMode.readOnly);
    db.execute('PRAGMA busy_timeout = 5000');
    final integrity = db.select('PRAGMA integrity_check');
    final value = integrity.isEmpty
        ? 'no result'
        : integrity.first.values.first?.toString();
    if (value != 'ok') return 'integrity_check: $value';
    final foreignKeys = db.select('PRAGMA foreign_key_check');
    if (foreignKeys.isNotEmpty) {
      return 'foreign_key_check: ${foreignKeys.length} row(s)';
    }
    return null;
  } finally {
    try {
      db?.close();
    } catch (_) {}
  }
}
