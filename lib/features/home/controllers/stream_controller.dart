import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/models/answer_review.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/token_usage.dart';
import '../../../core/services/agent/answer_review.dart'
    show AnswerReviewTurnSignals;
import '../../../core/services/agent/checkpoint/agent_run_journal.dart';
import '../../../core/services/agent/subagent.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/api/chat_api_service.dart';
import '../../../core/services/api/tool_result_images.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/chat/storage/message_part_codec.dart';
import '../../../core/services/video/video_model_capabilities.dart';
import '../../chat/widgets/chat_message_widget.dart';
import '../../../utils/markdown_media_sanitizer.dart';
import 'answer_review_stream_state.dart';
import 'streaming_content_notifier.dart';

export 'streaming_content_notifier.dart';
// P0-2: re-export the kernel hook types so callers wiring Phase-1 hooks via
// the `stream_ctrl` alias (GenerationContext consumers) can name them.
export '../../../core/services/agent/agent_loop.dart'
    show AgentLoopHooks, AgentLoopOptions;

/// Controller for managing streaming message generation.
///
/// This controller handles:
/// - Stream chunk processing (content, reasoning, tool calls, tool results)
/// - Stream throttling to reduce UI rebuild frequency
/// - Reasoning state management (including segments)
/// - Tool UI state management
/// - Inline image sanitization during streaming
///
/// The controller is designed to work alongside ChatController and be used
/// by the home page to handle streaming generation without cluttering the UI code.
class StreamController {
  StreamController({
    required ChatService chatService,
    required this.onStateChanged,
    required this.getSettingsProvider,
    required this.getCurrentConversationId,
    this.onStreamTick,
  }) : _chatService = chatService;

  final ChatService _chatService;

  /// Callback when state changes (trigger setState in the widget).
  /// NOTE: This should only be used for non-streaming state changes.
  /// For streaming content updates, use streamingContentNotifier instead.
  final VoidCallback onStateChanged;

  /// Optional callback fired during streaming updates (e.g., auto-scroll).
  final VoidCallback? onStreamTick;

  /// Lightweight notifier for streaming content updates.
  /// This avoids triggering full page rebuilds during streaming.
  final StreamingContentNotifier streamingContentNotifier =
      StreamingContentNotifier();

  /// Set of message IDs currently being streamed.
  /// Used to suppress onStateChanged calls during streaming.
  final Set<String> _activeStreamingIds = <String>{};

  /// Check if any message is currently streaming.
  bool get isAnyMessageStreaming => _activeStreamingIds.isNotEmpty;

  /// Mark a message as actively streaming.
  /// Also creates the StreamingContentNotifier for this message so that
  /// MessageListView can detect it and use ValueListenableBuilder.
  void markStreamingStarted(String messageId) {
    _activeStreamingIds.add(messageId);
    // Pre-create notifier so MessageListView can detect streaming state
    streamingContentNotifier.getNotifier(messageId);
  }

  /// Mark a message as no longer streaming.
  void markStreamingEnded(String messageId) {
    _activeStreamingIds.remove(messageId);
  }

  /// Call onStateChanged only if no messages are actively streaming.
  /// During streaming, UI updates are handled by ValueListenableBuilder.
  void _safeNotifyStateChanged() {
    if (_activeStreamingIds.isEmpty) {
      onStateChanged();
    }
  }

  /// Get current settings provider (for auto-collapse setting, etc.).
  final SettingsProvider Function() getSettingsProvider;

  /// Get current conversation ID (for checking if we should update UI).
  final String? Function() getCurrentConversationId;

  // ============================================================================
  // State Maps
  // ============================================================================

  /// Reasoning data per assistant message.
  final Map<String, ReasoningData> _reasoning = <String, ReasoningData>{};
  Map<String, ReasoningData> get reasoning => _reasoning;

  /// Reasoning segments per assistant message (for interleaved tool/thinking).
  final Map<String, List<ReasoningSegmentData>> _reasoningSegments =
      <String, List<ReasoningSegmentData>>{};
  Map<String, List<ReasoningSegmentData>> get reasoningSegments =>
      _reasoningSegments;

  /// Tool UI parts per assistant message.
  final Map<String, List<ToolUIPart>> _toolParts = <String, List<ToolUIPart>>{};
  Map<String, List<ToolUIPart>> get toolParts => _toolParts;

  /// Video-generation UI parts per assistant message (restored on load; live
  /// updates are pushed by the home controller from the job manager).
  final Map<String, VideoGenerationUIPart> _videoParts =
      <String, VideoGenerationUIPart>{};
  Map<String, VideoGenerationUIPart> get videoParts => _videoParts;

  void setVideoPart(String messageId, VideoGenerationUIPart? part) {
    if (part == null) {
      _videoParts.remove(messageId);
    } else {
      _videoParts[messageId] = part;
    }
  }

  /// Persisted answer-review cards per assistant message. Restored with the
  /// conversation; live state lives in [StreamingContentData].
  final Map<String, AnswerReviewRecord> _answerReviews =
      <String, AnswerReviewRecord>{};
  Map<String, AnswerReviewRecord> get answerReviews => _answerReviews;

  void setAnswerReview(String messageId, AnswerReviewRecord? record) {
    if (record == null) {
      _answerReviews.remove(messageId);
    } else {
      _answerReviews[messageId] = record;
    }
  }

  /// Gemini thought signatures per assistant message.
  final Map<String, String> _geminiThoughtSigs = <String, String>{};
  Map<String, String> get geminiThoughtSigs => _geminiThoughtSigs;

  /// 過程收褶 (process folding): explicit fold pins per assistant message
  /// (PLAN_PROCESS_FOLDING.md Phase 3). null → follow the live verdict (B2);
  /// true/false → the user's manual choice, pinned permanently (AnyBuff
  /// `isGroupOpen(explicit, live) = explicit ?? live`). In-memory only, the
  /// same lifecycle as the reasoning/tool-part state maps.
  final Map<String, bool> _processGroupExplicitOpen = <String, bool>{};
  Map<String, bool> get processGroupExplicitOpen => _processGroupExplicitOpen;

  /// Pin the process group's fold state after a manual header toggle. The
  /// pinned value wins over the run state from then on; the B1 forced-open
  /// contract (approval / ask_user cards) still bypasses it at render time.
  void setProcessGroupOpen(String messageId, bool open) {
    _processGroupExplicitOpen[messageId] = open;
    if (streamingContentNotifier.hasNotifier(messageId)) {
      // Actively streaming message: lightweight rebuild of that bubble only.
      streamingContentNotifier.forceRebuild(messageId);
    } else {
      // Non-streaming message: full page rebuild (same as toggleTranslation).
      onStateChanged();
    }
  }

  // ============================================================================
  // Throttle State
  // ============================================================================

  /// Throttle interval for streaming UI updates.
  static const Duration _streamThrottleInterval = Duration(milliseconds: 60);

  /// Throttle timers per message ID.
  final Map<String, Timer?> _streamThrottleTimers = <String, Timer?>{};

  /// Pending content to be applied on next throttle tick.
  final Map<String, String> _pendingStreamContent = <String, String>{};

  /// Pending total tokens per message, updated on each scheduleThrottledUpdate call.
  /// This avoids capturing totalTokens in the timer closure (??= creates the timer once).
  final Map<String, int> _pendingTotalTokens = <String, int>{};

  /// Delay before sanitizing inline base64 images.
  static const Duration _inlineImageSanitizeDelay = Duration(milliseconds: 120);

  /// Timers for inline image sanitization per message.
  final Map<String, Timer?> _inlineImageSanitizeTimers = <String, Timer?>{};

  /// Set of message IDs currently being sanitized.
  final Set<String> _inlineImageSanitizing = <String>{};

  // ============================================================================
  // Public Methods - State Access
  // ============================================================================

  /// Get reasoning data for a message.
  ReasoningData? getReasoningData(String messageId) => _reasoning[messageId];

  /// Set reasoning data for a message.
  void setReasoningData(String messageId, ReasoningData data) {
    _reasoning[messageId] = data;
  }

  /// Remove reasoning data for a message.
  void removeReasoningData(String messageId) {
    _reasoning.remove(messageId);
  }

