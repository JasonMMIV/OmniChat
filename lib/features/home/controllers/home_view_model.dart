import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/answer_review.dart';
import '../../../core/models/chat_input_data.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/context_checkpoint.dart';
import '../../../core/models/conversation.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/api/chat_api_service.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/chat/recent_chats_digest_scheduler.dart';
import '../../../core/services/chat/turn_queue/turn_queue.dart';
import '../../../core/services/logging/flutter_logger.dart';
import '../../chat/widgets/chat_message_widget.dart' show ToolUIPart;
import '../services/compression_service.dart';
import '../services/message_builder_service.dart';
import '../services/message_generation_service.dart';
import '../services/recent_chats_service.dart';
import 'chat_actions.dart';
import 'chat_controller.dart';
import 'conversation_title_defaults.dart';
import 'generation_controller.dart';
import 'stream_controller.dart' as stream_ctrl;

enum CompressContextLimitMode { start, recent, unlimited }

class CompressContextOptions {
  const CompressContextOptions({required this.mode, this.maxChars});

  static const int defaultMaxChars = 6000;

  final CompressContextLimitMode mode;
  final int? maxChars;
}

String buildCompressContextContent(
  String joined,
  CompressContextOptions options,
) {
  if (options.mode == CompressContextLimitMode.unlimited) return joined;
  final maxChars = options.maxChars ?? CompressContextOptions.defaultMaxChars;
  if (maxChars <= 0 || joined.length <= maxChars) return joined;
  return switch (options.mode) {
    CompressContextLimitMode.start => joined.substring(0, maxChars),
    CompressContextLimitMode.recent => joined.substring(
      joined.length - maxChars,
    ),
    CompressContextLimitMode.unlimited => joined,
  };
}

String buildConversationTextForCompression(List<ChatMessage> messages) {
  return messages
      .where((m) => m.content.trim().isNotEmpty)
      .map(
        (m) => '${m.role == "assistant" ? "Assistant" : "User"}: ${m.content}',
      )
      .join('\n\n');
}