  /// Get reasoning segments for a message.
  List<ReasoningSegmentData>? getReasoningSegments(String messageId) =>
      _reasoningSegments[messageId];

  /// Set reasoning segments for a message.
  void setReasoningSegments(
    String messageId,
    List<ReasoningSegmentData> segments,
  ) {
    _reasoningSegments[messageId] = segments;
  }

  /// Remove reasoning segments for a message.
  void removeReasoningSegments(String messageId) {
    _reasoningSegments.remove(messageId);
  }

  /// Get tool parts for a message.
  List<ToolUIPart>? getToolParts(String messageId) => _toolParts[messageId];

  /// Set tool parts for a message.
  void setToolParts(String messageId, List<ToolUIPart> parts) {
    _toolParts[messageId] = parts;
  }

  /// Merge UI-only extras into a live tool card. Used by the subagent runner
  /// to show child tool progress on the parent's `spawn_subagent` card while
  /// the helper is still working. No-op when the card is not in memory yet;
  /// the final tool-result chunk still carries the persisted extras.
  void updateToolPartExtras(
    String messageId,
    String toolCallId, {
    Map<String, dynamic>? subagentTrace,
  }) {
    final id = toolCallId.trim();
    if (id.isEmpty) return;
    final current = _toolParts[messageId];
    if (current == null || current.isEmpty) return;
    final parts = List<ToolUIPart>.of(current);
    var found = false;
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].id != id) continue;
      parts[i] = parts[i].copyWith(subagentTrace: subagentTrace);
      found = true;
      break;
    }
    if (!found) return;
    _toolParts[messageId] = dedupeToolPartsList(parts);
    streamingContentNotifier.notifyToolPartsUpdated(messageId);
  }

  /// Writes a lazily loaded detail back into the in-memory timeline part.
  ///
  /// The SQLite row remains the source of truth; this only avoids re-reading
  /// arguments/content/diff on the next expand in the same session. Returns
  /// true when a matching part was found.
  bool applyToolDetail(
    String messageId,
    String toolCallId,
    Map<String, dynamic> detail,
  ) {
    final id = toolCallId.trim();
    if (id.isEmpty) return false;
    final current = _toolParts[messageId];
    if (current == null || current.isEmpty) return false;
    final parts = List<ToolUIPart>.of(current);
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].id != id) continue;
      parts[i] = parts[i].withLoadedDetail(detail);
      _toolParts[messageId] = dedupeToolPartsList(parts);
      streamingContentNotifier.notifyToolPartsUpdated(messageId);
      return true;
    }
    return false;
  }

  /// Appends an already-finished tool part (no stream round involved) and
  /// notifies the tool-card listeners. Used by the Phase 3 user-initiated
  /// plan clear, which records a completed `write_todos(todos: [])` event.
  void appendCompletedToolPart(
    String messageId, {
    required String id,
    required String toolName,
    required Map<String, dynamic> arguments,
    required String content,
  }) {
    final parts = List<ToolUIPart>.of(_toolParts[messageId] ?? const []);
    parts.add(
      ToolUIPart(
        id: id,
        toolName: toolName,
        arguments: arguments,
        content: content,
        loading: false,
        contentLoaded: true,
        status: kPartStatusCompleted,
      ),
    );
    _toolParts[messageId] = dedupeToolPartsList(parts);
    streamingContentNotifier.notifyToolPartsUpdated(messageId);
  }

  /// Remove tool parts for a message.
  void removeToolParts(String messageId) {
    _toolParts.remove(messageId);
  }

  /// Clear all state for a message (reasoning, segments, tools).
  void clearMessageState(String messageId) {
    _reasoning.remove(messageId);
    _reasoningSegments.remove(messageId);
    _toolParts.remove(messageId);
    _videoParts.remove(messageId);
    _answerReviews.remove(messageId);
    _geminiThoughtSigs.remove(messageId);
    _processGroupExplicitOpen.remove(messageId);
    _cleanupStreamTimers(messageId);
  }

  /// Clear all state maps (for new conversation).
  void clearAllState() {
    _reasoning.clear();
    _reasoningSegments.clear();
    _toolParts.clear();
    _videoParts.clear();
    _answerReviews.clear();
    _geminiThoughtSigs.clear();
    _processGroupExplicitOpen.clear();
    _cancelAllTimers();
    streamingContentNotifier.clear();
  }

  // ============================================================================
  // Gemini Thought Signature Handling
  // ============================================================================

  /// Capture and strip Gemini thought signature from content. The persisted
  /// artifact is the bare JSON payload; old full-comment artifacts are
  /// normalized on the next write.
  String captureGeminiThoughtSignature(String content, String messageId) {
    if (content.isEmpty) return content;
    final captured = ChatApiService.stripGeminiThoughtSignature(content);
    final payload = captured.payload;
    if (payload != null && payload.isNotEmpty) {
      if (_geminiThoughtSigs[messageId] != payload) {
        _geminiThoughtSigs[messageId] = payload;
        unawaited(_chatService.setGeminiThoughtSignature(messageId, payload));
      }
    }
    return captured.cleaned;
  }

  /// Drop the signature captured by a failed attempt before a retry starts.
  /// The regenerated text will not match the old signature, so replaying it
  /// would trigger `400 Corrupted thought signature`.
  void clearGeminiThoughtSignature(String messageId) {
    _geminiThoughtSigs.remove(messageId);
    unawaited(_chatService.removeGeminiThoughtSignature(messageId));
  }

  /// Append Gemini thought signature for API calls (when sending history).
  String appendGeminiThoughtSignatureForApi(
    ChatMessage message,
    String content,
  ) {
    final sig =
        _geminiThoughtSigs[message.id] ??
        _chatService.getGeminiThoughtSignature(message.id);
    if (sig == null || sig.isEmpty) return content;
    return ChatApiService.appendGeminiThoughtSignature(content, sig);
  }

  /// Clear Gemini thought signatures map.
  void clearGeminiThoughtSigs() {
    _geminiThoughtSigs.clear();
  }

  // ============================================================================
  // Reasoning Serialization
  // ============================================================================

  /// Serialize reasoning segments to JSON string.
  String serializeReasoningSegments(List<ReasoningSegmentData> segments) {
    final list = segments
        .map(
          (s) => {
            'text': s.text,
            'startAt': s.startAt?.toIso8601String(),
            'finishedAt': s.finishedAt?.toIso8601String(),
            'expanded': s.expanded,
            'toolStartIndex': s.toolStartIndex,
          },
        )
        .toList();
    return _encodeJson(list);
  }

  /// Deserialize reasoning segments from JSON string.
  List<ReasoningSegmentData> deserializeReasoningSegments(String? json) {
    if (json == null || json.isEmpty) return [];
    try {
      final list = _decodeJson(json) as List;
      return list.map((item) {
        final s = ReasoningSegmentData();
        s.text = item['text'] ?? '';
        s.startAt = item['startAt'] != null
            ? DateTime.parse(item['startAt'])
            : null;
        s.finishedAt = item['finishedAt'] != null
            ? DateTime.parse(item['finishedAt'])
            : null;
        s.expanded = item['expanded'] ?? false;
        s.toolStartIndex = (item['toolStartIndex'] as int?) ?? 0;
        return s;
      }).toList();
    } catch (_) {
      return [];
    }
  }

  // Simple JSON encode/decode to avoid importing dart:convert in this file
  String _encodeJson(dynamic obj) {
    return _jsonEncode(obj);
  }

  dynamic _decodeJson(String json) {
    return _jsonDecode(json);
  }

  // ============================================================================
  // Tool Parts Deduplication
  // ============================================================================

  /// Deduplicate tool UI parts by id or by name+args when id is empty.
  List<ToolUIPart> dedupeToolPartsList(List<ToolUIPart> parts) {
    final completedNoIdBases = <String>{
      for (final p in parts)
        if (p.id.trim().isEmpty && _hasToolContent(p.content))
          _toolDedupeBase(p.toolName, p.arguments),
    };
    final seen = <String>{};
    final out = <ToolUIPart>[];
    for (final p in parts) {
      if (p.id.trim().isEmpty &&
          !_hasToolContent(p.content) &&
          completedNoIdBases.contains(
            _toolDedupeBase(p.toolName, p.arguments),
          )) {
        continue;
      }
      final key = _toolDedupeKey(
        id: p.id,
        name: p.toolName,
        arguments: p.arguments,
        content: p.content,
      );
      if (seen.add(key)) out.add(p);
    }
    return out;
  }

  /// UI-only extras of the persisted tool event matching a streamed result
  /// (by id, falling back to name when the event carries no id).
  Map<String, dynamic> _extrasForToolResult(
    String messageId,
    String resultId,
    String name,
    List<Map<String, dynamic>> Function(String messageId)? getToolEventsFromDb,
  ) {
    if (getToolEventsFromDb == null) return const <String, dynamic>{};
    // search_web, spawn_subagent and the file tools carry UI-only extras —
    // short-circuit so the tool-event box is never read for unrelated tools
    // (avoids extra reads per result in long agent runs).
    if (name != 'search_web' &&
        name != spawnSubagentToolName &&
        !name.startsWith('file_')) {
      return const <String, dynamic>{};
    }
    try {
      final events = getToolEventsFromDb(messageId);
      Map<String, dynamic> extrasOf(Map<String, dynamic> e) => {
        for (final key in ChatService.preservedToolEventExtraKeys)
          if (e[key] != null) key: e[key],
      };
      // Exact id wins across the whole list: a no-id legacy event with the
      // same tool name must never shadow the event that owns the extras.
      for (final e in events) {
        final eid = (e['id']?.toString() ?? '').trim();
        if (eid.isNotEmpty && eid == resultId) return extrasOf(e);
      }
      for (final e in events) {
        final eid = (e['id']?.toString() ?? '').trim();
        if (eid.isEmpty && (e['name']?.toString() ?? '') == name) {
          return extrasOf(e);
        }
      }
    } catch (_) {}
    return const <String, dynamic>{};
  }

  /// Deduplicate raw persisted tool events.
  List<Map<String, dynamic>> dedupeToolEvents(
    List<Map<String, dynamic>> events,
  ) {
    final completedNoIdBases = <String>{
      for (final e in events)
        if ((e['id']?.toString() ?? '').trim().isEmpty &&
            _hasToolContent(e['content']?.toString()))
          _toolDedupeBase(
            e['name']?.toString() ?? '',
            (e['arguments'] as Map?)?.cast<String, dynamic>() ??
                const <String, dynamic>{},
          ),
    };
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final e in events) {
      final id = (e['id']?.toString() ?? '').trim();
      final name = (e['name']?.toString() ?? '');
      final args =
          ((e['arguments'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{});
      if (id.isEmpty &&
          !_hasToolContent(e['content']?.toString()) &&
          completedNoIdBases.contains(_toolDedupeBase(name, args))) {
        continue;
      }
      final key = _toolDedupeKey(
        id: id,
        name: name,
        arguments: args,
        content: e['content']?.toString(),
      );
      if (seen.add(key)) out.add(e.map((k, v) => MapEntry(k.toString(), v)));
    }
    return out;
  }

  String _toolDedupeBase(String name, Map<String, dynamic> arguments) {
    return 'name:$name|args:${_encodeJson(arguments)}';
  }

  bool _hasToolContent(String? content) => content?.trim().isNotEmpty == true;

  String _toolDedupeKey({
    required String id,
    required String name,
    required Map<String, dynamic> arguments,
    String? content,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isNotEmpty) return 'id:$trimmedId';

    final base = _toolDedupeBase(name, arguments);
    final trimmedContent = content?.trim();
    if (trimmedContent == null || trimmedContent.isEmpty) return base;
    return '$base|content:$trimmedContent';
  }

  // ============================================================================
  // Stream Throttling
  // ============================================================================

  /// Schedule a throttled UI update for streaming content.
  ///
  /// This method uses StreamingContentNotifier to update only the streaming
  /// message widget, avoiding full page rebuilds that cause lag.
  void scheduleThrottledUpdate(
    String messageId,
    String conversationId,
    String content, {
    required void Function(String messageId, String content, int totalTokens)
    updateMessageInList,
    required int totalTokens,
  }) {
    _pendingStreamContent[messageId] = content;
    _pendingTotalTokens[messageId] = totalTokens;

    // Ensure notifier exists for this message
    streamingContentNotifier.getNotifier(messageId);

    _streamThrottleTimers[messageId] ??= Timer.periodic(
      _streamThrottleInterval,
      (_) {
        final pending = _pendingStreamContent[messageId];
        if (pending != null && getCurrentConversationId() == conversationId) {
          // Use latest totalTokens from mutable map (not the closure-captured value)
          final tokens = _pendingTotalTokens[messageId] ?? 0;
          // Use lightweight notifier instead of full page rebuild
          streamingContentNotifier.updateContent(messageId, pending, tokens);
          // Also update the message list data (without triggering rebuild)
          updateMessageInList(messageId, pending, tokens);
          onStreamTick?.call();
        }
      },
    );
  }

  /// Get pending stream content for a message.
  String? getPendingStreamContent(String messageId) =>
      _pendingStreamContent[messageId];

  /// Set pending stream content (used by inline image sanitizer).
  void setPendingStreamContent(String messageId, String content) {
    _pendingStreamContent[messageId] = content;
  }

  /// Cancel the throttle timer for a message without disposing the
  /// streaming notifier or the inline-image sanitiser. The next call to
  /// [scheduleThrottledUpdate] for the same id will recreate the timer.
  ///
  /// Used by the L1 retry path: when a `transient_retry` /
  /// `silent_interrupt_retry` status chunk arrives, the previous
  /// attempt's throttle timer must not race with the new attempt's
  /// content writes.
  void cancelThrottleTimer(String messageId) {
    _streamThrottleTimers[messageId]?.cancel();
    _streamThrottleTimers.remove(messageId);
    _pendingStreamContent.remove(messageId);
    _pendingTotalTokens.remove(messageId);
  }

  /// Clean up stream throttle timers for a message.
  void _cleanupStreamTimers(String messageId) {
    _streamThrottleTimers[messageId]?.cancel();
    _streamThrottleTimers.remove(messageId);
    _pendingStreamContent.remove(messageId);
    _pendingTotalTokens.remove(messageId);
    _inlineImageSanitizeTimers[messageId]?.cancel();
    _inlineImageSanitizeTimers.remove(messageId);
    _inlineImageSanitizing.remove(messageId);
    streamingContentNotifier.removeNotifier(messageId);
  }

  /// Clean up timers for a message (public API).
  void cleanupTimers(String messageId) {
    _cleanupStreamTimers(messageId);
  }

  /// Cancel all throttle timers.
  void _cancelAllTimers() {
    for (final timer in _streamThrottleTimers.values) {
      timer?.cancel();
    }
    _streamThrottleTimers.clear();
    _pendingStreamContent.clear();
    _pendingTotalTokens.clear();
    for (final timer in _inlineImageSanitizeTimers.values) {
      timer?.cancel();
    }
    _inlineImageSanitizeTimers.clear();
    _inlineImageSanitizing.clear();
  }

  // ============================================================================
  // Inline Image Sanitization
  // ============================================================================

  /// Schedule inline base64 image sanitization.
  void scheduleInlineImageSanitize(
    String messageId, {
    String? latestContent,
    bool immediate = false,
    required Future<void> Function(String messageId, String sanitizedContent)
    onSanitized,
  }) {
    // Quick pre-check to avoid needless timers
    final snapshot = latestContent ?? '';
    if (snapshot.isEmpty ||
        !snapshot.contains('data:image') ||
        !snapshot.contains('base64,')) {
      return;
    }

    // Debounce per message
    _inlineImageSanitizeTimers[messageId]?.cancel();
    _inlineImageSanitizeTimers[messageId] = Timer(
      immediate ? Duration.zero : _inlineImageSanitizeDelay,
      () async {
        if (_inlineImageSanitizing.contains(messageId)) return;
        _inlineImageSanitizing.add(messageId);
        try {
          String current = latestContent ?? '';
          if (current.isEmpty ||
              !current.contains('data:image') ||
              !current.contains('base64,')) {
            return;
          }

          final sanitized =
              await MarkdownMediaSanitizer.replaceInlineBase64Images(current);
          if (sanitized == current) return;

          // Keep throttled UI updates in sync
          _pendingStreamContent[messageId] = sanitized;
          await onSanitized(messageId, sanitized);
        } catch (_) {
          // Swallow errors to avoid crashing streaming UI
        } finally {
          _inlineImageSanitizing.remove(messageId);
          _inlineImageSanitizeTimers.remove(messageId);
        }
      },
    );
  }

  // ============================================================================
  // Stream Chunk Processing
  // ============================================================================

  /// Process a reasoning chunk from stream.
  Future<void> handleReasoningChunk(
    ChatStreamChunk chunk,
    StreamingState state, {
    required Future<void> Function(
      String messageId, {
      String? reasoningText,
      DateTime? reasoningStartAt,
      DateTime? processStartedAt,
      String? reasoningSegmentsJson,
    })
    updateReasoningInDb,
  }) async {
    if ((chunk.reasoning ?? '').isEmpty || !state.ctx.supportsReasoning) return;

    final messageId = state.messageId;
    final conversationId = state.conversationId;

    if (state.ctx.streamOutput) {
      final r = _reasoning[messageId] ?? ReasoningData();
      r.text += chunk.reasoning!;
      r.startAt ??= DateTime.now();
      // NOTE: Do not reset r.expanded here - preserve user's toggle state during streaming
      _reasoning[messageId] = r;
      // 過程收褶: first process event, if no tool call opened the turn.
      await _stampProcessStarted(
        messageId,
        at: r.startAt,
        persist: updateReasoningInDb,
      );

      // Add to reasoning segments for mixed display
      final segments =
          _reasoningSegments[messageId] ?? <ReasoningSegmentData>[];
      if (segments.isEmpty) {
        final newSegment = ReasoningSegmentData();
        newSegment.text = chunk.reasoning!;
        newSegment.startAt = DateTime.now();
        newSegment.expanded = false;
        newSegment.toolStartIndex = (_toolParts[messageId]?.length ?? 0);
        segments.add(newSegment);
        _clearProcessFinished(messageId);
      } else {
        final hasToolsAfterLastSegment =
            (_toolParts[messageId]?.isNotEmpty ?? false);
        final lastSegment = segments.last;
        if (hasToolsAfterLastSegment && lastSegment.finishedAt != null) {
          final newSegment = ReasoningSegmentData();
          newSegment.text = chunk.reasoning!;
          newSegment.startAt = DateTime.now();
          newSegment.expanded = false;
          newSegment.toolStartIndex = (_toolParts[messageId]?.length ?? 0);
          segments.add(newSegment);
          _clearProcessFinished(messageId);
        } else {
          lastSegment.text += chunk.reasoning!;
          lastSegment.startAt ??= DateTime.now();
        }
      }
      _reasoningSegments[messageId] = segments;

      await updateReasoningInDb(
        messageId,
        reasoningSegmentsJson: serializeReasoningSegments(segments),
      );

      // Update reasoning via StreamingContentNotifier for real-time UI updates
      // without triggering full page rebuild (only when viewing this conversation)
      if (getCurrentConversationId() == conversationId) {
        streamingContentNotifier.updateReasoning(
          messageId,
          reasoningText: r.text,
          reasoningStartAt: r.startAt,
        );
        onStreamTick?.call();
      }

      await updateReasoningInDb(
        messageId,
        reasoningText: r.text,
        reasoningStartAt: r.startAt,
      );
    } else {
      state.reasoningStartAt ??= DateTime.now();
      state.bufferedReasoning += chunk.reasoning!;
      await updateReasoningInDb(
        messageId,
        reasoningText: state.bufferedReasoning,
        reasoningStartAt: state.reasoningStartAt,
      );
    }
  }

  /// Process tool calls chunk from stream.
  Future<void> handleToolCallsChunk(
    ChatStreamChunk chunk,
    StreamingState state, {
    required Future<void> Function(String messageId, String json)
    updateReasoningSegmentsInDb,
    required Future<void> Function(
      String messageId,
      List<Map<String, dynamic>> events,
    )
    setToolEventsInDb,
    required List<Map<String, dynamic>> Function(String messageId)
    getToolEventsFromDb,
    required Future<void> Function(
      String messageId, {
      DateTime? processStartedAt,
    })
    updateReasoningInDb,
  }) async {
    if ((chunk.toolCalls ?? const []).isEmpty) return;

    final messageId = state.messageId;
    final conversationId = state.conversationId;

    // 過程收褶: a tool call can open the turn (tool-only models, or a
    // tool-first agent loop) — it is then the process start anchor.
    await _stampProcessStarted(
      messageId,
      at: null,
      persist: updateReasoningInDb,
    );

    // Finish any unfinished reasoning segment when tools start
    final segments = _reasoningSegments[messageId] ?? <ReasoningSegmentData>[];
    if (segments.isNotEmpty && segments.last.finishedAt == null) {
      segments.last.finishedAt = DateTime.now();
      final autoCollapse = getSettingsProvider().autoCollapseThinking;
      if (autoCollapse) {
        segments.last.expanded = false;
        final rd = _reasoning[messageId];
        if (rd != null) rd.expanded = false;
      }
      _reasoningSegments[messageId] = segments;
      await updateReasoningSegmentsInDb(
        messageId,
        serializeReasoningSegments(segments),
      );
    }

    // A new tool round re-opens the process group, so the previous end stamp
    // must go — the next idle transition re-freezes the header timer.
    _clearProcessFinished(messageId);

    // Add tool call placeholders
    final existing = List<ToolUIPart>.of(_toolParts[messageId] ?? const []);
    for (final c in chunk.toolCalls!) {
      existing.add(
        ToolUIPart(
          id: c.id,
          toolName: c.name,
          arguments: c.arguments,
          loading: true,
        ),
      );
    }
    if (getCurrentConversationId() == conversationId) {
      _toolParts[messageId] = dedupeToolPartsList(existing);
      // Notify via StreamingContentNotifier for real-time UI updates
      streamingContentNotifier.notifyToolPartsUpdated(messageId);
    }

    // Persist tool events
    try {
      final prev = getToolEventsFromDb(messageId);
      // P1-3 fix (write side, 2026-09-11): the toolCalls chunk carries the
      // round's reasoning-echo fields (transport-owned policy; the
      // single-round transport populates assistantExtras). Persist them onto
      // the placeholder event so
      // the §3.11 cross-turn replay can re-attach `reasoning_content` —
      // DeepSeek-family thinking mode rejects a resumed request whose
      // replayed assistant `tool_calls` message lacks the field (HTTP 400:
      // "The reasoning_content in the thinking mode must be passed back").
      // Writing at call time (not result time) also makes the echo durable
      // BEFORE the tool executes — a stronger checkpoint for approval /
      // ask_user pauses.
      final echoExtras = <String, dynamic>{};
      final assistantExtras = chunk.assistantExtras;
      if (assistantExtras != null) {
        final rc = assistantExtras['reasoning_content'];
        if (rc is String && rc.isNotEmpty) {
          echoExtras['reasoning_content'] = rc;
        }
        final rd = assistantExtras['reasoning_details'];
        if (rd is List && rd.isNotEmpty) {
          echoExtras['reasoning_details'] = rd;
        }
      }
      final newEvents = <Map<String, dynamic>>[
        ...prev,
        for (final c in chunk.toolCalls!)
          {
            'id': c.id,
            'name': c.name,
            'arguments': c.arguments,
            'content': null,
            ...echoExtras,
          },
      ];
      await setToolEventsInDb(messageId, dedupeToolEvents(newEvents));
    } catch (_) {}
  }

  /// Process tool results chunk from stream.
  Future<void> handleToolResultsChunk(
    ChatStreamChunk chunk,
    StreamingState state, {
    required Future<void> Function(
      String messageId, {
      required String id,
      required String name,
      required Map<String, dynamic> arguments,
      String? content,
    })
    upsertToolEventInDb,
    required Future<void> Function(
      String messageId, {
      DateTime? processFinishedAt,
    })
    updateReasoningInDb,
    List<Map<String, dynamic>> Function(String messageId)? getToolEventsFromDb,
  }) async {
    if ((chunk.toolResults ?? const []).isEmpty) return;

    final messageId = state.messageId;
    final conversationId = state.conversationId;

    final parts = List<ToolUIPart>.of(_toolParts[messageId] ?? const []);
    for (final r in chunk.toolResults!) {
      // UI-only extras (search provider trace) persisted by the executor
      // before the synthetic/result chunk arrives.
      final extras = _extrasForToolResult(
        messageId,
        r.id,
        r.name,
        getToolEventsFromDb,
      );
      int idx = -1;
      for (int i = 0; i < parts.length; i++) {
        if (parts[i].loading &&
            (parts[i].id == r.id ||
                (parts[i].id.isEmpty && parts[i].toolName == r.name))) {
          idx = i;
          break;
        }
      }
      if (idx >= 0) {
        parts[idx] = ToolUIPart(
          id: parts[idx].id,
          toolName: parts[idx].toolName,
          arguments: (r.arguments is Map && (r.arguments as Map).isNotEmpty)
              ? Map<String, dynamic>.from(r.arguments)
              : parts[idx].arguments,
          content: r.content,
          loading: false,
          searchProvider: extras['searchProvider']?.toString(),
          searchFallbackFrom: extras['searchFallbackFrom']?.toString(),
          webFetchSource: extras['webFetchSource']?.toString(),
          diffAdded: extras['diffAdded'] is num
              ? (extras['diffAdded'] as num).toInt()
              : null,
          diffRemoved: extras['diffRemoved'] is num
              ? (extras['diffRemoved'] as num).toInt()
              : null,
          diffText: extras['diffText']?.toString(),
          imagePath: extras['imagePath']?.toString(),
          generatedImagePath: extras['generatedImagePath']?.toString(),
          generatedImageCount: int.tryParse(
            (extras['generatedImageCount'] ?? '').toString(),
          ),
          subagentTrace: _toolTraceMap(extras['subagentTrace']),
        );
      } else {
        parts.add(
          ToolUIPart(
            id: r.id,
            toolName: r.name,
            arguments: r.arguments,
            content: r.content,
            loading: false,
            searchProvider: extras['searchProvider']?.toString(),
            searchFallbackFrom: extras['searchFallbackFrom']?.toString(),
            webFetchSource: extras['webFetchSource']?.toString(),
            diffAdded: extras['diffAdded'] is num
                ? (extras['diffAdded'] as num).toInt()
                : null,
            diffRemoved: extras['diffRemoved'] is num
                ? (extras['diffRemoved'] as num).toInt()
                : null,
            diffText: extras['diffText']?.toString(),
            imagePath: extras['imagePath']?.toString(),
            generatedImagePath: extras['generatedImagePath']?.toString(),
            generatedImageCount: int.tryParse(
              (extras['generatedImageCount'] ?? '').toString(),
            ),
            imageSend: _toolImageSendMap(extras['imageSend']),
            subagentTrace: _toolTraceMap(extras['subagentTrace']),
          ),
        );
      }
      try {
        final args = (r.arguments is Map)
            ? Map<String, dynamic>.from(r.arguments as Map)
            : <String, dynamic>{};
        await upsertToolEventInDb(
          messageId,
          id: r.id,
          name: r.name,
          arguments: args,
          content: r.content,
        );
      } catch (_) {}
    }
    // Update the in-memory tool parts BEFORE stamping the process end:
    // `_groupIsLive` reads `_toolParts[messageId]`, so stamping first would
    // see this round's just-completed tools as still `loading` and skip the
    // end stamp every time (the header timer then kept ticking until the
    // turn-end write repaired it).
    if (getCurrentConversationId() == conversationId) {
      _toolParts[messageId] = dedupeToolPartsList(parts);
      // Notify via StreamingContentNotifier for real-time UI updates
      streamingContentNotifier.notifyToolPartsUpdated(messageId);
    }
    // The last tool result of a round closes the process group: freeze the
    // header timer here so it counts the tools, not just the thinking.
    await _stampProcessFinished(
      messageId,
      hasAnswerText: state.fullContentRaw.trim().isNotEmpty,
      persist: updateReasoningInDb,
    );
  }

  /// Apply the send-time image statuses for this round to the live cards and
  /// persist them as tool-event extras. A status chunk carries no content, so
  /// it is safe to process independently of the content handlers.
  Future<void> handleToolImageStatusesChunk(
    ChatStreamChunk chunk,
    StreamingState state, {
    required Future<void> Function(
      String messageId,
      String toolCallId,
      Map<String, dynamic> imageSend,
    )
    upsertImageSendInDb,
  }) async {
    final statuses = chunk.toolImageStatuses;
    if (statuses == null || statuses.isEmpty) return;
    final messageId = state.messageId;
    final conversationId = state.conversationId;
    final parts = List<ToolUIPart>.of(_toolParts[messageId] ?? const []);
    for (final status in statuses) {
      final imageSend = status.toJson();
      final idx = parts.indexWhere((part) => part.id == status.toolCallId);
      if (idx >= 0) {
        parts[idx] = parts[idx].copyWith(imageSend: imageSend);
      }
      try {
        await upsertImageSendInDb(messageId, status.toolCallId, imageSend);
      } catch (_) {}
    }
    if (getCurrentConversationId() == conversationId) {
      _toolParts[messageId] = dedupeToolPartsList(parts);
      streamingContentNotifier.notifyToolPartsUpdated(messageId);
    }
  }

  /// Finish reasoning segment when content starts arriving.
  Future<void> finishReasoningOnContent(
    StreamingState state, {
    required Future<void> Function(
      String messageId, {
      String? reasoningText,
      DateTime? reasoningFinishedAt,
      DateTime? processFinishedAt,
      String? reasoningSegmentsJson,
    })
    updateReasoningInDb,
  }) async {
    final messageId = state.messageId;

    final r = _reasoning[messageId];
    if (r != null && r.startAt != null && r.finishedAt == null) {
      r.finishedAt = DateTime.now();
      final autoCollapse = getSettingsProvider().autoCollapseThinking;
      if (autoCollapse) {
        r.expanded = false;
      }
      _reasoning[messageId] = r;
      await updateReasoningInDb(
        messageId,
        reasoningText: r.text,
        reasoningFinishedAt: r.finishedAt,
      );
      _safeNotifyStateChanged();
    }

    final segments = _reasoningSegments[messageId];
    if (segments != null &&
        segments.isNotEmpty &&
        segments.last.finishedAt == null) {
      segments.last.finishedAt = DateTime.now();
      final autoCollapse = getSettingsProvider().autoCollapseThinking;
      if (autoCollapse) {
        segments.last.expanded = false;
      }
      _reasoningSegments[messageId] = segments;
      _safeNotifyStateChanged();
      await updateReasoningInDb(
        messageId,
        reasoningSegmentsJson: serializeReasoningSegments(segments),
      );
    }

    // Content with nothing left pending → the process group just closed.
    await _stampProcessFinished(
      messageId,
      hasAnswerText: state.fullContentRaw.trim().isNotEmpty,
      persist: updateReasoningInDb,
    );
  }

  /// 過程收褶 (process folding, 2026-10-05): true while the UI's process-group
  /// verdict is still 處理中 — a tool is running, the last thinking segment is
  /// still streaming, or no answer text has arrived yet. Mirrors the `live`
  /// derivation in process_group_logic.dart.
  bool _groupIsLive(String messageId, bool hasAnswerText) {
    if ((_toolParts[messageId] ?? const <ToolUIPart>[]).any((p) => p.loading)) {
      return true;
    }
    final segments = _reasoningSegments[messageId];
    if (segments != null &&
        segments.isNotEmpty &&
        segments.last.finishedAt == null) {
      return true;
    }
    return !hasAnswerText;
  }

  /// Stamp the process-group START: the first process event of the turn —
  /// the first tool call or the first thinking token, whichever arrives first
  /// (a tool-only or tool-first turn has no reasoning timestamp at all, so
  /// anchoring the header timer on reasoning alone would drop the leading
  /// tool time). One write per message, ever.
  ///
  /// Creates the [ReasoningData] entry when a tool call opens the turn, so a
  /// tool-only message still gets a start anchor (and restores it after a
  /// reload — see [_restoreMessageState]).
  Future<void> _stampProcessStarted(
    String messageId, {
    required DateTime? at,
    required Future<void> Function(
      String messageId, {
      DateTime? processStartedAt,
    })
    persist,
  }) async {
    final r = _reasoning[messageId] ?? ReasoningData();
    if (r.processStartedAt != null) {
      return;
    }
    final stamp = at ?? DateTime.now();
    r.processStartedAt = stamp;
    // Mirror into startAt when the turn opened with a tool call: it is the
    // same instant, and the header falls back to it for legacy rows.
    r.startAt ??= stamp;
    _reasoning[messageId] = r;
    await persist(messageId, processStartedAt: stamp);
  }

  /// Freeze the process-group end stamp, i.e. the instant the header timer
  /// must stop counting. Idempotent per round: skipped while the group is
  /// still live and when this round is already stamped, so a streaming run
  /// writes at most one row per process round (never per content chunk).
  Future<void> _stampProcessFinished(
    String messageId, {
    required bool hasAnswerText,
    required Future<void> Function(
      String messageId, {
      DateTime? processFinishedAt,
    })
    persist,
  }) async {
    if (_groupIsLive(messageId, hasAnswerText)) return;
    final r = _reasoning[messageId];
    // No reasoning run → the header has no start anchor and shows no timer,
    // so there is nothing to freeze.
    if (r == null || r.startAt == null || r.processFinishedAt != null) return;
    r.processFinishedAt = DateTime.now();
    _reasoning[messageId] = r;
    _safeNotifyStateChanged();
    await persist(messageId, processFinishedAt: r.processFinishedAt);
  }

  /// A new thinking segment or tool round re-opens the group: drop the end
  /// stamp so the next idle transition freezes the timer at the NEW end
  /// (otherwise round 2 would rewind to round 1's frozen value).
  void _clearProcessFinished(String messageId) {
    final r = _reasoning[messageId];
    if (r == null || r.processFinishedAt == null) return;
    r.processFinishedAt = null;
    _reasoning[messageId] = r;
  }

  // NOTE: transformAssistantContent is kept in home_page.dart because it uses AssistantRegexScope

  /// Finalize streaming and finish reasoning state.
  Future<void> finalizeReasoningState(
    String messageId, {
    required Future<void> Function(
      String messageId, {
      String? reasoningText,
      DateTime? reasoningFinishedAt,
      DateTime? processFinishedAt,
      String? reasoningSegmentsJson,
    })
    updateReasoningInDb,
  }) async {
    // Finish reasoning data
    final r = _reasoning[messageId];
    if (r != null) {
      if (r.finishedAt == null) {
        r.finishedAt = DateTime.now();
      }
      final autoCollapse = getSettingsProvider().autoCollapseThinking;
      if (autoCollapse) {
        r.expanded = false;
      }
      _reasoning[messageId] = r;
      _safeNotifyStateChanged();
    }

    // Also finish any unfinished reasoning segments
    final segments = _reasoningSegments[messageId];
    if (segments != null &&
        segments.isNotEmpty &&
        segments.last.finishedAt == null) {
      segments.last.finishedAt = DateTime.now();
      final autoCollapse = getSettingsProvider().autoCollapseThinking;
      if (autoCollapse) {
        segments.last.expanded = false;
      }
      _reasoningSegments[messageId] = segments;
      _safeNotifyStateChanged();
    }

    // Save reasoning segments to database
    if (segments != null && segments.isNotEmpty) {
      await updateReasoningInDb(
        messageId,
        reasoningSegmentsJson: serializeReasoningSegments(segments),
      );
    }

    // 過程收褶 backstop lives in finishReasoningAndPersist (the end-of-run
    // path that actually runs — error / cancel / empty answer included).
  }

  /// Check if there are any loading tool parts for a message.
  bool hasLoadingTools(String messageId) {
    return _toolParts[messageId]?.any((p) => p.loading) ?? false;
  }

  // ============================================================================
  // Unified Reasoning Completion
  // ============================================================================

  /// Finishes reasoning for a message if not already finished.
  ///
  /// This is the unified method to handle reasoning completion logic that was
  /// previously duplicated across multiple places in home_page.dart:
  /// - _cancelStreaming (line 597-617)
  /// - _finishReasoningOnContent (line 3738-3770)
  /// - _finishStreaming (line 3886-3917)
  /// - _handleStreamError (line 3954-3970)
  ///
  /// Returns true if any state was actually changed.
  bool finishReasoningIfNeeded(String messageId, {bool forceCollapse = false}) {
    bool changed = false;
    final autoCollapse =
        forceCollapse || getSettingsProvider().autoCollapseThinking;

    // Finish main reasoning data (only when it first finishes, not on subsequent calls)
    final r = _reasoning[messageId];
    if (r != null && r.finishedAt == null) {
      r.finishedAt = DateTime.now();
      if (autoCollapse) {
        r.expanded = false;
      }
      _reasoning[messageId] = r;
      changed = true;
    }
    // NOTE: Removed the "else if" branch that would force collapse on every call.
    // This allows users to expand reasoning during content streaming without it
    // being immediately collapsed again.

    // Finish last reasoning segment (only when it first finishes)
    final segments = _reasoningSegments[messageId];
    if (segments != null && segments.isNotEmpty) {
      final lastSegment = segments.last;
      if (lastSegment.finishedAt == null) {
        lastSegment.finishedAt = DateTime.now();
        if (autoCollapse) {
          lastSegment.expanded = false;
        }
        _reasoningSegments[messageId] = segments;
        changed = true;
      }
      // NOTE: Removed the "else if" branch that would force collapse on every call.
    }

    if (changed) {
      _safeNotifyStateChanged();
    }
    return changed;
  }

  /// Finishes reasoning and persists to database.
  ///
  /// This is a convenience method that combines finishing reasoning state
  /// and persisting it to the database in one call.
  Future<void> finishReasoningAndPersist(
    String messageId, {
    bool forceCollapse = false,
    required Future<void> Function(
      String messageId, {
      String? reasoningText,
      DateTime? reasoningFinishedAt,
      DateTime? processFinishedAt,
      String? reasoningSegmentsJson,
    })
    updateReasoningInDb,
  }) async {
    // 過程收褶 backstop: a run that ended without a clean idle transition
    // (error, cancel, empty answer, approval abort) still needs a frozen
    // header timer. Only fills a gap — a timer already frozen mid-stream at
    // the real end keeps that value. Runs before the `changed` early-out so a
    // second call (e.g. an error arriving after the normal finish) still
    // closes the timer if nothing else did.
    final rd = _reasoning[messageId];
    if (rd != null && rd.startAt != null && rd.processFinishedAt == null) {
      rd.processFinishedAt = DateTime.now();
      _reasoning[messageId] = rd;
      _safeNotifyStateChanged();
      await updateReasoningInDb(
        messageId,
        processFinishedAt: rd.processFinishedAt,
      );
    }

    final changed = finishReasoningIfNeeded(
      messageId,
      forceCollapse: forceCollapse,
    );
    if (!changed) return;

    // Persist reasoning data
    final r = _reasoning[messageId];
    if (r != null) {
      await updateReasoningInDb(
        messageId,
        reasoningText: r.text,
        reasoningFinishedAt: r.finishedAt,
      );
    }

    // Persist reasoning segments
    final segments = _reasoningSegments[messageId];
    if (segments != null && segments.isNotEmpty) {
      await updateReasoningInDb(
        messageId,
        reasoningSegmentsJson: serializeReasoningSegments(segments),
      );
    }
  }

  // ============================================================================
  // Restoration from Database
  // ============================================================================

  /// Restore UI state for a message from its persisted summary data.
  ///
  /// Tool bodies stay in storage: a completed part is rendered with
  /// `contentLoaded=false` and is loaded by the card on expand (§9.5).
  void restoreMessageUiState(
    ChatMessage message, {
    required List<ToolPartSummary> Function(String messageId)
    getToolPartSummariesFromDb,
    required String? Function(String messageId) getGeminiThoughtSigFromDb,
    AnswerReviewRecord? Function(String messageId)? getAnswerReviewFromDb,
    VideoGenerationUIPart? Function(String messageId)? getVideoPartFromDb,
  }) {
    if (message.role != 'assistant') return;

    final messageId = message.id;

    // Restore Gemini thought signature
    final storedSig = getGeminiThoughtSigFromDb(messageId);
    if (storedSig != null && storedSig.isNotEmpty) {
      _geminiThoughtSigs[messageId] =
          ChatApiService.normalizeGeminiThoughtSignature(storedSig);
    }

    // Restore reasoning state
    final txt = message.reasoningText ?? '';
    if (txt.isNotEmpty ||
        message.reasoningStartAt != null ||
        message.reasoningFinishedAt != null ||
        // 過程收褶: a tool-only turn persists no reasoning text at all, but
        // its header timer still needs the process span after a reload.
        message.processStartedAt != null ||
        message.processFinishedAt != null) {
      final rd = ReasoningData();
      rd.text = txt;
      rd.startAt = message.reasoningStartAt;
      rd.finishedAt = message.reasoningFinishedAt;
      rd.processFinishedAt = message.processFinishedAt;
      rd.processStartedAt = message.processStartedAt;
      rd.expanded = false;
      _reasoning[messageId] = rd;
    }

    // Restore the persisted answer-review card (if any). This is UI-only:
    // the review part is never replayed to the model.
    try {
      final review = getAnswerReviewFromDb?.call(messageId);
      if (review != null) {
        _answerReviews[messageId] = review;
      } else {
        _answerReviews.remove(messageId);
      }
    } catch (_) {}

    // Restore a persisted video-generation part for this assistant message.
    try {
      final videoPart = getVideoPartFromDb?.call(messageId);
      if (videoPart != null) {
        _videoParts[messageId] = videoPart;
      } else {
        _videoParts.remove(messageId);
      }
    } catch (_) {}

    // Restore tool summaries (never full completed bodies).
    try {
      final summaries = _dedupeToolPartSummaries(
        getToolPartSummariesFromDb(messageId),
      );
      if (summaries.isNotEmpty) {
        _toolParts[messageId] = summaries
            .map(
              (summary) => ToolUIPart(
                id: summary.toolCallId ?? '',
                toolName: summary.toolName ?? '',
                arguments: _summaryArguments(summary),
                content: summary.eagerContent,
                contentLoaded: summary.contentLoaded,
                contentLength: summary.contentLengthChars,
                status: summary.status,
                argumentsPreview: summary.argumentsPreview,
                // A pending summary only means "still running" while the
                // message itself is streaming. After the startup repair of a
                // crashed run, the stale placeholder must not keep its tool
                // row spinning forever.
                loading:
                    message.isStreaming &&
                    summary.isPending &&
                    summary.eagerContent == null,
                searchProvider: summary.searchProvider,
                searchFallbackFrom: summary.searchFallbackFrom,
                webFetchSource: summary.webFetchSource,
                diffAdded: summary.diffAdded,
                diffRemoved: summary.diffRemoved,
                imagePath: summary.imagePath,
                generatedImagePath: summary.generatedImagePath,
                generatedImageCount: summary.generatedImageCount,
                imageSend: summary.imageSend,
                subagentTrace: summary.subagentTrace,
              ),
            )
            .toList();
      }
    } catch (_) {}

    // Restore reasoning segments
    final segments = deserializeReasoningSegments(
      message.reasoningSegmentsJson,
    );
    if (segments.isNotEmpty) {
      _reasoningSegments[messageId] = segments;
    }
  }

  static List<ToolPartSummary> _dedupeToolPartSummaries(
    List<ToolPartSummary> summaries,
  ) {
    final seen = <String>{};
    final out = <ToolPartSummary>[];
    for (final summary in summaries) {
      final id = summary.toolCallId;
      if (id != null && id.isNotEmpty && !seen.add(id)) continue;
      out.add(summary);
    }
    return out;
  }

  /// Parses the eager arguments or a complete short preview. A truncated
  /// preview is not valid JSON and yields an empty map; the card loads the
  /// full arguments when expanded.
  static Map<String, dynamic> _summaryArguments(ToolPartSummary summary) {
    final raw = summary.eagerArgumentsJson ?? summary.argumentsPreview;
    if (raw == null || raw.isEmpty) return const <String, dynamic>{};
    try {
      final decoded = _jsonDecode(raw);
      if (decoded is Map) {
        return decoded.map((k, v) => MapEntry(k.toString(), v));
      }
    } catch (_) {}
    return const <String, dynamic>{};
  }

  // ============================================================================
  // Disposal
  // ============================================================================

  /// Dispose of all resources.
  void dispose() {
    _cancelAllTimers();
    streamingContentNotifier.dispose();
  }
}

// ============================================================================
// Data Classes
// ============================================================================

/// Context object for message generation.
class GenerationContext {
  GenerationContext({
    required this.assistantMessage,
    required this.apiMessages,
    required this.userImagePaths,
    required this.providerKey,
    required this.modelId,
    required this.assistant,
    required this.settings,
    required this.config,
    required this.toolDefs,
    this.onToolCall,
    this.extraHeaders,
    this.extraBody,
    required this.supportsReasoning,
    required this.enableReasoning,
    required this.streamOutput,
    this.generateTitleOnFinish = true,
    this.toolImagePolicy,
    this.subagentUsage,
    this.workspacePath,
    this.subagentLaunch,
    this.answerReviewSignals,
  });

  final ChatMessage assistantMessage;
  final List<Map<String, dynamic>> apiMessages;
  final List<String> userImagePaths;
  final String providerKey;
  final String modelId;
  final dynamic assistant;
  final SettingsProvider settings;
  final ProviderConfig config;
  final List<Map<String, dynamic>> toolDefs;

  /// id-aware contract: the handler receives the provider tool-call id
  /// (optional named param) so per-call side effects — approval event keys —
  /// key off the real call id.
  final ToolCallHandler? onToolCall;
  final Map<String, String>? extraHeaders;
  final Map<String, dynamic>? extraBody;
  final bool supportsReasoning;
  final bool enableReasoning;
  final bool streamOutput;
  final bool generateTitleOnFinish;