/// ViewModel for the home page, combining actions + services.
///
/// This ViewModel:
/// - Holds all page state (conversation, messages, loading, etc.)
/// - Calls ChatActions for business operations
/// - Notifies UI of state changes via ChangeNotifier
/// - Handles conversation switching/creation
///
/// UI layer only needs to:
/// - Listen to this ViewModel
/// - Call simple methods like sendMessage(), regenerate(), etc.
/// - Handle UI-specific concerns (snackbars, scrolling, animations)
class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required ChatService chatService,
    required MessageBuilderService messageBuilderService,
    required MessageGenerationService messageGenerationService,
    required GenerationController generationController,
    required stream_ctrl.StreamController streamController,
    required ChatController chatController,
    required BuildContext contextProvider,
    required this.getTitleForLocale,
  }) : _chatService = chatService,
       _messageBuilderService = messageBuilderService,
       _messageGenerationService = messageGenerationService,
       _generationController = generationController,
       _streamController = streamController,
       _chatController = chatController,
       _contextProvider = contextProvider {
    // Initialize ChatActions
    _chatActions = ChatActions(
      chatService: chatService,
      chatController: chatController,
      streamController: streamController,
      generationController: generationController,
      messageGenerationService: messageGenerationService,
      contextProvider: contextProvider,
    );

    _compressionService = ContextCompressionService(
      chatService: chatService,
      generationService: messageGenerationService,
      contextProvider: contextProvider,
      onStageChanged: (_, __) => notifyListeners(),
    );
    _compressionService.addListener(_onCompressionChanged);

    // Cross-conversation reference digest pipeline (evaluation C′ §5.6).
    // Turn end only schedules a 120 s idle debounce; app background and
    // conversation switch flush it. The scheduler is pure Dart so the
    // debounce contract is unit-testable.
    _recentChatsService = RecentChatsService(
      chatService: chatService,
      contextProvider: contextProvider,
    );
    _recentChatsDigestScheduler = RecentChatsDigestScheduler(
      run: _runRecentChatsDigest,
    );

    // Wire up callbacks
    _chatActions.onMessagesChanged = _onMessagesChanged;
    _chatActions.onLoadingChanged = _onLoadingChanged;
    _chatActions.onContentUpdated = _onContentUpdated;
    _chatActions.onStreamError = _onStreamError;
    _chatActions.onStreamRetry = _onStreamRetry;
    _chatActions.onMaybeGenerateTitle = _onMaybeGenerateTitle;
    _chatActions.onMaybeGenerateSummary = _onMaybeGenerateSummary;
    _chatActions.onStreamFinished = _onStreamFinished;
    _chatActions.onQueueChanged = _onQueueChanged;
    _chatActions.onDispatchSend = sendMessage;
    // Queue/mailbox cleanup for deleted conversations (plan §3.6): prune on
    // any ChatService change (delete / clear-all notify here).
    _chatService.addListener(_onChatServiceChanged);
    _chatActions.onQueueDispatchFailed = () =>
        onWarning?.call('queue_send_failed');
    _chatActions.onInputBlocked = (warning) => onWarning?.call(warning);
  }

  // ============================================================================
  // Dependencies
  // ============================================================================

  final ChatService _chatService;
  // ignore: unused_field - Reserved for future use (direct message building)
  final MessageBuilderService _messageBuilderService;
  // ignore: unused_field - Reserved for future use (direct generation control)
  final MessageGenerationService _messageGenerationService;
  final GenerationController _generationController;
  final stream_ctrl.StreamController _streamController;
  final ChatController _chatController;
  final BuildContext _contextProvider;
  late final ChatActions _chatActions;
  late final ContextCompressionService _compressionService;
  late final RecentChatsService _recentChatsService;
  late final RecentChatsDigestScheduler _recentChatsDigestScheduler;
  bool _recentChatsBackfillStarted = false;

  /// P1-3: expose ChatActions for the ask_user resume path.
  ChatActions get chatActions => _chatActions;

  /// Function to get localized title
  final String Function(BuildContext context) getTitleForLocale;

  // ============================================================================
  // Callbacks for UI (set by HomePage)
  // ============================================================================

  /// Called when an error occurs (UI should show snackbar).
  void Function(String error)? onError;

  /// Called when the L1 retry loop is about to reissue a request after a
  /// transient or silent-interrupt failure. The UI should show a brief
  /// info snackbar so the user knows the connection is being retried
  /// instead of silently failing.
  ///
  /// [conversationId] identifies which conversation the retry belongs
  /// to, so the UI can ignore retries for conversations the user has
  /// since navigated away from.
  ///
  /// [errorKind] is one of `'transient_retry'` or `'silent_interrupt_retry'`.
  void Function(
    int attempt,
    int maxAttempts,
    String errorKind,
    String conversationId,
  )?
  onRetry;

  /// Called when a warning occurs (UI should show snackbar).
  void Function(String warning)? onWarning;

  /// Called when streaming finishes (UI may show notification).
  VoidCallback? onStreamFinished;

  /// Called to schedule inline image sanitization.
  void Function(String messageId, String content, {bool immediate})?
  onScheduleImageSanitize;

  /// Called when scrolling to bottom is needed.
  VoidCallback? onScrollToBottom;

  /// Called for haptic feedback.
  VoidCallback? onHapticFeedback;

  /// Called when conversation is successfully switched (for animations).
  VoidCallback? onConversationSwitched;

  /// Called when the message list actually changed (message add/delete, tool
  /// events, version switch, turn completion). Discrete by design — streaming
  /// content updates go through StreamingContentNotifier and deliberately do
  /// NOT fire this (chat_actions.dart "Do NOT call onMessagesChanged").
  VoidCallback? onMessagesChanged;

  /// Called when the turn queue changes (items / pause) so the UI rebuilds
  /// (docs/anybuff_queue_sendnow_import_plan.md §4.2).
  VoidCallback? onQueueChanged;

  // ============================================================================
  // State Getters (delegate to ChatController)
  // ============================================================================

  Conversation? get currentConversation => _chatController.currentConversation;
  List<ChatMessage> get messages => _chatController.messages;
  Map<String, int> get versionSelections => _chatController.versionSelections;
  Set<String> get loadingConversationIds =>
      _chatController.loadingConversationIds;
  Map<String, StreamSubscription<dynamic>> get conversationStreams =>
      _chatController.conversationStreams;

  /// StreamController state getters
  Map<String, stream_ctrl.ReasoningData> get reasoning =>
      _streamController.reasoning;
  Map<String, List<stream_ctrl.ReasoningSegmentData>> get reasoningSegments =>
      _streamController.reasoningSegments;
  Map<String, List<ToolUIPart>> get toolParts => _streamController.toolParts;
  Map<String, AnswerReviewRecord> get answerReviews =>
      _streamController.answerReviews;

  /// Whether the current conversation is actively generating.
  bool get isCurrentConversationLoading =>
      _chatController.isCurrentConversationLoading;

  // ============================================================================
  // Internal Callbacks
  // ============================================================================

  void _onMessagesChanged() {
    notifyListeners();
    onMessagesChanged?.call();
  }

  void _onLoadingChanged(String conversationId, bool loading) {
    notifyListeners();
  }

  void _onContentUpdated(String messageId, String content, int totalTokens) {
    final index = messages.indexWhere((m) => m.id == messageId);
    if (index != -1) {
      messages[index] = messages[index].copyWith(
        content: content,
        totalTokens: totalTokens,
      );
      // NOTE: Do NOT call notifyListeners() here!
      // Streaming content updates are now handled by StreamingContentNotifier
      // via ValueListenableBuilder, which only rebuilds the streaming message widget.
      // Calling notifyListeners() here would trigger a full page rebuild and cause lag.
    }
  }

  void _onStreamError(String error) {
    onError?.call(error);
  }

  void _onStreamRetry(
    int attempt,
    int maxAttempts,
    String errorKind,
    String conversationId,
  ) {
    onRetry?.call(attempt, maxAttempts, errorKind, conversationId);
  }

  void _onMaybeGenerateTitle(String conversationId) {
    // Trigger title generation asynchronously
    _maybeGenerateTitleFor(conversationId);
  }

  void _onMaybeGenerateSummary(String conversationId) {
    // Idle-debounced digest: never rewrite the digest mid-conversation, so
    // other conversations referencing this one keep their frozen snapshot
    // (and their provider prefix cache).
    _recentChatsDigestScheduler.schedule(conversationId);
  }

  void _onStreamFinished() {
    onStreamFinished?.call();
  }

  void _onQueueChanged() {
    notifyListeners();
    onQueueChanged?.call();
  }

  void _onCompressionChanged() {
    notifyListeners();
  }

  void _onChatServiceChanged() {
    _chatActions.pruneUnknownConversations();
  }

  @override
  void dispose() {
    _chatService.removeListener(_onChatServiceChanged);
    _compressionService.removeListener(_onCompressionChanged);
    _compressionService.dispose();
    _recentChatsDigestScheduler.dispose();
    _chatActions.dispose();
    super.dispose();
  }

  // ============================================================================
  // Public Methods - Message Actions
  // ============================================================================

  /// Send a new message. Returns true if successful.
  Future<bool> sendMessage(ChatInputData input) async {
    final conversation = currentConversation;
    if (conversation == null) {
      // Create new conversation first
      await createNewConversation();
    }

    if (currentConversation == null) {
      onError?.call('no_conversation');
      return false;
    }

    // Set up image sanitization callback before sending
    _chatActions.onScheduleImageSanitize = onScheduleImageSanitize;

    onHapticFeedback?.call();
    onScrollToBottom?.call();

    final result = await _chatActions.sendMessage(
      input: input,
      conversation: currentConversation!,
    );

    if (!result.success) {
      if (result.errorMessage == 'no_model') {
        onWarning?.call('no_model');
      } else if (result.errorMessage ==
              'subagent_profile_provider_unavailable' ||
          result.errorMessage == 'subagent_profile_model_unavailable') {
        onWarning?.call(result.errorMessage!);
      } else if (result.errorMessage == 'unsupported_video_input' ||
          result.errorMessage == 'inline_media_too_large' ||
          result.errorMessage == 'video_document_not_supported' ||
          result.errorMessage == 'video_first_frame_required' ||
          result.errorMessage == 'video_source_too_large' ||
          result.errorMessage == 'video_model_unavailable' ||
          result.errorMessage == 'model_unavailable' ||
          result.errorMessage == 'option_not_supported') {
        // Actionable warnings (draft kept): never surface raw error codes.
        onWarning?.call(result.errorMessage!);
      } else if (result.errorMessage != 'empty_input') {
        onError?.call(result.errorMessage ?? 'unknown_error');
      }
      return false;
    }

    onScrollToBottom?.call();
    return true;
  }

  /// Regenerate response at a specific message.
  Future<bool> regenerateAtMessage(
    ChatMessage message, {
    bool assistantAsNewReply = false,
  }) async {
    final conversation = currentConversation;
    if (conversation == null) {
      return false;
    }

    // Set up image sanitization callback before regenerating
    _chatActions.onScheduleImageSanitize = onScheduleImageSanitize;

    onHapticFeedback?.call();

    final result = await _chatActions.regenerateAtMessage(
      message: message,
      conversation: conversation,
      assistantAsNewReply: assistantAsNewReply,
    );

    if (!result.success) {
      if (result.errorMessage == 'no_model') {
        onWarning?.call('no_model');
      } else if (result.errorMessage == 'unsupported_video_input' ||
          result.errorMessage == 'inline_media_too_large') {
        onWarning?.call(result.errorMessage!);
      } else {
        onError?.call(result.errorMessage ?? 'unknown_error');
      }
      return false;
    }

    return true;
  }

  /// Cancel the active streaming.
  Future<void> cancelStreaming() async {
    await _chatActions.cancelStreaming(
      currentConversation,
      scheduleTitle: true,
    );
  }

  // ============================================================================
  // Turn Queue & Steering (docs/anybuff_queue_sendnow_import_plan.md)
  // ============================================================================

  /// Enqueues [input] for the current conversation (queue-first composer).
  Future<bool> enqueueMessage(ChatInputData input) async {
    final conversation = currentConversation;
    if (conversation == null) return false;
    return _chatActions.enqueueMessage(conversation.id, input);
  }

  /// Send now: pushes [text] into the running turn (pure text only).
  Future<bool> steerNow(String text) async {
    final conversation = currentConversation;
    if (conversation == null) return false;
    final ok = await _chatActions.steerNow(conversation.id, text);
    if (ok) {
      onHapticFeedback?.call();
      onScrollToBottom?.call();
    }
    return ok;
  }

  List<QueuedMessage> queueItemsFor(String? conversationId) =>
      conversationId == null
      ? const <QueuedMessage>[]
      : _chatActions.queueItemsFor(conversationId);

  bool isQueuePausedFor(String? conversationId) =>
      conversationId != null && _chatActions.isQueuePaused(conversationId);

  void removeQueuedMessage(String conversationId, String itemId) =>
      _chatActions.removeQueuedMessage(conversationId, itemId);

  void promoteQueuedMessage(String conversationId, String itemId) =>
      _chatActions.promoteQueuedMessage(conversationId, itemId);

  void updateQueuedMessageText(
    String conversationId,
    String itemId,
    String text,
  ) => _chatActions.updateQueuedMessageText(conversationId, itemId, text);

  Future<void> resumeQueue(String conversationId) =>
      _chatActions.resumeQueue(conversationId);

  /// Per-item Send now from the queue dock (pure text only).
  Future<bool> steerQueuedMessage(String conversationId, String itemId) =>
      _chatActions.steerQueuedMessage(conversationId, itemId);

  bool isAiTeamRunActive(String conversationId) =>
      _chatActions.isAiTeamRunActive(conversationId);

  /// Wakes the queue after a conversation switch (F7).
  void notifyTurnEndedForQueue(String conversationId) =>
      _chatActions.notifyTurnEnded(conversationId);

  /// Delete a message and adjust version selections.
  ///
  /// Returns the list of message IDs to clean up UI state for.
  /// The UI layer should handle confirmation dialog before calling this.
  Future<void> deleteMessage({
    required ChatMessage message,
    required Map<String, List<ChatMessage>> byGroup,
  }) async {
    final id = message.id;
    final gid = (message.groupId ?? message.id);

    // Compute selection adjustment before removal
    final versBefore = (byGroup[gid] ?? const <ChatMessage>[])
      ..sort((a, b) => a.version.compareTo(b.version));
    final oldSel =
        versionSelections[gid] ??
        (versBefore.isNotEmpty ? versBefore.length - 1 : 0);
    final delIndex = versBefore.indexWhere((m) => m.id == id);

    // Clean up message UI state
    _streamController.clearMessageState(id);

    // Adjust selected version index for this group
    final newTotal = versBefore.length - 1;
    if (newTotal <= 0) {
      _chatController.versionSelections.remove(gid);
    } else {
      int newSel = oldSel;
      if (delIndex >= 0) {
        if (delIndex < oldSel) {
          newSel = oldSel - 1;
        } else if (delIndex == oldSel) {
          newSel = (oldSel > 0) ? oldSel - 1 : 0;
        }
      }
      if (newSel < 0) newSel = 0;
      if (newSel > newTotal - 1) newSel = newTotal - 1;
      _chatController.versionSelections[gid] = newSel;
    }

    // Persist updated selection if group still exists
    final sel = versionSelections[gid];
    if (sel != null && currentConversation != null) {
      try {
        await _chatService.setSelectedVersion(
          currentConversation!.id,
          gid,
          sel,
        );
      } catch (_) {}
    }

    // Delete message from storage
    await _chatService.deleteMessage(id);

    // Reload messages
    _chatController.reloadMessages();
    notifyListeners();
  }

  // ============================================================================
  // Public Methods - Conversation Management
  // ============================================================================

  /// Switch to an existing conversation.
  Future<void> switchConversation(String id) async {
    // Flush current conversation progress before switching
    await _chatActions.flushConversationProgress(currentConversation);

    if (currentConversation?.id == id) return;

    // Leaving a conversation flushes its pending idle digest (evaluation
    // §5.6). No-op when nothing is pending.
    final previousId = currentConversation?.id;
    if (previousId != null) {
      // Fire-and-forget: switching must not wait on a model call.
      unawaited(_recentChatsDigestScheduler.flush(previousId));
    }

    await _chatService.ensureConversationLoaded(id);
    _chatService.setCurrentConversation(id);
    final convo = _chatService.getConversation(id);
    if (convo != null) {
      _chatController.setCurrentConversation(convo);
      _streamController.clearGeminiThoughtSigs();
      notifyListeners();
      onConversationSwitched?.call();
      // Catch-up: a conversation whose title never got generated (voice
      // turn, stopped/failed turn, earlier silent failure) gets one more
      // chance the next time it is opened. The gate inside
      // _maybeGenerateTitleFor keeps this a no-op for named conversations
      // and empty ones; a still-generating conversation titles itself at
      // turn end.
      if (!loadingConversationIds.contains(id)) {
        unawaited(_maybeGenerateTitleFor(id));
      }
    }
  }

  /// Create a new conversation.
  Future<void> createNewConversation() async {
    // Flush current conversation progress before creating new
    await _chatActions.flushConversationProgress(currentConversation);

    final previousId = currentConversation?.id;
    if (previousId != null) {
      unawaited(_recentChatsDigestScheduler.flush(previousId));
    }

    final ap = _contextProvider.read<AssistantProvider>();
    final assistantId = ap.currentAssistantId;
    final a = ap.currentAssistant;

    final conversation = await _chatService.createDraftConversation(
      title: getTitleForLocale(_contextProvider),
      assistantId: assistantId,
    );

    _chatController.setCurrentConversation(conversation);
    _streamController.clearAllState();
    notifyListeners();

    // Inject assistant preset messages into new conversation (ordered)
    try {
      final ap2 = _contextProvider.read<AssistantProvider>();
      final presets = ap2.getPresetMessagesForAssistant(a?.id);
      if (presets.isNotEmpty && currentConversation != null) {
        for (final pm in presets) {
          final role = (pm['role'] == 'assistant') ? 'assistant' : 'user';
          final content = (pm['content'] ?? '').trim();
          if (content.isEmpty) continue;
          await _chatService.addMessage(
            conversationId: currentConversation!.id,
            role: role,
            content: content,
          );
          _chatController.reloadMessages();
          notifyListeners();
        }
      }
    } catch (_) {}

    onScrollToBottom?.call();
  }

  /// Fork conversation at a specific message.
  Future<void> forkConversation(ChatMessage message) async {
    // Determine included groups up to the message's group (inclusive)
    final Map<String, int> groupFirstIndex = <String, int>{};
    final List<String> groupOrder = <String>[];
    for (int i = 0; i < messages.length; i++) {
      final gid0 = (messages[i].groupId ?? messages[i].id);
      if (!groupFirstIndex.containsKey(gid0)) {
        groupFirstIndex[gid0] = i;
        groupOrder.add(gid0);
      }
    }
    final targetGroup = (message.groupId ?? message.id);
    final targetOrderIndex = groupOrder.indexOf(targetGroup);
    if (targetOrderIndex < 0) return;

    final includeGroups = groupOrder.take(targetOrderIndex + 1).toSet();
    final selected = [
      for (final m in messages)
        if (includeGroups.contains(m.groupId ?? m.id)) m,
    ];
    // Filter version selections to included groups
    final sel = <String, int>{};
    for (final gid in includeGroups) {
      final v = versionSelections[gid];
      if (v != null) sel[gid] = v;
    }

    // A fork that includes the active checkpoint's source range keeps the
    // summary effective in the new conversation. A cut before the keep anchor
    // drops that anchor so the post-source tail remains visible.
    ContextCheckpoint? activeCheckpoint;
    for (final checkpoint in _chatService.getContextCheckpoints(
      currentConversation?.id ?? '',
    )) {
      if (!checkpoint.isActive) continue;
      if (activeCheckpoint == null ||
          checkpoint.createdAt.isAfter(activeCheckpoint.createdAt)) {
        activeCheckpoint = checkpoint;
      }
    }
    final checkpointsToClone = <ContextCheckpoint>[];
    if (activeCheckpoint != null) {
      final endOrder = groupOrder.indexOf(activeCheckpoint.sourceEndGroupId);
      if (endOrder >= 0 && targetOrderIndex >= endOrder) {
        final keepOrder = activeCheckpoint.keepFromGroupId == null
            ? -1
            : groupOrder.indexOf(activeCheckpoint.keepFromGroupId!);
        final keepIncluded =
            activeCheckpoint.keepFromGroupId == null ||
            (keepOrder >= 0 && targetOrderIndex >= keepOrder);
        checkpointsToClone.add(
          activeCheckpoint.copyWith(
            clearSupersedes: true,
            clearKeepFromGroupId: !keepIncluded,
            updatedAt: DateTime.now(),
          ),
        );
      }
    }
    final newConvo = await _chatService.forkConversation(
      title: getTitleForLocale(_contextProvider),
      assistantId: currentConversation?.assistantId,
      sourceMessages: selected,
      versionSelections: sel,
      contextCheckpoints: checkpointsToClone,
    );

    // Switch to the new conversation
    await _chatService.ensureConversationLoaded(newConvo.id);
    _chatService.setCurrentConversation(newConvo.id);
    _chatController.setCurrentConversation(newConvo);
    _restoreMessageUiState();
    notifyListeners();
    onConversationSwitched?.call();
    onScrollToBottom?.call();
  }

  /// Clear context (toggle truncate at tail).
  ///
  /// 非破壞性：只移動上下文分界點，訊息、版本與對話標題都不會被改動。
  ///
  /// 刻意不重建標題：舊訊息（與其自動生成的標題）仍是可辨識的歷史。注意自動
  /// 標題機制只在標題仍是預設值時才會生成，所以保留的標題會沿用到使用者手動
  /// 改名為止——這是「不摧毀使用者資料」的取捨。
  Future<void> clearContext() async {
    final convo = currentConversation;
    if (convo == null) return;

    final updated = await _chatService.toggleTruncateAtTail(convo.id);
    if (updated != null) {
      _chatController.updateCurrentConversation(updated);
      notifyListeners();
    }
  }

  // ============================================================================
  // Manual context compression (docs/manual_compression_plan.md)
  // ============================================================================

  ContextCompressionService get compressionService => _compressionService;

  CompressionJobState? get compressionJob {
    final current = _compressionService.jobFor(currentConversation?.id);
    if (current != null) return current;
    final jobs = _compressionService.jobs.values;
    return jobs.isEmpty ? null : jobs.first;
  }

  bool get isCompressing =>
      _compressionService.isRunning(currentConversation?.id);

  List<ContextCheckpoint> getContextCheckpoints(String conversationId) =>
      _chatService.getContextCheckpoints(conversationId);

  void cancelCompression() {
    final id = currentConversation?.id;
    if (id != null) _compressionService.cancel(id);
  }

  void cancelCompressionFor(String conversationId) =>
      _compressionService.cancel(conversationId);

  Future<CompressionOutcome> startCompression({
    required int keepTurns,
    required String templateId,
    String? focus,
    bool applyToNewConversation = false,
    ContextCheckpoint? recompressTarget,
  }) async {
    final convo = currentConversation;
    if (convo == null) {
      return const CompressionOutcome(errorKey: 'no_conversation');
    }
    final initialConversationId = convo.id;
    if (isCurrentConversationLoading) {
      return const CompressionOutcome(errorKey: 'generating');
    }
    if (_chatActions.isAiTeamRunActive(convo.id)) {
      return const CompressionOutcome(errorKey: 'ai_team_active');
    }
    if (_compressionService.isRunning(convo.id)) {
      return const CompressionOutcome(errorKey: 'already_running');
    }
    final outcome = await _compressionService.start(
      conversation: convo,
      messages: messages,
      keepTurns: keepTurns,
      templateId: templateId,
      focus: focus,
      applyToNewConversation: applyToNewConversation,
      recompressTarget: recompressTarget,
    );
    if (outcome.newConversationId != null) {
      await switchConversation(outcome.newConversationId!);
    } else if (outcome.ok && currentConversation?.id == initialConversationId) {
      _chatController.updateCurrentConversation(
        _chatService.getConversation(initialConversationId),
      );
      notifyListeners();
    }
    return outcome;
  }

  Future<void> editCheckpointSummary(String checkpointId, String summary) =>
      _compressionService.editSummary(checkpointId, summary);

  Future<void> revokeCheckpoint(String checkpointId) =>
      _compressionService.revoke(checkpointId);

  Future<void> restoreCheckpoint(String checkpointId) =>
      _compressionService.restore(checkpointId);

  Future<void> deleteCheckpoint(String checkpointId) =>
      _compressionService.deletePermanently(checkpointId);

  /// Legacy character-count path retained only for the old test suite.
  /// Returns null on success, or an error key string on failure.
  Future<String?> compressContext({
    required CompressContextOptions options,
  }) async {
    final convo = currentConversation;
    if (convo == null) return 'no_conversation';

    // Get messages and collapse to selected versions
    final allMsgs = _chatService.getMessages(convo.id);
    final collapsed = collapseVersions(allMsgs);
    if (collapsed.isEmpty) return 'no_messages';

    // Build conversation text for compression
    final joined = buildConversationTextForCompression(collapsed);
    if (joined.trim().isEmpty) return 'no_messages';

    final content = buildCompressContextContent(joined, options);
    final locale = Localizations.localeOf(_contextProvider).toLanguageTag();

    // Resolve model: compress model ?? summary model ?? title model ?? assistant model ?? global default
    final settings = _contextProvider.read<SettingsProvider>();
    final ap = _contextProvider.read<AssistantProvider>();
    final assistant = convo.assistantId != null
        ? ap.getById(convo.assistantId!)
        : ap.currentAssistant;

    final provKey =
        settings.compressModelProvider ??
        settings.summaryModelProvider ??
        settings.titleModelProvider ??
        assistant?.chatModelProvider ??
        settings.currentModelProvider;
    final mdlId =
        settings.compressModelId ??
        settings.summaryModelId ??
        settings.titleModelId ??
        assistant?.chatModelId ??
        settings.currentModelId;
    if (provKey == null || mdlId == null) return 'no_model';

    final cfg = settings.getProviderConfig(provKey);

    // Build compression prompt from settings template
    final prompt = settings.compressPrompt
        .replaceAll('{content}', content)
        .replaceAll('{locale}', locale);

    try {
      final summary = (await ChatApiService.generateText(
        config: cfg,
        modelId: mdlId,
        prompt: prompt,
        sessionId: convo.id,
      )).trim();

      if (summary.isEmpty) return 'empty_summary';

      // Create new conversation with the summary as first user message
      final newConvo = await _chatService.createDraftConversation(
        title: convo.title,
        assistantId: convo.assistantId,
      );
      final workspaceConfig = _chatService.getConversationWorkspaceConfig(
        convo.id,
      );
      if (workspaceConfig != null) {
        await _chatService.setConversationWorkspaceConfig(
          newConvo.id,
          workspaceConfig,
        );
      }

      await _chatService.addMessage(
        conversationId: newConvo.id,
        role: 'user',
        content: summary,
      );

      // Switch to the new conversation
      _chatService.setCurrentConversation(newConvo.id);
      _chatController.setCurrentConversation(
        _chatService.getConversation(newConvo.id) ?? newConvo,
      );
      _streamController.clearAllState();
      notifyListeners();
      onConversationSwitched?.call();
      onScrollToBottom?.call();

      return null; // success
    } catch (e) {
      return e.toString();
    }
  }

  /// Update current conversation reference.
  void updateCurrentConversation(Conversation? conversation) {
    _chatController.updateCurrentConversation(conversation);
    notifyListeners();
  }

  /// Reload messages from storage.
  void reloadMessages() {
    _chatController.reloadMessages();
    notifyListeners();
  }

  /// Set selected version for a message group.
  Future<void> setSelectedVersion(String groupId, int version) async {
    await _chatController.setSelectedVersion(groupId, version);
    notifyListeners();
    // Context usage and conversation cost depend on the effective version.
    onMessagesChanged?.call();
  }

  // ============================================================================
  // Public Methods - UI State
  // ============================================================================

  /// Restore per-message UI states after switching conversations.
  void restoreMessageUiState() {
    _restoreMessageUiState();
    notifyListeners();
  }

  void _restoreMessageUiState() {
    for (int i = 0; i < messages.length; i++) {
      final m = messages[i];
      if (m.role == 'assistant') {
        _streamController.restoreMessageUiState(
          m,
          getToolPartSummariesFromDb: (id) =>
              _chatService.getToolPartSummaries(id),
          getGeminiThoughtSigFromDb: (id) =>
              _chatService.getGeminiThoughtSignature(id),
          getAnswerReviewFromDb: (id) => _chatService.getAnswerReview(id),
        );

        // Clean content from gemini thought signatures
        final cleanedContent = _streamController.captureGeminiThoughtSignature(
          m.content,
          m.id,
        );
        if (cleanedContent != m.content) {
          final updated = m.copyWith(content: cleanedContent);
          messages[i] = updated;
          unawaited(_chatService.updateMessage(m.id, content: cleanedContent));
        }

        // Clean up any inline base64 images persisted from earlier runs
        onScheduleImageSanitize?.call(
          m.id,
          messages[i].content,
          immediate: true,
        );
      }
    }
  }

  /// Serialize reasoning segments to JSON string.
  String serializeReasoningSegments(
    List<stream_ctrl.ReasoningSegmentData> segments,
  ) {
    return _streamController.serializeReasoningSegments(segments);
  }

  /// Collapse message versions to show only selected version per group.
  List<ChatMessage> collapseVersions(List<ChatMessage> items) {
    return _chatController.collapseVersions(items);
  }

  /// Group messages by their groupId.
  Map<String, List<ChatMessage>> groupMessagesByGroup() {
    return _chatController.groupMessagesByGroup();
  }

  // ============================================================================
  // Title Generation
  // ============================================================================

  /// In-flight guard: the trigger sites (turn end / error / stop /
  /// catch-up on open) can overlap; only one title request per
  /// conversation at a time.
  final Set<String> _titleGenerationInFlight = <String>{};

  /// Generate title for a conversation if needed.
  Future<void> _maybeGenerateTitleFor(
    String conversationId, {
    bool force = false,
  }) async {
    if (_titleGenerationInFlight.contains(conversationId)) return;
    _titleGenerationInFlight.add(conversationId);
    try {
      await _maybeGenerateTitleForInner(conversationId, force: force);
    } finally {
      _titleGenerationInFlight.remove(conversationId);
    }
  }

  Future<void> _maybeGenerateTitleForInner(
    String conversationId, {
    bool force = false,
  }) async {
    final convo = _chatService.getConversation(conversationId);
    if (convo == null) return;
    // Locale-independent: a conversation created under another app
    // language still carries that language's default title.
    if (!force && !isDefaultConversationTitle(convo.title)) return;

    final settings = _contextProvider.read<SettingsProvider>();
    final assistantProvider = _contextProvider.read<AssistantProvider>();

    // Get assistant for this conversation
    final assistant = convo.assistantId != null
        ? assistantProvider.getById(convo.assistantId!)
        : assistantProvider.currentAssistant;

    // Decide model: prefer title model, else fall back to assistant's model, then to global default
    final provKey =
        settings.titleModelProvider ??
        assistant?.chatModelProvider ??
        settings.currentModelProvider;
    final mdlId =
        settings.titleModelId ??
        assistant?.chatModelId ??
        settings.currentModelId;
    if (provKey == null || mdlId == null) return;
    final cfg = settings.getProviderConfig(provKey);

    // Build content from messages (truncate to reasonable length)
    final msgs = _chatService.getMessages(convo.id);
    final tIndex = convo.truncateIndex;
    final List<ChatMessage> sourceAll = (tIndex >= 0 && tIndex <= msgs.length)
        ? msgs.sublist(tIndex)
        : msgs;
    final List<ChatMessage> source = collapseVersions(sourceAll);
    final joined = source
        .where((m) => m.content.isNotEmpty)
        .map(
          (m) =>
              '${m.role == 'assistant' ? 'Assistant' : 'User'}: ${m.content}',
        )
        .join('\n\n');
    // Nothing to summarize (preset-only / empty conversation): a model
    // call would be wasted and could return garbage.
    if (joined.trim().isEmpty) return;
    final content = joined.length > 3000 ? joined.substring(0, 3000) : joined;
    final locale = Localizations.localeOf(_contextProvider).toLanguageTag();

    String prompt = settings.titlePrompt
        .replaceAll('{locale}', locale)
        .replaceAll('{content}', content);

    try {
      final title = (await ChatApiService.generateText(
        config: cfg,
        modelId: mdlId,
        prompt: prompt,
        sessionId: convo.id,
        thinkingBudget: settings.titleGenerationThinkingBudgetFor(
          assistant?.thinkingBudget,
        ),
      ).timeout(const Duration(seconds: 60))).trim();

      if (title.isNotEmpty) {
        await _chatService.renameConversation(convo.id, title);
        if (currentConversation?.id == convo.id) {
          _chatController.updateCurrentConversation(
            _chatService.getConversation(convo.id),
          );
          notifyListeners();
        }
      }
    } catch (e) {
      // Silent forever is undebuggable: at least record why a title was
      // not produced (auth, quota, 4xx, timeout).
      FlutterLogger.log('title generation failed: $e', tag: 'title');
    }
  }

  /// Force generate title for the current conversation.
  Future<void> generateTitle({bool force = false}) async {
    final cid = currentConversation?.id;
    if (cid != null) {
      await _maybeGenerateTitleFor(cid, force: force);
    }
  }

  /// Generate a title for an arbitrary conversation (voice turns bypass
  /// the composer and carry their own conversation id).
  Future<void> generateTitleFor(String conversationId) async {
    await _maybeGenerateTitleFor(conversationId);
  }

  // ============================================================================
  // Summary Generation
  // ============================================================================

  /// Flushes every pending idle digest immediately (app background / leaving
  /// the conversation).
  Future<void> flushRecentChatsDigests() =>
      _recentChatsDigestScheduler.flushAll();

  /// Startup catch-up: a throttled pass over recent conversations whose
  /// digest is behind (max 4, newest first). 429 or any error aborts the
  /// batch so a limited API key never stalls startup.
  Future<void> maybeBackfillRecentChatsDigests() async {
    if (_recentChatsBackfillStarted) return;
    _recentChatsBackfillStarted = true;
    try {
      await _recentChatsService.backfill();
    } catch (_) {}
  }

  /// Single-conversation refresh: drops this conversation's frozen directory;
  /// the next request rebuilds it.
  Future<bool> refreshRecentChatsSnapshot(String conversationId) =>
      _recentChatsService.refreshSnapshot(conversationId);

  /// Assistant-level purge used by the summary-management settings page.
  Future<int> clearRecentChatsSnapshotsForAssistant(String assistantId) =>
      _recentChatsService.clearSnapshotsForAssistant(assistantId);

  /// Scheduler callback: generate, then refresh the open conversation so the
  /// summary list / digest timestamp do not stay stale in the UI.
  Future<void> _runRecentChatsDigest(String conversationId) async {
    final outcome = await _recentChatsService.generateDigest(conversationId);
    if (outcome != RecentChatsDigestOutcome.generated) return;
    if (currentConversation?.id == conversationId) {
      final updated = _chatService.getConversation(conversationId);
      if (updated != null) {
        _chatController.updateCurrentConversation(updated);
      }
      notifyListeners();
    }
  }

  // ============================================================================
  // Model Capability Checks
  // ============================================================================

  bool isReasoningModel(String providerKey, String modelId) {
    return _generationController.isReasoningModel(providerKey, modelId);
  }

  bool isToolModel(String providerKey, String modelId) {
    return _generationController.isToolModel(providerKey, modelId);
  }

  bool isReasoningEnabled(int? budget) {
    return _generationController.isReasoningEnabled(budget);
  }

  // ============================================================================
  // Cleanup
  // ============================================================================

  /// Flush current conversation progress (for switching/creating).
  Future<void> flushCurrentConversationProgress() async {
    await _chatActions.flushConversationProgress(currentConversation);
  }

  /// Clean up message state (reasoning, tools, etc.) for removed messages.
  void cleanupMessageState(List<String> messageIds) {
    for (final id in messageIds) {
      _streamController.clearMessageState(id);
    }
  }
}