  /// Stage 2: send-time tool-result image policy (workspace root + global
  /// switch). Null disables vision plumbing for this generation.
  final ToolImagePolicy? toolImagePolicy;

  /// P1-4: helper tokens spent during this generation. Folded into the
  /// terminal `totalTokens` only; never into `promptTokens`.
  final SubagentUsageAccumulator? subagentUsage;

  /// Resolved workspace root for this generation (reused by AI Team isolated
  /// proposer/critic tool handlers).
  final String? workspacePath;

  /// Snapshot used by `spawn_subagent` (reused by AI Team isolated
  /// proposer/critic tool handlers).
  final SubagentLaunchConfig? subagentLaunch;

  /// Option 4B per-run signals for `smart`-mode Answer Review deduplication.
  final AnswerReviewTurnSignals? answerReviewSignals;
}

/// State object for streaming message generation.
class StreamingState {
  StreamingState(this.ctx);

  final GenerationContext ctx;
  String fullContentRaw = '';
  int totalTokens = 0;
  TokenUsage? usage;
  String bufferedReasoning = '';
  DateTime? reasoningStartAt;
  bool finishHandled = false;
  bool titleQueued = false;

  /// Retry status for the L1 retry loop. `null` means the stream is
  /// in its first attempt; `1`, `2`, `3` mean we are about to
  /// reissue the request for the Nth retry. Reset to `null` after
  /// each successful attempt (see [ChatActions._resetStreamForRetry]).
  int? retryAttempt;

  /// `true` if the L1 retry budget is exhausted. Set by
  /// [ChatActions._handleStreamError] when a
  /// `TransientStreamError(isRetriesExhausted: true)` is observed;
  /// the message bubble reads this to render the "已重試 N 次仍失敗"
  /// footnote.
  bool retriesExhausted = false;

  /// P0-5: soft-stop reason carried by the agent-loop driver's synthesized
  /// terminal chunk (`max_steps` / `token_budget`). Appended to the
  /// persisted content as a localized footnote at finish time.
  String? softStopReason;

  /// P2-1: durable journal for this run. The journal owns checkpoint state
  /// (step, cumulative tokens, pending tools, run fence), so terminal
  /// handlers only forward the outcome.
  AgentRunJournal? agentJournal;

  /// P1-2: largest `usage.promptTokens` observed during this run. Mid-run
  /// compaction uses it as the measured prompt baseline; the kernel's
  /// cumulative `tokensSoFar` is reserved for the token budget.
  int agentPromptTokens = 0;

  /// Answer Review v1 (docs/answer_review_plan.md §9.1): per-run phase state
  /// (reviewing / revising / revision_failed) plus the draft backup the
  /// cancel / error paths restore.
  final AnswerReviewStreamState answerReview = AnswerReviewStreamState();

  /// Review + revision tokens from the terminal's `reviewUsage` subset.
  /// Memory-only; never persisted.
  int reviewTokens = 0;

  String get messageId => ctx.assistantMessage.id;
  String get conversationId => ctx.assistantMessage.conversationId;
}

/// Reasoning data for an assistant message.
class ReasoningData {
  String text = '';
  DateTime? startAt;
  DateTime? finishedAt;

  /// 過程收褶 (process folding, 2026-10-05): the process group's end — the
  /// instant the last thinking segment / tool call finished (the UI's
  /// `live` verdict flipping to false). Mirrors
  /// [ChatMessage.processFinishedAt]; null until a process round closes.
  DateTime? processFinishedAt;

  /// The process group's start — the FIRST process event (first tool call or
  /// first thinking token, whichever comes first). Mirrors
  /// [ChatMessage.processStartedAt]; not [startAt], which is only the first
  /// *thinking* token and is absent for tool-only / tool-first turns.
  DateTime? processStartedAt;
  bool expanded = false;
}

/// Reasoning segment data (for interleaved thinking/tool display).
class ReasoningSegmentData {
  String text = '';
  DateTime? startAt;
  DateTime? finishedAt;
  bool expanded = true;
  int toolStartIndex = 0;
}

// ============================================================================
// JSON Helpers (to avoid circular imports)
// ============================================================================

String _jsonEncode(dynamic obj) {
  // Simple implementation without importing dart:convert here
  // The actual import is at the top level
  return _JsonEncoder.encode(obj);
}

dynamic _jsonDecode(String json) {
  return _JsonDecoder.decode(json);
}

class _JsonEncoder {
  static String encode(dynamic obj) {
    if (obj == null) return 'null';
    if (obj is bool) return obj.toString();
    if (obj is num) return obj.toString();
    if (obj is String) return '"${_escapeString(obj)}"';
    if (obj is List) {
      final items = obj.map((e) => encode(e)).join(',');
      return '[$items]';
    }
    if (obj is Map) {
      final entries = obj.entries
          .map((e) => '"${_escapeString(e.key.toString())}":${encode(e.value)}')
          .join(',');
      return '{$entries}';
    }
    return '"${_escapeString(obj.toString())}"';
  }

  static String _escapeString(String s) {
    return s
        .replaceAll('\\', '\\\\')
        .replaceAll('"', '\\"')
        .replaceAll('\n', '\\n')
        .replaceAll('\r', '\\r')
        .replaceAll('\t', '\\t');
  }
}

class _JsonDecoder {
  static dynamic decode(String json) {
    final trimmed = json.trim();
    if (trimmed.isEmpty) return null;
    return _parseValue(trimmed, _Position(0)).value;
  }

  static _ParseResult _parseValue(String json, _Position pos) {
    _skipWhitespace(json, pos);
    if (pos.index >= json.length) return _ParseResult(null, pos.index);

    final c = json[pos.index];
    if (c == '{') return _parseObject(json, pos);
    if (c == '[') return _parseArray(json, pos);
    if (c == '"') return _parseString(json, pos);
    if (c == 't' || c == 'f') return _parseBool(json, pos);
    if (c == 'n') return _parseNull(json, pos);
    return _parseNumber(json, pos);
  }

  static _ParseResult _parseObject(String json, _Position pos) {
    pos.index++; // skip {
    final map = <String, dynamic>{};
    _skipWhitespace(json, pos);
    while (pos.index < json.length && json[pos.index] != '}') {
      _skipWhitespace(json, pos);
      final keyResult = _parseString(json, pos);
      final key = keyResult.value as String;
      _skipWhitespace(json, pos);
      if (json[pos.index] == ':') pos.index++;
      _skipWhitespace(json, pos);
      final valueResult = _parseValue(json, pos);
      map[key] = valueResult.value;
      _skipWhitespace(json, pos);
      if (json[pos.index] == ',') pos.index++;
    }
    if (pos.index < json.length) pos.index++; // skip }
    return _ParseResult(map, pos.index);
  }

  static _ParseResult _parseArray(String json, _Position pos) {
    pos.index++; // skip [
    final list = <dynamic>[];
    _skipWhitespace(json, pos);
    while (pos.index < json.length && json[pos.index] != ']') {
      final result = _parseValue(json, pos);
      list.add(result.value);
      _skipWhitespace(json, pos);
      if (json[pos.index] == ',') pos.index++;
    }
    if (pos.index < json.length) pos.index++; // skip ]
    return _ParseResult(list, pos.index);
  }

  static _ParseResult _parseString(String json, _Position pos) {
    pos.index++; // skip opening "
    final buffer = StringBuffer();
    while (pos.index < json.length) {
      final c = json[pos.index];
      if (c == '"') {
        pos.index++;
        break;
      }
      if (c == '\\' && pos.index + 1 < json.length) {
        pos.index++;
        final escaped = json[pos.index];
        switch (escaped) {
          case 'n':
            buffer.write('\n');
            break;
          case 'r':
            buffer.write('\r');
            break;
          case 't':
            buffer.write('\t');
            break;
          case '\\':
            buffer.write('\\');
            break;
          case '"':
            buffer.write('"');
            break;
          default:
            buffer.write(escaped);
        }
      } else {
        buffer.write(c);
      }
      pos.index++;
    }
    return _ParseResult(buffer.toString(), pos.index);
  }

  static _ParseResult _parseNumber(String json, _Position pos) {
    final start = pos.index;
    while (pos.index < json.length &&
        (json[pos.index].contains(RegExp(r'[\d.eE+-]')))) {
      pos.index++;
    }
    final numStr = json.substring(start, pos.index);
    if (numStr.contains('.') || numStr.contains('e') || numStr.contains('E')) {
      return _ParseResult(double.parse(numStr), pos.index);
    }
    return _ParseResult(int.parse(numStr), pos.index);
  }

  static _ParseResult _parseBool(String json, _Position pos) {
    if (json.substring(pos.index).startsWith('true')) {
      pos.index += 4;
      return _ParseResult(true, pos.index);
    }
    pos.index += 5;
    return _ParseResult(false, pos.index);
  }

  static _ParseResult _parseNull(String json, _Position pos) {
    pos.index += 4;
    return _ParseResult(null, pos.index);
  }

  static void _skipWhitespace(String json, _Position pos) {
    while (pos.index < json.length &&
        (json[pos.index] == ' ' ||
            json[pos.index] == '\n' ||
            json[pos.index] == '\r' ||
            json[pos.index] == '\t')) {
      pos.index++;
    }
  }
}

Map<String, dynamic>? _toolImageSendMap(Object? value) {
  if (value is Map) {
    return value.map((key, value) => MapEntry(key.toString(), value));
  }
  return null;
}

/// P1-2: helper trace extras (`items` is a list of `{t, ms, chars}`).
Map<String, dynamic>? _toolTraceMap(Object? value) => _toolImageSendMap(value);

class _Position {
  _Position(this.index);
  int index;
}

class _ParseResult {
  _ParseResult(this.value, this.endIndex);
  final dynamic value;
  final int endIndex;
}
