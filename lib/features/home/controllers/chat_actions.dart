import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/models/ai_team_config.dart';
import '../../../core/models/answer_review.dart';
import '../../../core/models/assistant.dart';
import '../../../core/models/chat_input_data.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/conversation.dart';
import '../../../core/models/message_usage.dart';
import '../../../core/services/pricing/pricing_service.dart';
import '../../../core/models/token_usage.dart';
import '../../../core/providers/ai_team_provider.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/model_provider.dart';
import '../../../core/services/ai_team_evidence.dart';
import '../../../core/services/api/api_request_encoding.dart';
import '../../../core/services/api/attachment_kind.dart';
import '../../../core/services/api/chat_api_service.dart';
import '../../../core/services/api/inline_media_budget.dart';
import '../../../core/services/api/learned_context_windows.dart';
import '../../../core/services/api/native_input_parts.dart';
import '../../../core/services/api/native_input_policy.dart';
import '../../../core/services/api/responses_media.dart';
import '../../../core/services/api/opencode.dart';
import '../../../core/services/api/opencode_errors.dart';
import '../../../core/services/api/tool_result_images.dart';
import '../../../core/services/tools/generate_image_tool.dart';
import '../../../core/services/api/stream_retry_policy.dart';
import '../../../core/services/api/transient_stream_error.dart';
import '../../../core/services/auth/oauth_errors.dart';
import '../../../core/services/auth/oauth_failure.dart';
import '../../../core/services/auth/oauth_recovery_registry.dart';
import '../../../core/services/auth/provider_oauth_service.dart';
import '../../../core/services/agent/approval.dart';
import '../../../core/services/agent/compaction/context_trim.dart';
import '../../../core/services/agent/compaction/midrun_compactor.dart';
import '../../../core/services/background/background_run_monitor.dart';
import '../../../core/services/shell/shell_run_service.dart';
import '../../../core/services/chat/ask_user_models.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/chat/storage/message_part_codec.dart';
import '../../../core/services/chat/todo_models.dart';
import '../../../core/services/chat/todo_projection.dart';
import '../../../core/services/chat/todo_v1_migration.dart';
import '../../../core/services/chat/turn_queue/dispatch_gate.dart';
import '../../../core/services/chat/turn_queue/send_gate.dart';
import '../../../core/services/chat/turn_queue/steering_mailbox.dart';
import '../../../core/services/chat/turn_queue/turn_queue.dart';
import '../../../core/services/workspace/workspace_resolver.dart';
import '../../../core/services/video/video_job_manager.dart';
import '../../../core/services/video/video_model_capabilities.dart';
import '../../../core/services/video/video_model_registry.dart';
import '../models/video_composer_draft.dart';
import '../../../l10n/app_localizations.dart';
import '../../../utils/assistant_regex.dart';
import '../../../core/models/assistant_regex.dart';
import '../../../utils/markdown_media_sanitizer.dart';
import '../../../utils/sandbox_path_resolver.dart';
import '../../../core/services/agent/agent_orchestrator.dart';
import '../../../core/services/agent/answer_review.dart';
import '../../../core/services/agent/subagent.dart';
import '../../../core/services/agent/subagent_mention.dart';
import '../../../core/services/agent/subagent_profiles.dart';
import '../../../core/services/agent/checkpoint/agent_run_checkpoint.dart';
import '../../../core/services/agent/subagent_session_store.dart';
import '../../../core/services/agent/checkpoint/agent_run_checkpoint_store.dart';
import '../../../core/services/agent/checkpoint/agent_run_journal.dart';
import '../../../core/services/logging/flutter_logger.dart';
import '../services/attachment_modality_gate.dart';
import '../services/message_generation_service.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../chat/widgets/chat_message_widget.dart';
import 'chat_controller.dart';
import 'generation_controller.dart';
import 'stream_controller.dart' as stream_ctrl;

/// Result of a send/regenerate action.
class ChatActionResult {
  final bool success;
  final String? errorMessage;
  final ChatMessage? assistantMessage;

  ChatActionResult({
    required this.success,
    this.errorMessage,
    this.assistantMessage,
  });

  factory ChatActionResult.success(ChatMessage assistantMessage) =>
      ChatActionResult(success: true, assistantMessage: assistantMessage);

  factory ChatActionResult.error(String message) =>
      ChatActionResult(success: false, errorMessage: message);

  factory ChatActionResult.noModel() =>
      ChatActionResult(success: false, errorMessage: 'no_model');
}

/// Localized message for a typed media failure (Responses media / planner
/// inline media budget). Returns null for unrelated errors so callers keep the
/// existing fallback chain. Never surfaces raw English wire messages.
String? responsesMediaErrorText(AppLocalizations? l10n, Object error) {
  if (error is InlineMediaBudgetExceededException) {
    return l10n?.attachmentErrorInlineMediaTooLarge ??
        'Video and attachments exceed the 24 MB inline media limit. '
            'Shorten or remove the video, or use GPT-6.3 Astra hosted video.';
  }
  if (error is InlineMediaUnreadableException) {
    return l10n?.attachmentErrorVideoUnsupportedFormat ??
        'The video file is unreadable or uses an unsupported format.';
  }
  if (error is ResponsesMediaError) {
    switch (error.code) {
      case ResponsesMediaError.videoToolsConflict:
      case ResponsesMediaError.toolChoiceConflict:
        return l10n?.videoToolsConflictNotice ??
            'OpenAI hosted video cannot run with client tools. Disable tools '
                'or use a separate chat.';
      case ResponsesMediaError.videoRequiresOpenAiKey:
        return l10n?.videoRequiresOpenAiKeyNotice ??
            'Video input requires an OpenAI API key (ChatGPT sign-in does '
                'not support hosted video).';
      case ResponsesMediaError.conversationUnsupported:
      case ResponsesMediaError.customOverrideConflict:
        return l10n?.responsesMediaCustomOverrideConflict ??
            'Remove the custom input or model override before sending audio '
                'or video.';
      case ResponsesMediaError.inlineAudioTooLarge:
        return l10n?.attachmentErrorInlineAudioTooLarge ??
            'Inline audio exceeds the 24 MB limit. Shorten the audio or start '
                'a new chat.';
      case ResponsesMediaError.inlineMediaTooLarge:
        return l10n?.attachmentErrorInlineMediaTooLarge ??
            'Video and attachments exceed the 24 MB inline media limit.';
      case ResponsesMediaError.unsupportedVideoConnection:
        return l10n?.unsupportedVideoInputBlocked ??
            'This model or provider cannot receive video attachments.';
      case ResponsesMediaError.unsupportedAudioConnection:
        return l10n?.attachmentErrorUnsupportedProvider ??
            'This provider does not support native input.';
      case ResponsesMediaError.videoTooLarge:
        return l10n?.attachmentErrorVideoTooLarge ??
            'The video exceeds the 512 MB limit.';
      case ResponsesMediaError.audioTooLarge:
        return l10n?.attachmentErrorAudioTooLarge ??
            'The audio exceeds the 100 MB limit.';
      case ResponsesMediaError.unsupportedAudioFormat:
        return l10n?.attachmentErrorUnsupportedFormat ??
            'Unsupported audio format.';
      case ResponsesMediaError.fileUnreadable:
        return l10n?.attachmentErrorUnavailable ??
            'The attachment is missing or unreadable.';
      case ResponsesMediaError.filesUploadFailed:
        return l10n?.attachmentErrorUploadFailed ??
            'Could not upload the attachment to the provider. Try again.';
      case ResponsesMediaError.audioEnableInput:
      case ResponsesMediaError.videoEnableInput:
        return l10n?.attachmentNotSupportedByModel ??
            'This model or provider cannot receive this attachment.';
    }
  }
  return null;
}

/// Actions class for chat operations (send, regenerate, cancel, streaming).
///
/// This class contains ONLY business logic, NO UI operations.
/// It operates on messages, calls services/streams, and returns results.
/// UI layer is responsible for handling snackbars, scrolling, animations, etc.
///
/// Key responsibilities:
/// - Send new messages
/// - Regenerate existing messages
/// - Cancel streaming
/// - Handle stream chunks (reasoning, tools, content)
/// - Manage streaming state
class ChatActions {
  ChatActions({
    required this.chatService,
    required this.chatController,
    required this.streamController,
    required this.generationController,
    required this.messageGenerationService,
    required this.contextProvider,
    ProviderOAuthService? oauthService,
    OAuthRecoveryRegistry? oauthRecoveryRegistry,
    AgentRunCheckpointStore? checkpointStore,
    AgentRunFence? runFence,
  }) : oauthService = oauthService ?? ProviderOAuthService.instance,
       oauthRecoveryRegistry =
           oauthRecoveryRegistry ?? OAuthRecoveryRegistry.instance,
       _checkpointStore = checkpointStore ?? AgentRunCheckpointStore.instance,
       _runFence = runFence ?? AgentRunFence.instance;

  final ChatService chatService;
  final ChatController chatController;
  final stream_ctrl.StreamController streamController;
  final GenerationController generationController;
  final MessageGenerationService messageGenerationService;
  final BuildContext contextProvider;
  final AgentRunCheckpointStore _checkpointStore;
  final AgentRunFence _runFence;

  /// Subscription-account state and per-message auth failures (plan M4).
  /// Injected in tests; defaults to the app-wide singletons in production.
  final ProviderOAuthService oauthService;
  final OAuthRecoveryRegistry oauthRecoveryRegistry;

  /// P0-2/P0-3 agent-loop driver: the only generation path (the transport is
  /// single-round). Stateless per run.
  final AgentOrchestrator _agentOrchestrator = AgentOrchestrator();

  // ============================================================================
  // Callbacks for UI updates (set by HomeViewModel)
  // ============================================================================

  /// Called when messages list is updated.
  VoidCallback? onMessagesChanged;

  /// Called when conversation loading state changes.
  void Function(String conversationId, bool loading)? onLoadingChanged;

  /// Called when stream content is updated (for throttled updates).
  void Function(String messageId, String content, int totalTokens)?
  onContentUpdated;

  /// Called when an error occurs during streaming.
  void Function(String error)? onStreamError;

  /// Called when the L1 retry loop is about to reissue a request after a
  /// transient network failure or silent stream interruption. The UI uses
  /// this to display a "正在重試 X/3…" info snackbar.
  ///
  /// [conversationId] identifies the conversation the retry belongs to,
  /// so the UI can ignore retries for conversations the user has since
  /// navigated away from.
  ///
  /// [errorKind] is one of `'transient_retry'` (network-level failure) or
  /// `'silent_interrupt_retry'` (SSE body ended without a finish marker).
  void Function(
    int attempt,
    int maxAttempts,
    String errorKind,
    String conversationId,
  )?
  onStreamRetry;

  /// Called when stream finishes and title may need to be generated.
  void Function(String conversationId)? onMaybeGenerateTitle;

  /// Called at a turn end so the idle digest can be scheduled (debounced; the
  /// digest is never rewritten mid-conversation).
  void Function(String conversationId)? onMaybeGenerateSummary;

  /// Called to schedule inline image sanitization.
  void Function(String messageId, String content, {bool immediate})?
  onScheduleImageSanitize;

  /// Called when streaming finishes.
  VoidCallback? onStreamFinished;

  /// Called after a durable agent-run checkpoint is written or cleared, so
  /// the UI can refresh the resume banner without waiting for a restart.
  VoidCallback? onRunCheckpointChanged;

  // ============================================================================
  // Private Helpers
  // ============================================================================

  List<ChatMessage> get _messages => chatController.messages;
  Map<String, int> get _versionSelections => chatController.versionSelections;
  Conversation? get _currentConversation => chatController.currentConversation;
  Set<String> get _loadingConversationIds =>
      chatController.loadingConversationIds;
  Map<String, StreamSubscription<dynamic>> get _conversationStreams =>
      chatController.conversationStreams;

  /// Direct `@profile` runs that own the assistant placeholder. Stop must be
  /// able to veto a run that is still preparing its context.
  final Set<String> _activeDelegatedSubagentIds = <String>{};
  final Set<String> _cancelledDelegatedSubagentIds = <String>{};

  /// Pending AI Team proposals JSON (messageId → JSON string) awaiting persistence after aggregator finishes.
  final Map<String, String> _aiTeamPendingProposals = {};

  /// P1-1: one in-flight decision per tool call. Tool execution can take
  /// minutes (`shell_run`); without this lock a second tap re-runs the command
  /// and starts a competing continuation (2026-11-10 Windows report).
  final Set<String> _approvalResolutionsInFlight = <String>{};

  /// Current AI Team proposer stream subscription (local, NOT in _conversationStreams per K1)
  StreamSubscription<ChatStreamChunk>? _aiTeamProposerSub;

  /// Whether AI Team is currently in proposal phase (for cancel handling)
  bool _aiTeamInProposalPhase = false;

  /// Cancellation flag for AI Team proposal loop
  bool _aiTeamCancelled = false;

  /// Cancellation signal completer for AI Team proposer (R1: prevents deadlock on cancel)
  Completer<void>? _aiTeamCancelCompleter;

  void _setConversationLoading(String conversationId, bool loading) {
    chatController.setConversationLoading(conversationId, loading);
    onLoadingChanged?.call(conversationId, loading);
  }

  bool _isReasoningModel(String providerKey, String modelId) {
    return generationController.isReasoningModel(providerKey, modelId);
  }

  bool _isReasoningEnabled(int? budget) {
    return messageGenerationService.isReasoningEnabled(budget);
  }

  /// Transform raw content using assistant regexes.
  String _transformAssistantContent(
    stream_ctrl.StreamingState state, [
    String? raw,
  ]) {
    return applyAssistantRegexes(
      raw ?? state.fullContentRaw,
      assistant: state.ctx.assistant,
      scope: AssistantRegexScope.assistant,
      visual: false,
    );
  }

  /// Inline media preflight for the planner-video path (Gemini / OpenAI-
  /// compatible chat): video base64 + same-turn native audio/PDF must fit the
  /// shared 24 MiB inline media budget. Returns an error code or null. Images
  /// are deliberately not counted (the planner degrades older images).
  Future<String?> _inlineMediaBudgetError(
    ChatInputData input,
    NativeInputPolicy policy,
    bool nativeInputsEnabled,
  ) async {
    if (!nativeInputsEnabled) return null;
    if (!policy.nativeVideo ||
        policy.protocol == NativeInputProtocol.responses) {
      return null;
    }
    var videoBytes = 0;
    for (final doc in input.documents) {
      final kind = attachmentKindFor(doc.mime, doc.fileName);
      if (kind != AttachmentKind.video) continue;
      try {
        videoBytes += await mediaEncodedBytesForPath(
          doc.path,
          fixPath: SandboxPathResolver.fix,
        );
      } catch (_) {
        // Unreadable videos are rejected by the planner/transport typed error.
      }
    }
    if (videoBytes == 0) return null;
    final nativeAttachments = <NativeAttachment>[];
    for (final doc in input.documents) {
      final kind = attachmentKindFor(doc.mime, doc.fileName);
      final wantsAudio = kind == AttachmentKind.audio && policy.nativeAudio;
      final wantsPdf = kind == AttachmentKind.pdf && policy.nativePdf;
      if (!wantsAudio && !wantsPdf) continue;
      nativeAttachments.add(
        NativeAttachment(
          path: doc.path,
          name: doc.fileName,
          mime: attachmentMimeFor(doc.mime, doc.fileName),
          kind: kind,
        ),
      );
    }
    final nativeBytes = nativeAttachments.isEmpty
        ? 0
        : await NativeInputParts.estimateEncodedBytes(
            protocol: policy.protocol,
            attachments: nativeAttachments,
            baseUrl: policy.baseUrl,
            fixPath: SandboxPathResolver.fix,
          );
    if (videoBytes + nativeBytes > inlineMediaBudgetBytes) {
      return 'inline_media_too_large';
    }
    return null;
  }

  /// Validates queued input before it enters the turn queue. Unsupported
  /// video / over-budget media must not enter the queue (a dispatch failure
  /// would otherwise be retried or pause the queue).
  Future<String?> _validateQueuedInput(
    String conversationId,
    ChatInputData input,
  ) async {
    if (input.documents.isEmpty) return null;
    try {
      final settings = contextProvider.read<SettingsProvider>();
      final conv = _currentConversation?.id == conversationId
          ? _currentConversation
          : chatService.getConversation(conversationId);
      final assistant = conv == null ? null : _assistantForConversation(conv);
      final modelConfig = messageGenerationService.getModelConfig(
        settings,
        assistant,
      );
      if (modelConfig.providerKey == null || modelConfig.modelId == null) {
        return null;
      }
      final aiTeam = contextProvider.read<AiTeamProvider>();
      final aiTeamConfig = aiTeam.config;
      var effProviderKey = modelConfig.providerKey!;
      var effModelId = modelConfig.modelId!;
      if (aiTeam.enabled && aiTeamConfig.aggregator != null) {
        effProviderKey = aiTeamConfig.aggregator!.providerKey;
        effModelId = aiTeamConfig.aggregator!.modelId;
      }
      final nativeInputsEnabled = nativeInputsEnabledForAiTeam(
        aiTeamEnabled: aiTeam.enabled,
        hasProposers: aiTeam.hasProposers,
      );
      final gateInfo = ChatApiService.effectiveModelInfo(
        settings.getProviderConfig(effProviderKey),
        effModelId,
      );
      final nativePolicy = resolveNativeInputPolicy(
        settings,
        effProviderKey,
        effModelId,
      );
      final unsupportedVideo = AttachmentModalityGate.unsupportedVideo(
        input.documents,
        gateInfo,
        nativeVideoEnabled: nativePolicy.nativeVideo && nativeInputsEnabled,
      );
      if (unsupportedVideo.isNotEmpty) return 'unsupported_video_input';
      return await _inlineMediaBudgetError(
        input,
        nativePolicy,
        nativeInputsEnabled,
      );
    } catch (_) {
      return null;
    }
  }

  // ============================================================================
  // Send Message
  // ============================================================================

  Future<void> _validateVideoInputs({
    required VideoModelCapabilities caps,
    required String prompt,
    required VideoGenerationOptions options,
    required List<VideoGenerationInput> inputs,
  }) async {
    if (prompt.trim().isEmpty) {
      throw const VideoTaskException('video_invalid_request');
    }
    if (prompt.length > caps.maxPromptChars) {
      throw const VideoTaskException('option_not_supported');
    }
    if (inputs.isNotEmpty && !caps.supportsAnyImage) {
      throw const VideoTaskException('option_not_supported');
    }
    var first = 0;
    var last = 0;
    var refs = 0;
    for (final input in inputs) {
      switch (input.role) {
        case VideoSourceRole.firstFrame:
          first++;
          break;
        case VideoSourceRole.lastFrame:
          last++;
          break;
        case VideoSourceRole.referenceImage:
          refs++;
          break;
      }
    }
    if (first > 1 || last > 1) {
      throw const VideoTaskException('option_not_supported');
    }
    if ((first > 0 && !caps.supportsFirstFrame) ||
        (last > 0 && !caps.supportsLastFrame)) {
      throw const VideoTaskException('option_not_supported');
    }
    if (refs > 0 &&
        (caps.maxReferenceImages == 0 || refs > caps.maxReferenceImages)) {
      throw const VideoTaskException('option_not_supported');
    }
    if (caps.framesExcludeReferences && (first > 0 || last > 0) && refs > 0) {
      throw const VideoTaskException('option_not_supported');
    }
    if (caps.requiresFirstFrame && first == 0) {
      throw const VideoTaskException('video_first_frame_required');
    }
    if (options.aspectRatio != null &&
        options.aspectRatio!.isNotEmpty &&
        options.aspectRatio != 'auto' &&
        options.aspectRatio != 'adaptive' &&
        !caps.isValidRatio(options.aspectRatio)) {
      throw const VideoTaskException('option_not_supported');
    }
    if (options.durationSec != null &&
        !caps.isValidDuration(options.durationSec)) {
      throw const VideoTaskException('option_not_supported');
    }
    if (options.resolution != null &&
        options.resolution!.trim().isNotEmpty &&
        !caps.isValidResolution(options.resolution)) {
      throw const VideoTaskException('option_not_supported');
    }
    var total = 0;
    for (final input in inputs) {
      File file;
      int size;
      try {
        file = File(input.path);
        if (!await file.exists()) {
          throw const VideoTaskException('video_invalid_request');
        }
        size = await file.length();
      } on VideoTaskException {
        rethrow;
      } catch (_) {
        throw const VideoTaskException('video_invalid_request');
      }
      if (size > kVideoSourceMaxSingleBytes) {
        throw const VideoTaskException('video_source_too_large');
      }
      total += size;
      if (total > kVideoSourceMaxTotalBytes) {
        throw const VideoTaskException('video_source_too_large');
      }
    }
  }

  /// Re-run a persisted video prompt as a NEW user/assistant turn using the
  /// original provider/model (not the currently selected model).
  Future<ChatActionResult> regenerateVideoTurn({
    required Conversation conversation,
    required VideoGenerationUIPart part,
  }) async {
    final settings = contextProvider.read<SettingsProvider>();
    final assistant = contextProvider
        .read<AssistantProvider>()
        .currentAssistant;
    final cfg = settings.providerConfigs[part.providerKey];
    if (cfg == null || !cfg.enabled) {
      return ChatActionResult.error('video_model_unavailable');
    }
    final caps = VideoModelRegistry.capabilitiesFor(cfg, part.modelId);
    if (caps == null) {
      return ChatActionResult.error('video_model_unavailable');
    }
    final inputs = part.inputRoles;
    return _sendVideoMessage(
      input: ChatInputData(
        text: part.prompt,
        imagePaths: <String>[for (final input in inputs) input.path],
        documents: const <DocumentAttachment>[],
        videoOptions: part.options,
        videoInputs: inputs,
      ),
      conversation: conversation,
      settings: settings,
      assistant: assistant,
      providerKey: part.providerKey,
      modelId: part.modelId,
      capabilities: caps,
    );
  }

  Future<ChatActionResult> _sendVideoMessage({
    required ChatInputData input,
    required Conversation conversation,
    required SettingsProvider settings,
    required Assistant? assistant,
    required String providerKey,
    required String modelId,
    required VideoModelCapabilities capabilities,
  }) async {
    final text = input.text.trim();
    if (text.isEmpty) return ChatActionResult.error('empty_input');
    if (input.documents.isNotEmpty) {
      return ChatActionResult.error('video_document_not_supported');
    }
    final manager = VideoJobManager.active;
    if (manager == null) {
      return ChatActionResult.error('video_model_unavailable');
    }
    VideoGenerationOptions options;
    List<VideoGenerationInput> inputs;
    if (input.videoOptions != null && input.videoInputs != null) {
      options = input.videoOptions!;
      inputs = input.videoInputs!;
    } else {
      final draft = VideoComposerDraftStore.instance.draftFor(
        conversationId: conversation.id,
        providerKey: providerKey,
        modelId: modelId,
        caps: capabilities,
      );
      options = draft.toOptions(modelName: modelId);
      inputs = draft.toInputs();
    }
    try {
      await _validateVideoInputs(
        caps: capabilities,
        prompt: text,
        options: options,
        inputs: inputs,
      );
    } on VideoTaskException catch (e) {
      return ChatActionResult.error(e.code);
    }

    // Create user prompt + empty assistant container; manager owns the part.
    final userMessage = await messageGenerationService.createUserMessage(
      conversationId: conversation.id,
      input: input,
      assistant: assistant,
    );
    _messages.add(userMessage);
    onMessagesChanged?.call();
    final assistantMessage = await messageGenerationService
        .createAssistantPlaceholder(
          conversationId: conversation.id,
          modelId: modelId,
          providerKey: providerKey,
        );
    try {
      await manager.submitTurn(
        conversationId: conversation.id,
        userMessageId: userMessage.id,
        assistantMessageId: assistantMessage.id,
        providerKey: providerKey,
        modelId: modelId,
        prompt: text,
        options: options,
        inputs: inputs,
      );
    } catch (e) {
      // Roll back the empty turn when the part could not be created.
      try {
        await chatService.deleteMessage(assistantMessage.id);
        await chatService.deleteMessage(userMessage.id);
      } catch (_) {}
      _messages.removeWhere(
        (m) => m.id == assistantMessage.id || m.id == userMessage.id,
      );
      onMessagesChanged?.call();
      final code = e is VideoTaskException ? e.code : 'video_generation_failed';
      return ChatActionResult.error(code);
    }
    final ready = assistantMessage.copyWith(isStreaming: false);
    final idx = _messages.indexWhere((m) => m.id == ready.id);
    if (idx >= 0) _messages[idx] = ready;
    onMessagesChanged?.call();
    return ChatActionResult.success(ready);
  }

  /// Send a new message and start generating assistant response.
  ///
  /// Returns [ChatActionResult] with success status and the assistant message.
  /// UI is responsible for:
  /// - Adding messages to the list (user + assistant)
  /// - Showing snackbars on errors
  /// - Scrolling to bottom
  /// - Haptic feedback
  Future<ChatActionResult> sendMessage({
    required ChatInputData input,
    required Conversation conversation,
  }) async {
    final content = input.text.trim();
    if (content.isEmpty &&
        input.imagePaths.isEmpty &&
        input.documents.isEmpty) {
      return ChatActionResult.error('empty_input');
    }

    final settings = contextProvider.read<SettingsProvider>();
    final assistantProvider = contextProvider.read<AssistantProvider>();
    final assistant = conversation.assistantId == null
        ? assistantProvider.currentAssistant
        : assistantProvider.getById(conversation.assistantId!);
    final assistantId = assistant?.id;

    // Video-output models bypass the entire text pipeline (no system prompt,
    // tools, AI Team, `@profile` delegation or stream). Read the active model
    // BEFORE any delegation/aggregator override.
    final activeModelConfig = messageGenerationService.getModelConfig(
      settings,
      assistant,
    );
    if (activeModelConfig.providerKey == null ||
        activeModelConfig.modelId == null) {
      return ChatActionResult.noModel();
    }
    final activeProviderKey = activeModelConfig.providerKey!;
    final activeModelId = activeModelConfig.modelId!;
    final activeCfg = settings.providerConfigs[activeProviderKey];
    if (activeCfg == null) {
      return ChatActionResult.noModel();
    }
    final activeVideoCaps = VideoModelRegistry.capabilitiesFor(
      activeCfg,
      activeModelId,
    );
    if (activeVideoCaps != null) {
      return _sendVideoMessage(
        input: input,
        conversation: conversation,
        settings: settings,
        assistant: assistant,
        providerKey: activeProviderKey,
        modelId: activeModelId,
        capabilities: activeVideoCaps,
      );
    }
    if (!activeCfg.enabled &&
        VideoModelRegistry.seedanceFamily(activeCfg, activeModelId) != null) {
      return ChatActionResult.error('video_model_unavailable');
    }

    // A leading `@profile` delegates directly to that helper. This path never
    // sends the task to the main model; the helper's final answer becomes the
    // assistant message, with a dedicated `delegate_subagent` card above it.
    final mention = parseSubagentMention(content);
    final delegatedProfile = mention == null
        ? null
        : SubagentProfiles.resolve(
            mention.profileId,
            // Desktop-only profiles (`browser_use`) must not be resolvable on
            // Android/iOS; otherwise a typed `@browser_use` would create a
            // delegation card only to fail inside `_runSubagent`.
            SubagentProfiles.visibleForPlatform(settings.subagentProfiles),
          );
    if (delegatedProfile != null &&
        mention != null &&
        mention.task.isNotEmpty &&
        settings.isWorkspaceToolEnabled(spawnSubagentToolName)) {
      _clearQueuePauseOnManualSend(conversation.id);
      final modelConfig = messageGenerationService.getModelConfig(
        settings,
        assistant,
      );
      final profileProvider = (delegatedProfile.providerKey ?? '').trim();
      final profileModel = (delegatedProfile.modelId ?? '').trim();
      final useProfileModel =
          profileProvider.isNotEmpty && profileModel.isNotEmpty;
      final directProviderKey = useProfileModel
          ? profileProvider
          : modelConfig.providerKey;
      final directModelId = useProfileModel
          ? profileModel
          : modelConfig.modelId;
      if (directProviderKey == null || directModelId == null) {
        return ChatActionResult.noModel();
      }
      if (useProfileModel) {
        final profileConfig = settings.providerConfigs[profileProvider];
        if (profileConfig == null || !profileConfig.enabled) {
          return ChatActionResult.error(
            'subagent_profile_provider_unavailable',
          );
        }
        if (!profileConfig.isModelEnabled(profileModel)) {
          return ChatActionResult.error('subagent_profile_model_unavailable');
        }
      }
      final continueSessionId =
          input.subagentSessionProfileId == delegatedProfile.id
          ? input.subagentSessionId
          : null;
      return _startDelegatedSubagent(
        input: input,
        conversation: conversation,
        settings: settings,
        assistant: assistant,
        assistantId: assistantId,
        profile: delegatedProfile,
        task: mention.task,
        sessionId: continueSessionId,
        providerKey: directProviderKey,
        modelId: directModelId,
      );
    }

    final modelConfig = messageGenerationService.getModelConfig(
      settings,
      assistant,
    );

    if (modelConfig.providerKey == null || modelConfig.modelId == null) {
      return ChatActionResult.noModel();
    }
    final providerKey = modelConfig.providerKey!;
    final modelId = modelConfig.modelId!;

    // Turn queue: a manual send unpauses the conversation's queue (§3.5).
    _clearQueuePauseOnManualSend(conversation.id);

    // AI Team: if enabled and aggregator specified, override model (K2 fix)
    final aiTeam = contextProvider.read<AiTeamProvider>();
    final aiTeamConfig = aiTeam.config;
    String effProviderKey = providerKey;
    String effModelId = modelId;
    if (aiTeam.enabled && aiTeamConfig.aggregator != null) {
      effProviderKey = aiTeamConfig.aggregator!.providerKey;
      effModelId = aiTeamConfig.aggregator!.modelId;
    }

    // AI Team fan-out cannot use one selected model's native capability for
    // every proposer (§7 F10).
    final nativeInputsEnabled = nativeInputsEnabledForAiTeam(
      aiTeamEnabled: aiTeam.enabled,
      hasProposers: aiTeam.hasProposers,
    );

    // Attachment modality gate (multimodal plan C1): warn up front when the
    // selected model has no audio input. The card is kept in the message; the
    // assembler omits the audio part (no mojibake, no provider 400). Video is
    // a hard gate: block the send before creating any message, keeping the
    // draft and attachments intact (no `[video: name]` fake placeholder).
    NativeInputPolicy? gatePolicy;
    try {
      final gateInfo = ChatApiService.effectiveModelInfo(
        settings.getProviderConfig(effProviderKey),
        effModelId,
      );
      final nativePolicy = resolveNativeInputPolicy(
        settings,
        effProviderKey,
        effModelId,
      );
      gatePolicy = nativePolicy;
      final unsupportedAudio = AttachmentModalityGate.unsupported(
        input.documents,
        gateInfo,
        nativeAudioEnabled: nativePolicy.nativeAudio && nativeInputsEnabled,
      );
      if (unsupportedAudio.isNotEmpty) {
        final l10n = AppLocalizations.of(contextProvider);
        if (l10n != null) {
          showAppSnackBar(
            contextProvider,
            message: l10n.unsupportedAttachmentStripped(
              unsupportedAudio.length,
            ),
            type: NotificationType.warning,
          );
        }
      }
      final unsupportedVideo = AttachmentModalityGate.unsupportedVideo(
        input.documents,
        gateInfo,
        nativeVideoEnabled: nativePolicy.nativeVideo && nativeInputsEnabled,
      );
      if (unsupportedVideo.isNotEmpty) {
        return ChatActionResult.error('unsupported_video_input');
      }
      final mediaError = await _inlineMediaBudgetError(
        input,
        nativePolicy,
        nativeInputsEnabled,
      );
      if (mediaError != null) {
        return ChatActionResult.error(mediaError);
      }
    } catch (_) {}

    // Create user message
    final userMessage = await messageGenerationService.createUserMessage(
      conversationId: conversation.id,
      input: input,
      assistant: assistant,
    );
    _messages.add(userMessage);
    onMessagesChanged?.call();

    _setConversationLoading(conversation.id, true);

    // Create assistant message placeholder (K2: use effective model)
    final assistantMessage = await messageGenerationService
        .createAssistantPlaceholder(
          conversationId: conversation.id,
          modelId: effModelId,
          providerKey: effProviderKey,
        );

    // Pre-create streaming notifier BEFORE adding message to list
    // so that MessageListView can detect it's streaming on first render
    streamController.markStreamingStarted(assistantMessage.id);

    _messages.add(assistantMessage);
    onMessagesChanged?.call();

    // Reset tool parts and initialize reasoning
    streamController.toolParts.remove(assistantMessage.id);
    final supportsReasoning = _isReasoningModel(effProviderKey, effModelId);
    final enableReasoning =
        supportsReasoning &&
        _isReasoningEnabled(
          assistant?.thinkingBudget ?? settings.thinkingBudget,
        );
    await messageGenerationService.initializeReasoningState(
      messageId: assistantMessage.id,
      enableReasoning: enableReasoning,
    );

    // Prepare API messages
    final prepared = await messageGenerationService
        .prepareApiMessagesWithInjections(
          messages: _messages,
          assistantMessageId: assistantMessage.id,
          versionSelections: _versionSelections,
          currentConversation: conversation,
          settings: settings,
          assistant: assistant,
          assistantId: assistantId,
          providerKey: effProviderKey,
          modelId: effModelId,
          enableNativeInputs: nativeInputsEnabled,
        );

    // Build user image paths
    final userImagePaths = messageGenerationService.buildUserImagePaths(
      input: input,
      lastUserImagePaths: prepared.lastUserImagePaths,
      settings: settings,
      nativePolicy: nativeInputsEnabled
          ? gatePolicy
          : NativeInputPolicy.disabled,
    );

    // Execute generation
    final ctx = messageGenerationService.buildGenerationContext(
      assistantMessage: assistantMessage,
      prepared: prepared,
      userImagePaths: userImagePaths,
      providerKey: effProviderKey,
      modelId: effModelId,
      assistant: assistant,
      settings: settings,
      supportsReasoning: supportsReasoning,
      enableReasoning: enableReasoning,
      generateTitleOnFinish: true,
    );

    if (aiTeam.enabled && aiTeam.hasProposers) {
      unawaited(_executeAiTeamGeneration(ctx, aiTeamConfig));
    } else {
      await _executeGeneration(ctx);
    }
    return ChatActionResult.success(assistantMessage);
  }

  // ============================================================================
  // Direct @profile delegation
  // ============================================================================

  Future<ChatActionResult> _startDelegatedSubagent({
    required ChatInputData input,
    required Conversation conversation,
    required SettingsProvider settings,
    required Assistant? assistant,
    required String? assistantId,
    required SubagentProfile profile,
    required String task,
    required String? sessionId,
    required String providerKey,
    required String modelId,
  }) async {
    final userMessage = await messageGenerationService.createUserMessage(
      conversationId: conversation.id,
      input: input,
      assistant: assistant,
    );
    _messages.add(userMessage);
    onMessagesChanged?.call();

    _setConversationLoading(conversation.id, true);
    final assistantMessage = await messageGenerationService
        .createAssistantPlaceholder(
          conversationId: conversation.id,
          modelId: modelId,
          providerKey: providerKey,
        );
    final startedAt = DateTime.now();
    await chatService.updateMessage(
      assistantMessage.id,
      processStartedAt: startedAt,
    );
    final startedMessage = assistantMessage.copyWith(
      processStartedAt: startedAt,
    );
    streamController.markStreamingStarted(startedMessage.id);
    _messages.add(startedMessage);
    onMessagesChanged?.call();

    _activeDelegatedSubagentIds.add(startedMessage.id);
    unawaited(
      _runDelegatedSubagent(
        conversation: conversation,
        settings: settings,
        assistant: assistant,
        assistantId: assistantId,
        assistantMessage: startedMessage,
        profile: profile,
        task: task,
        sessionId: sessionId,
        providerKey: providerKey,
        modelId: modelId,
        input: input,
      ),
    );
    return ChatActionResult.success(startedMessage);
  }

  Future<void> _runDelegatedSubagent({
    required Conversation conversation,
    required SettingsProvider settings,
    required Assistant? assistant,
    required String? assistantId,
    required ChatMessage assistantMessage,
    required SubagentProfile profile,
    required String task,
    required String? sessionId,
    required String providerKey,
    required String modelId,
    required ChatInputData input,
  }) async {
    final l10n = AppLocalizations.of(contextProvider);
    final failedText =
        l10n?.subagentDelegatedFailed ??
        'The subagent could not complete this task.';
    final messageId = assistantMessage.id;
    stream_ctrl.StreamingState? state;
    String? toolCallId;
    Map<String, dynamic>? toolArgs;
    var toolEventWritten = false;
    var cancelledExternally = false;

    try {
      if (_cancelledDelegatedSubagentIds.remove(messageId)) {
        cancelledExternally = true;
        return;
      }
      final prepared = await messageGenerationService
          .prepareApiMessagesWithInjections(
            messages: _messages,
            assistantMessageId: messageId,
            versionSelections: _versionSelections,
            currentConversation: conversation,
            settings: settings,
            assistant: assistant,
            assistantId: assistantId,
            providerKey: providerKey,
            modelId: modelId,
            enableNativeInputs: true,
          );
      // Delegated @profile runs never carry Responses hosted media; only the
      // subagent's own model planner-video path is allowed.
      for (final m in prepared.apiMessages) {
        m.remove('_native_media');
      }
      final launch = prepared.subagentLaunch;
      if (launch == null) {
        throw StateError('subagent launch context is unavailable');
      }
      NativeInputPolicy? delegatedPolicy;
      try {
        delegatedPolicy = resolveNativeInputPolicy(
          settings,
          providerKey,
          modelId,
        );
      } catch (_) {}
      final userImagePaths = messageGenerationService.buildUserImagePaths(
        input: input,
        lastUserImagePaths: prepared.lastUserImagePaths,
        settings: settings,
        nativePolicy: delegatedPolicy,
      );
      final ctx = messageGenerationService.buildGenerationContext(
        assistantMessage: assistantMessage,
        prepared: prepared,
        userImagePaths: userImagePaths,
        providerKey: providerKey,
        modelId: modelId,
        assistant: assistant,
        settings: settings,
        supportsReasoning: false,
        enableReasoning: false,
        generateTitleOnFinish: true,
      );
      final localState = stream_ctrl.StreamingState(ctx);
      state = localState;

      toolCallId = 'delegate_${DateTime.now().microsecondsSinceEpoch}';
      toolArgs = <String, dynamic>{
        'agent': profile.id,
        'task': task,
        if (sessionId != null && sessionId.trim().isNotEmpty)
          'session_id': sessionId.trim(),
      };
      final initialTrace = buildSubagentTraceJson(
        status: 'running',
        profileId: profile.id,
        trace: const <SubagentTraceStep>[],
        toolCalls: 0,
      );
      streamController.setToolParts(messageId, [
        ToolUIPart(
          id: toolCallId,
          toolName: delegateSubagentToolName,
          arguments: toolArgs,
          loading: true,
          subagentTrace: initialTrace,
        ),
      ]);
      streamController.streamingContentNotifier.notifyToolPartsUpdated(
        messageId,
      );
      await chatService.upsertToolEvent(
        messageId,
        id: toolCallId,
        name: delegateSubagentToolName,
        arguments: toolArgs,
        content: null,
        extras: <String, dynamic>{'subagentTrace': initialTrace},
      );
      toolEventWritten = true;
      if (_cancelledDelegatedSubagentIds.remove(messageId)) {
        cancelledExternally = true;
        await _finishDelegatedToolCard(
          messageId: messageId,
          toolCallId: toolCallId,
          resultJson: jsonEncode(<String, dynamic>{
            'type': 'tool_error',
            'error': 'subagent_cancelled',
            'message': 'The delegated helper was stopped.',
            'tool': delegateSubagentToolName,
          }),
          trace: buildSubagentTraceJson(
            status: 'stopped',
            profileId: profile.id,
            trace: const <SubagentTraceStep>[],
          ),
          interrupted: true,
        );
        return;
      }

      final result = await generationController.toolHandlerService
          .runDelegatedSubagent(
            settings: settings,
            assistant: assistant,
            args: toolArgs,
            launch: launch,
            conversationId: conversation.id,
            workspacePath: prepared.workspacePath,
            messageId: messageId,
            toolCallId: toolCallId,
            excludeLastUserMessage: true,
          );
      if (_cancelledDelegatedSubagentIds.remove(messageId)) {
        cancelledExternally = true;
        final cancelledOutcome = result.outcome;
        final cancelledTrace =
            cancelledOutcome?.toTraceJson() ??
            buildSubagentTraceJson(
              status: 'stopped',
              profileId: profile.id,
              trace: const <SubagentTraceStep>[],
            );
        cancelledTrace['status'] = 'stopped';
        final cancelledTokens = cancelledOutcome?.tokensUsed ?? 0;
        final String cancelledJson;
        if (cancelledOutcome != null && cancelledOutcome.cancelled) {
          cancelledJson = result.json;
        } else if (cancelledOutcome != null) {
          cancelledJson = jsonEncode(<String, dynamic>{
            'type': 'subagent_result',
            'status': 'stopped',
            'summary': '(the subagent was stopped)',
            'summary_source': 'none',
            'partial': false,
            'context_trimmed': cancelledOutcome.contextTrimmed,
            'steps': cancelledOutcome.steps,
            'tool_calls': cancelledOutcome.toolCallCount,
            'tokens': cancelledTokens,
            if (cancelledOutcome.sessionId != null &&
                cancelledOutcome.sessionId!.isNotEmpty)
              'session_id': cancelledOutcome.sessionId,
            if (cancelledOutcome.profileId != null &&
                cancelledOutcome.profileId!.isNotEmpty)
              'profile': cancelledOutcome.profileId,
            'untrusted': true,
          });
        } else {
          cancelledJson = jsonEncode(<String, dynamic>{
            'type': 'tool_error',
            'error': 'subagent_cancelled',
            'message': 'The delegated helper was stopped.',
            'tool': delegateSubagentToolName,
          });
        }
        await chatService.upsertToolEvent(
          messageId,
          id: toolCallId,
          name: delegateSubagentToolName,
          arguments: toolArgs,
          content: cancelledJson,
          extras: <String, dynamic>{
            'subagentTrace': cancelledTrace,
            if (cancelledOutcome != null) 'subagentTokens': cancelledTokens,
          },
        );
        await _finishDelegatedToolCard(
          messageId: messageId,
          toolCallId: toolCallId,
          resultJson: cancelledJson,
          trace: cancelledTrace,
          interrupted: true,
          imagePath: result.screenshotPath,
        );
        return;
      }

      final outcome = result.outcome;
      final trace =
          outcome?.toTraceJson() ??
          buildSubagentTraceJson(
            status: 'error',
            profileId: profile.id,
            trace: const <SubagentTraceStep>[],
          );
      final summary = (outcome?.summary ?? '').trim();
      final finalText = summary.isNotEmpty
          ? summary
          : (outcome != null && outcome.error == null
                ? (l10n?.subagentDelegatedEmpty ?? failedText)
                : failedText);
      final tokens = outcome?.tokensUsed ?? 0;
      await chatService.upsertToolEvent(
        messageId,
        id: toolCallId,
        name: delegateSubagentToolName,
        arguments: toolArgs,
        content: result.json,
        extras: <String, dynamic>{
          'subagentTrace': trace,
          if (outcome != null) 'subagentTokens': tokens,
          // UI-only preview on the delegated card (same preserved key the
          // normal tool cards render); never enters the model context.
          if ((result.screenshotPath ?? '').trim().isNotEmpty)
            'imagePath': result.screenshotPath,
        },
      );
      await _finishDelegatedToolCard(
        messageId: messageId,
        toolCallId: toolCallId,
        resultJson: result.json,
        trace: trace,
        interrupted: outcome?.error != null,
        imagePath: result.screenshotPath,
      );

      streamController.streamingContentNotifier.updateContent(
        messageId,
        finalText,
        tokens,
      );
      localState.fullContentRaw = finalText;
      localState.totalTokens = tokens;
      await _finishStreaming(localState);
    } catch (e, st) {
      FlutterLogger.log('delegated subagent failed: $e\n$st', tag: 'subagent');
      if (toolEventWritten && toolCallId != null && toolArgs != null) {
        final errorJson = jsonEncode(<String, dynamic>{
          'type': 'tool_error',
          'error': 'delegated_subagent_failed',
          'message': e.toString(),
          'tool': delegateSubagentToolName,
        });
        try {
          await chatService.upsertToolEvent(
            messageId,
            id: toolCallId,
            name: delegateSubagentToolName,
            arguments: toolArgs,
            content: errorJson,
            extras: <String, dynamic>{
              'subagentTrace': buildSubagentTraceJson(
                status: 'error',
                profileId: profile.id,
                trace: const <SubagentTraceStep>[],
              ),
            },
          );
        } catch (_) {}
        await _finishDelegatedToolCard(
          messageId: messageId,
          toolCallId: toolCallId,
          resultJson: errorJson,
          trace: buildSubagentTraceJson(
            status: 'error',
            profileId: profile.id,
            trace: const <SubagentTraceStep>[],
          ),
          interrupted: true,
        );
      }
      if (_cancelledDelegatedSubagentIds.remove(messageId)) {
        cancelledExternally = true;
        return;
      }
      if (state != null) {
        state.fullContentRaw = failedText;
        state.totalTokens = 0;
        await _finishStreaming(state);
      } else {
        await chatService.updateMessage(
          messageId,
          content: failedText,
          isStreaming: false,
        );
        streamController.markStreamingEnded(messageId);
        streamController.cleanupTimers(messageId);
        _setConversationLoading(conversation.id, false);
        final idx = _messages.indexWhere((m) => m.id == messageId);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(
            content: failedText,
            isStreaming: false,
          );
          onMessagesChanged?.call();
        }
      }
    } finally {
      _activeDelegatedSubagentIds.remove(messageId);
      if (_cancelledDelegatedSubagentIds.remove(messageId)) {
        cancelledExternally = true;
      }
      final finishedAt = DateTime.now();
      try {
        await chatService.updateMessage(
          messageId,
          processFinishedAt: finishedAt,
        );
      } catch (_) {}
      final idx = _messages.indexWhere((m) => m.id == messageId);
      if (idx != -1) {
        _messages[idx] = _messages[idx].copyWith(processFinishedAt: finishedAt);
        onMessagesChanged?.call();
      }
      if (!cancelledExternally) notifyTurnEnded(conversation.id);
      onStreamFinished?.call();
    }
  }

  Future<void> _finishDelegatedToolCard({
    required String messageId,
    required String toolCallId,
    required String resultJson,
    required Map<String, dynamic> trace,
    required bool interrupted,
    String? imagePath,
  }) async {
    final parts = List<ToolUIPart>.of(
      streamController.getToolParts(messageId) ?? const <ToolUIPart>[],
    );
    final idx = parts.indexWhere((p) => p.id == toolCallId);
    if (idx != -1) {
      parts[idx] = parts[idx].copyWith(
        content: resultJson,
        loading: false,
        contentLoaded: true,
        status: interrupted ? kPartStatusInterrupted : kPartStatusCompleted,
        subagentTrace: trace,
        imagePath: imagePath,
      );
      streamController.setToolParts(messageId, parts);
      streamController.streamingContentNotifier.notifyToolPartsUpdated(
        messageId,
      );
    }
  }

  // ============================================================================
  // P1-3 ask_user Resume (kelivo `ask_user_input_v0` semantics)
  // ============================================================================

  /// Resume generation after the user answers (or skips) an `ask_user`
  /// decision card. The pending tool event (call + arguments persisted,
  /// content only carrying the pending marker) is the natural checkpoint:
  /// resume = upsert the answer JSON as the event content, then start a new
  /// assistant message whose context replays the answered tool result.
  ///
  /// Returns the new assistant message, or null when the event is missing,
  /// already answered, or the conversation/model is unavailable.
  Future<ChatMessage?> resumeAfterAskUserAnswer(
    String conversationId,
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> answerPayload,
  ) async {
    final conv = _currentConversation;
    if (conv == null || conv.id != conversationId) return null;
    if (_loadingConversationIds.contains(conversationId)) return null;
    // Turn queue (F2/R13): suppress dispatch for the resume transition.
    _beginInternalTransition(conversationId);
    try {
      return await _resumeAfterAskUserAnswerUnlocked(
        conv,
        conversationId,
        assistantMessageId,
        toolCallId,
        answerPayload,
      );
    } finally {
      _endInternalTransition(conversationId);
    }
  }

  Future<ChatMessage?> _resumeAfterAskUserAnswerUnlocked(
    Conversation conv,
    String conversationId,
    String assistantMessageId,
    String toolCallId,
    Map<String, dynamic> answerPayload,
  ) async {
    // The timeline preloads summaries only; this resume path reads the full
    // events (questions/answers), so load them first.
    await chatService.ensureToolEventsLoaded([assistantMessageId]);
    final settings = contextProvider.read<SettingsProvider>();
    final assistantProvider = contextProvider.read<AssistantProvider>();
    final assistant = conv.assistantId == null
        ? assistantProvider.currentAssistant
        : assistantProvider.getById(conv.assistantId!);
    final modelConfig = messageGenerationService.getModelConfig(
      settings,
      assistant,
    );
    if (modelConfig.providerKey == null || modelConfig.modelId == null) {
      return null;
    }

    // 1. Persist the answer as the tool event content (checkpoint complete).
    //    Preserve the original arguments (the questions) from the event.
    final answerJson = jsonEncode(answerPayload);
    Map<String, dynamic> originalArgs = const <String, dynamic>{};
    try {
      for (final e in chatService.getToolEvents(assistantMessageId)) {
        if ((e['id']?.toString() ?? '') == toolCallId) {
          final a = e['arguments'];
          if (a is Map) {
            originalArgs = a.map((k, v) => MapEntry(k.toString(), v));
          }
          break;
        }
      }
    } catch (_) {}
    try {
      await chatService.upsertToolEvent(
        assistantMessageId,
        id: toolCallId,
        name: askUserToolName,
        arguments: originalArgs,
        content: answerJson,
      );
    } catch (_) {
      return null;
    }

    // 2. Refresh the in-memory tool part so the card flips to Answered.
    final parts = List<ToolUIPart>.of(
      streamController.toolParts[assistantMessageId] ?? const [],
    );
    final pIdx = parts.indexWhere((p) => p.id == toolCallId);
    if (pIdx >= 0) {
      parts[pIdx] = ToolUIPart(
        id: parts[pIdx].id,
        toolName: parts[pIdx].toolName,
        arguments: parts[pIdx].arguments,
        content: answerJson,
        loading: false,
        contentLoaded: true,
        status: kPartStatusCompleted,
        searchProvider: parts[pIdx].searchProvider,
        searchFallbackFrom: parts[pIdx].searchFallbackFrom,
        webFetchSource: parts[pIdx].webFetchSource,
        diffAdded: parts[pIdx].diffAdded,
        diffRemoved: parts[pIdx].diffRemoved,
        diffText: parts[pIdx].diffText,
        imagePath: parts[pIdx].imagePath,
      );
      streamController.toolParts[assistantMessageId] = parts;
      streamController.streamingContentNotifier.notifyToolPartsUpdated(
        assistantMessageId,
      );
    }

    // 3. Continue with a new assistant message (kelivo semantics: the
    // answered tool result replays into the next turn's context).
    final assistantMessage = await messageGenerationService
        .createAssistantPlaceholder(
          conversationId: conversationId,
          modelId: modelConfig.modelId!,
          providerKey: modelConfig.providerKey!,
        );
    streamController.markStreamingStarted(assistantMessage.id);
    _messages.add(assistantMessage);
    onMessagesChanged?.call();
    _setConversationLoading(conversationId, true);

    final supportsReasoning = _isReasoningModel(
      modelConfig.providerKey!,
      modelConfig.modelId!,
    );
    final enableReasoning =
        supportsReasoning &&
        _isReasoningEnabled(
          assistant?.thinkingBudget ?? settings.thinkingBudget,
        );
    await messageGenerationService.initializeReasoningState(
      messageId: assistantMessage.id,
      enableReasoning: enableReasoning,
    );

    final prepared = await messageGenerationService
        .prepareApiMessagesWithInjections(
          messages: _messages,
          assistantMessageId: assistantMessage.id,
          versionSelections: _versionSelections,
          currentConversation: conv,
          settings: settings,
          assistant: assistant,
          assistantId: assistant?.id,
          providerKey: modelConfig.providerKey!,
          modelId: modelConfig.modelId!,
        );

    NativeInputPolicy? continuationPolicy;
    try {
      continuationPolicy = resolveNativeInputPolicy(
        settings,
        modelConfig.providerKey!,
        modelConfig.modelId!,
      );
    } catch (_) {}
    final userImagePaths = messageGenerationService.buildUserImagePaths(
      input: null,
      lastUserImagePaths: prepared.lastUserImagePaths,
      settings: settings,
      nativePolicy: continuationPolicy,
    );

    final ctx = messageGenerationService.buildGenerationContext(
      assistantMessage: assistantMessage,
      prepared: prepared,
      userImagePaths: userImagePaths,
      providerKey: modelConfig.providerKey!,
      modelId: modelConfig.modelId!,
      assistant: assistant,
      settings: settings,
      supportsReasoning: supportsReasoning,
      enableReasoning: enableReasoning,
      generateTitleOnFinish: true,
    );

    await _executeGeneration(ctx);
    return assistantMessage;
  }

  // ============================================================================
  // P1-1 Approval Resume (ADR-A5: approval = loop pause, not blocking)
  // ==========================================================================

  /// Resolve an approval decision and continue the run.
  ///
  /// One-shot (2026-11-10): only a still-pending event can be resolved, and a
  /// per-call in-flight lock prevents a second tap from re-executing the tool
  /// while it runs.
  ///
  /// [approve] = execute the pending call once and feed its real result to
  /// the model; deny = feed the structured denial JSON (ask_user answers are
  /// dispatched to [resumeAfterAskUserAnswer] before reaching here).
  Future<ChatMessage?> resolveApproval(
    String conversationId,
    String assistantMessageId,
    String toolCallId, {
    required bool approve,
  }) async {
    final conv = _currentConversation;
    if (conv == null || conv.id != conversationId) return null;

    // P1-1 (2026-11-10): one decision per pending call. A shell command may
    // run for minutes; without this lock a second tap re-executes it and
    // starts a competing continuation (Windows report).
    final decisionKey = '$assistantMessageId::$toolCallId';
    if (!_approvalResolutionsInFlight.add(decisionKey)) {
      // A second tap while the decision is in flight: keep the card's
      // executing state visible (it can be lost across a rebuild) and drop
      // the duplicate before it can execute the tool again.
      if (approve) {
        _setApprovalExecuting(assistantMessageId, toolCallId, true);
      }
      return null;
    }

    // Turn queue (F2/R13): the approval-resume window is an internal
    // transition; auto-dispatch must not interleave with it.
    _beginInternalTransition(conversationId);
    try {
      return await _resolveApprovalUnlocked(
        conversationId,
        assistantMessageId,
        toolCallId,
        approve: approve,
      );
    } catch (error) {
      FlutterLogger.log(
        'Approval decision failed for $toolCallId: $error',
        tag: 'approval',
      );
      _notifyApprovalProblem(
        _l10n?.approvalResolveUnavailable ??
            'The approval request is no longer available.',
      );
      return null;
    } finally {
      if (approve) {
        _setApprovalExecuting(assistantMessageId, toolCallId, false);
      }
      _approvalResolutionsInFlight.remove(decisionKey);
      _endInternalTransition(conversationId);
    }
  }

  /// The decision body: validates the pending event, executes (or denies) the
  /// call exactly once, persists the outcome and resumes generation.
  Future<ChatMessage?> _resolveApprovalUnlocked(
    String conversationId,
    String assistantMessageId,
    String toolCallId, {
    required bool approve,
  }) async {
    final conv = _currentConversation;
    if (conv == null || conv.id != conversationId) return null;
    // The pending card can render a moment before the paused run writes its
    // terminal and clears the loading flag. Waiting briefly lets the first
    // tap land instead of being dropped silently.
    if (_loadingConversationIds.contains(conversationId) &&
        !await _awaitConversationIdle(conversationId)) {
      _notifyApprovalProblem(
        _l10n?.approvalResolveBusy ??
            'A reply is still being generated. Try again in a moment.',
      );
      return null;
    }

    // The timeline preloads summaries only; approval needs the full event.
    await chatService.ensureToolEventsLoaded([assistantMessageId]);

    // Locate the pending event. A no-id part cannot address one specific
    // event, so it goes straight to the unique-pending fallback below.
    final events = chatService.getToolEvents(assistantMessageId);
    Map<String, dynamic>? event;
    if (toolCallId.trim().isNotEmpty) {
      for (final e in events) {
        if ((e['id']?.toString() ?? '') == toolCallId) {
          event = e;
          break;
        }
      }
    }
    if (event != null && !isApprovalPendingEvent(event)) {
      _notifyApprovalProblem(
        _l10n?.approvalAlreadyResolved ?? 'This approval has already been handled. Ask the model to run the step again if needed.',
      );
      return null;
    }
    if (event == null) {
      final part = _toolPart(assistantMessageId, toolCallId);
      event = findApprovalDecisionEvent(
        events,
        toolCallId: toolCallId,
        toolName: part?.toolName,
        arguments: part?.arguments,
      );
    }
    if (event == null) {
      _notifyApprovalProblem(
        _l10n?.approvalResolveUnavailable ?? 'The approval request could not be found. Ask the model to run the step again.',
      );
      return null;
    }
    // The persisted id can differ from the UI part id when a provider omitted
    // or rewrote it; every write must target the event we actually found.
    final eventId = (event['id'] ?? '').toString().trim();
    final name = (event['name'] ?? '').toString();
    final argsRaw = event['arguments'];
    final args = argsRaw is Map
        ? argsRaw.map((k, v) => MapEntry(k.toString(), v))
        : <String, dynamic>{};

    // P1-1 timeout (CLI v4 §三.3): a Pending card older than the approval
    // window resolves to the approval_timeout JSON — the tool is NOT
    // executed even on a late approve; the model must ask again.
    final pendingPayload = parseApprovalContent(event['content']?.toString());
    final timeoutWindow = name == ShellRunService.toolName
        ? shellApprovalPendingTimeout
        : null;
    if (isApprovalTimedOut(
      pendingPayload?['requested_at'],
      timeout: timeoutWindow,
    )) {
      final timeoutJson = buildApprovalTimeoutContent(toolName: name);
      _notifyApprovalProblem(
        _l10n?.approvalTimedOutNotice ??
            'This approval timed out, so the tool was not executed.',
      );
      final updated = await chatService.setToolEventApprovalState(
        assistantMessageId,
        id: eventId,
        approvalState: approvalStateDenied,
        content: timeoutJson,
      );
      if (!updated) {
        _notifyApprovalProblem(
          _l10n?.approvalResolveUnavailable ??
              'The approval request is no longer available.',
        );
        return null;
      }
      _refreshToolPart(
        assistantMessageId,
        toolCallId,
        content: timeoutJson,
        status: kPartStatusDenied,
      );
      return _continueAfterApproval(
        conv: conv,
        answeredAssistantMessageId: assistantMessageId,
      );
    }

    // Feedback before the (possibly multi-minute) execution: hide the
    // buttons and show progress. Only a confirmed pending event gets here,
    // so a stale card can never flash "approved — running".
    if (approve) {
      _setApprovalExecuting(assistantMessageId, toolCallId, true);
    }

    // Deny: record the denial and continue with the denial JSON as the
    // tool result (the model can adjust course instead of blindly retrying).
    if (!approve) {
      final denialJson = buildApprovalDeniedContent(toolName: name);
      final updated = await chatService.setToolEventApprovalState(
        assistantMessageId,
        id: eventId,
        approvalState: approvalStateDenied,
        content: denialJson,
      );
      if (!updated) {
        _notifyApprovalProblem(
          _l10n?.approvalResolveUnavailable ??
              'The approval request is no longer available.',
        );
        return null;
      }
      _refreshToolPart(
        assistantMessageId,
        toolCallId,
        content: denialJson,
        status: kPartStatusDenied,
      );
      return _continueAfterApproval(
        conv: conv,
        answeredAssistantMessageId: assistantMessageId,
      );
    }

    // Approve: execute the tool once (the checkpoint was the pending event;
    // the side effect happens exactly here), then persist the real result.
    // When the pending payload carries an out-of-workspace path, hand it to
    // the handler so the call skips re-classification and the executor runs
    // against the concrete path the user approved (ADR-A8).
    final outsideWorkspace = pendingPayload?['outside_workspace'] == true;
    final approvedPath = pendingPayload?['resolved_path']?.toString();
    final handler = generationController.buildToolCallHandler(
      contextProvider.read<SettingsProvider>(),
      _assistantForConversation(conv),
      conversationId: conversationId,
      messageId: assistantMessageId,
      workspacePath: await _workspacePathFor(conv),
      approvedResolvedPath:
          (outsideWorkspace && (approvedPath ?? '').isNotEmpty)
          ? approvedPath
          : null,
      approvedShellCommand: name == ShellRunService.toolName
          ? (args['command'] ?? '').toString()
          : null,
    );
    String result;
    try {
      result =
          await handler?.call(name, args, toolCallId: eventId) ??
          jsonEncode(<String, dynamic>{
            'type': 'tool_error',
            'error': 'execution_error',
            'message': 'Tool handler unavailable.',
            'tool': name,
          });
    } catch (e) {
      result = jsonEncode(<String, dynamic>{
        'type': 'tool_error',
        'error': 'execution_error',
        'message': e.toString(),
        'tool': name,
      });
    }
    final updated = await chatService.setToolEventApprovalState(
      assistantMessageId,
      id: eventId,
      approvalState: approvalStateApproved,
      content: result,
    );
    if (!updated) {
      _notifyApprovalProblem(
        _l10n?.approvalResolveUnavailable ??
            'The approval request is no longer available.',
      );
      return null;
    }
    _refreshToolPart(assistantMessageId, toolCallId, content: result);
    return _continueAfterApproval(
      conv: conv,
      answeredAssistantMessageId: assistantMessageId,
    );
  }

  /// Shared continuation after an approval decision: create a new assistant
  /// message whose context replays the resolved tool event (same mechanism
  /// as the P1-3 ask_user resume).
  Future<ChatMessage?> _continueAfterApproval({
    required Conversation conv,
    required String answeredAssistantMessageId,
  }) async {
    final settings = contextProvider.read<SettingsProvider>();
    final assistant = _assistantForConversation(conv);
    final modelConfig = messageGenerationService.getModelConfig(
      settings,
      assistant,
    );
    if (modelConfig.providerKey == null || modelConfig.modelId == null) {
      return null;
    }
    final assistantMessage = await messageGenerationService
        .createAssistantPlaceholder(
          conversationId: conv.id,
          modelId: modelConfig.modelId!,
          providerKey: modelConfig.providerKey!,
        );
    streamController.markStreamingStarted(assistantMessage.id);
    _messages.add(assistantMessage);
    onMessagesChanged?.call();
    _setConversationLoading(conv.id, true);

    final supportsReasoning = _isReasoningModel(
      modelConfig.providerKey!,
      modelConfig.modelId!,
    );
    final enableReasoning =
        supportsReasoning &&
        _isReasoningEnabled(
          assistant?.thinkingBudget ?? settings.thinkingBudget,
        );
    await messageGenerationService.initializeReasoningState(
      messageId: assistantMessage.id,
      enableReasoning: enableReasoning,
    );

    final prepared = await messageGenerationService
        .prepareApiMessagesWithInjections(
          messages: _messages,
          assistantMessageId: assistantMessage.id,
          versionSelections: _versionSelections,
          currentConversation: conv,
          settings: settings,
          assistant: assistant,
          assistantId: assistant?.id,
          providerKey: modelConfig.providerKey!,
          modelId: modelConfig.modelId!,
        );

    NativeInputPolicy? continuationPolicy;
    try {
      continuationPolicy = resolveNativeInputPolicy(
        settings,
        modelConfig.providerKey!,
        modelConfig.modelId!,
      );
    } catch (_) {}
    final userImagePaths = messageGenerationService.buildUserImagePaths(
      input: null,
      lastUserImagePaths: prepared.lastUserImagePaths,
      settings: settings,
      nativePolicy: continuationPolicy,
    );

    final ctx = messageGenerationService.buildGenerationContext(
      assistantMessage: assistantMessage,
      prepared: prepared,
      userImagePaths: userImagePaths,
      providerKey: modelConfig.providerKey!,
      modelId: modelConfig.modelId!,
      assistant: assistant,
      settings: settings,
      supportsReasoning: supportsReasoning,
      enableReasoning: enableReasoning,
      generateTitleOnFinish: true,
    );

    await _executeGeneration(ctx);
    return assistantMessage;
  }

  void _refreshToolPart(
    String messageId,
    String toolCallId, {
    required String content,
    String status = kPartStatusCompleted,
  }) {
    final parts = List<ToolUIPart>.of(
      streamController.toolParts[messageId] ?? const [],
    );
    final idx = parts.indexWhere((p) => p.id == toolCallId);
    if (idx < 0) return;
    parts[idx] = parts[idx].copyWith(
      content: content,
      contentLength: content.length,
      loading: false,
      contentLoaded: true,
      status: status,
      approvalExecuting: false,
    );
    streamController.toolParts[messageId] = parts;
    streamController.streamingContentNotifier.notifyToolPartsUpdated(messageId);
  }

  /// Localized copy for approval failures; null outside a localized tree
  /// (test doubles / early startup).
  AppLocalizations? get _l10n => AppLocalizations.of(contextProvider);

  /// Surface a failed decision instead of the historical silent no-op.
  void _notifyApprovalProblem(String message) {
    if (message.trim().isEmpty) return;
    // Feedback is best-effort: an unmounted/early context must never turn a
    // failed decision into an exception.
    try {
      showAppSnackBar(
        contextProvider,
        message: message,
        type: NotificationType.warning,
      );
    } catch (_) {}
  }

  /// Wait briefly for the paused run's terminal to clear [conversationId]'s
  /// loading flag. Returns false when another generation is still active.
  Future<bool> _awaitConversationIdle(String conversationId) async {
    for (var attempt = 0; attempt < 20; attempt++) {
      if (!_loadingConversationIds.contains(conversationId)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    return !_loadingConversationIds.contains(conversationId);
  }

  ToolUIPart? _toolPart(String messageId, String toolCallId) {
    final parts = streamController.toolParts[messageId];
    if (parts == null) return null;
    for (final part in parts) {
      if (part.id == toolCallId) return part;
    }
    return null;
  }

  /// Show/hide the card's "approved — running" state without touching the
  /// persisted event (the result write owns the real lifecycle).
  void _setApprovalExecuting(
    String messageId,
    String toolCallId,
    bool executing,
  ) {
    final parts = List<ToolUIPart>.of(
      streamController.toolParts[messageId] ?? const [],
    );
    final idx = parts.indexWhere((p) => p.id == toolCallId);
    if (idx < 0 || parts[idx].approvalExecuting == executing) return;
    parts[idx] = parts[idx].copyWith(approvalExecuting: executing);
    streamController.toolParts[messageId] = parts;
    streamController.streamingContentNotifier.notifyToolPartsUpdated(messageId);
    // The paused message is not streaming, so the streaming notifier alone
    // does not repaint its cards; a full list rebuild makes the executing
    // state visible immediately.
    onMessagesChanged?.call();
  }

  Assistant? _assistantForConversation(Conversation conv) {
    final assistantProvider = contextProvider.read<AssistantProvider>();
    return conv.assistantId == null
        ? assistantProvider.currentAssistant
        : assistantProvider.getById(conv.assistantId!);
  }

  Future<String?> _workspacePathFor(Conversation conv) async {
    try {
      final settings = contextProvider.read<SettingsProvider>();
      final assistant = _assistantForConversation(conv);
      final resolved = await WorkspaceResolver.resolve(
        conversation: conv,
        project: assistant,
        conversationConfig: chatService.getConversationWorkspaceConfig(conv.id),
        defaultConfig: settings.defaultWorkspaceConfig,
      );
      return resolved.enabled ? resolved.path : null;
    } catch (_) {
      return null;
    }
  }

  // ============================================================================
  // Regenerate Message
  // ============================================================================

  /// Project the raw message list into the regeneration context.
  ///
  /// Keeps `[0, lastKeep]` verbatim, then adds every message of
  /// [targetGroupId]'s version group (the assistant versions, so version
  /// collapsing downstream can pick the new placeholder).
  ///
  /// Phase-1 fix (2026-09-11): [versionSelections] must be passed so each
  /// version group projects to its *selected* version. Collapsing to the
  /// newest version per group was correct when a regeneration only ever
  /// appended fresh versions, but edit-and-resend creates the new user
  /// version BEFORE calling this — a newest-wins projection resurrects the
  /// pre-edit user text (and any follow-up messages of that stale branch),
  /// so the model regenerated an answer to the OLD question. The call site
  /// sets the selection to the new version (in-memory + Hive) before this
  /// projection is assembled, so selected == newest-in-list here; groups
  /// with no entry fall back to the newest version (unchanged legacy
  /// behavior).
  @visibleForTesting
  static List<ChatMessage> projectMessagesForRegenerationContext({
    required List<ChatMessage> messages,
    required int lastKeep,
    required String? targetGroupId,
    Map<String, int> versionSelections = const <String, int>{},
  }) {
    if (lastKeep < 0) return [...messages];
    // Group [0, lastKeep] by groupId, preserving order (a group is
    // contiguous in practice; the whole list — placeholder included — is
    // then projected with the same collapse, so the [targetGroupId] slice
    // and the appended placeholder can never desync).
    final groupOrder = <String>[];
    final groupIndex = <String, int>{};
    for (int i = 0; i <= lastKeep && i < messages.length; i++) {
      final g = (messages[i].groupId ?? messages[i].id);
      if (!groupIndex.containsKey(g)) {
        groupIndex[g] = groupOrder.length;
        groupOrder.add(g);
      }
    }
    if (targetGroupId != null && !groupIndex.containsKey(targetGroupId)) {
      groupIndex[targetGroupId] = groupOrder.length;
      groupOrder.add(targetGroupId);
    }

    final groups = <String, List<ChatMessage>>{};
    for (final m in messages) {
      final g = (m.groupId ?? m.id);
      if (!groupIndex.containsKey(g)) continue;
      groups.putIfAbsent(g, () => <ChatMessage>[]).add(m);
    }

    // Collapse each kept group to its selected version (newest when no
    // selection is recorded), keeping original order.
    ChatMessage pick(List<ChatMessage> vers) {
      vers.sort((a, b) => a.version.compareTo(b.version));
      final gid = (vers.first.groupId ?? vers.first.id);
      final sel = versionSelections[gid];
      if (sel != null && sel >= 0 && sel < vers.length) return vers[sel];
      return vers.last;
    }

    final projected = <ChatMessage>[];
    for (final g in groupOrder) {
      final vers = groups[g];
      if (vers == null || vers.isEmpty) continue;
      projected.add(pick(vers));
    }

    return projected;
  }

  @visibleForTesting
  static List<ChatMessage> buildRegenerationMessages({
    required List<ChatMessage> messages,
    required int lastKeep,
    required String? targetGroupId,
    required ChatMessage assistantPlaceholder,
    Map<String, int> versionSelections = const <String, int>{},
  }) {
    return <ChatMessage>[
      ...projectMessagesForRegenerationContext(
        messages: messages,
        lastKeep: lastKeep,
        targetGroupId: targetGroupId,
        versionSelections: versionSelections,
      ),
      assistantPlaceholder,
    ];
  }

  /// Regenerate response at a specific message.
  ///
  /// Returns [ChatActionResult] with success status and the new assistant message.
  /// UI is responsible for:
  /// - Adding new assistant placeholder
  /// - Showing snackbars on errors
  /// - Haptic feedback
  Future<ChatActionResult> regenerateAtMessage({
    required ChatMessage message,
    required Conversation conversation,
    bool assistantAsNewReply = false,
  }) async {
    // Turn queue (F2/R13): suppress dispatch for the whole transition so the
    // regenerate gap (loading false → true) can never be interleaved.
    _beginInternalTransition(conversation.id);
    try {
      return await _regenerateAtMessageUnlocked(
        message: message,
        conversation: conversation,
        assistantAsNewReply: assistantAsNewReply,
      );
    } finally {
      _endInternalTransition(conversation.id);
    }
  }

  Future<ChatActionResult> _regenerateAtMessageUnlocked({
    required ChatMessage message,
    required Conversation conversation,
    bool assistantAsNewReply = false,
  }) async {
    await cancelStreaming(conversation);

    final idx = _messages.indexWhere((m) => m.id == message.id);
    if (idx < 0) {
      return ChatActionResult.error('message_not_found');
    }

    // Calculate versioning using service
    final versioning = messageGenerationService.calculateRegenerationVersioning(
      message: message,
      messages: _messages,
      assistantAsNewReply: assistantAsNewReply,
    );
    if (versioning.lastKeep < 0) {
      return ChatActionResult.error('invalid_versioning');
    }

    // Get model config
    final settings = contextProvider.read<SettingsProvider>();
    final assistantProvider = contextProvider.read<AssistantProvider>();
    final assistant = conversation.assistantId == null
        ? assistantProvider.currentAssistant
        : assistantProvider.getById(conversation.assistantId!);
    final assistantId = assistant?.id;
    final modelConfig = messageGenerationService.getModelConfig(
      settings,
      assistant,
    );

    if (modelConfig.providerKey == null || modelConfig.modelId == null) {
      return ChatActionResult.noModel();
    }
    final providerKey = modelConfig.providerKey!;
    final modelId = modelConfig.modelId!;

    // AI Team: if enabled and aggregator specified, override model (K2 fix, R6)
    final aiTeam = contextProvider.read<AiTeamProvider>();
    final aiTeamConfig = aiTeam.config;
    String effProviderKey = providerKey;
    String effModelId = modelId;
    if (aiTeam.enabled && aiTeamConfig.aggregator != null) {
      effProviderKey = aiTeamConfig.aggregator!.providerKey;
      effModelId = aiTeamConfig.aggregator!.modelId;
    }
    final nativeInputsEnabled = nativeInputsEnabledForAiTeam(
      aiTeamEnabled: aiTeam.enabled,
      hasProposers: aiTeam.hasProposers,
    );

    // Regenerate gate: unsupported video is warned + omitted (never faked as
    // `[video: name]`); an inline media budget overflow blocks before any
    // placeholder is created so no request is sent.
    NativeInputPolicy? regenPolicy;
    try {
      final gateInfo = ChatApiService.effectiveModelInfo(
        settings.getProviderConfig(effProviderKey),
        effModelId,
      );
      final nativePolicy = resolveNativeInputPolicy(
        settings,
        effProviderKey,
        effModelId,
      );
      regenPolicy = nativePolicy;
      ChatMessage? targetUser;
      for (var j = idx - 1; j >= 0; j--) {
        if (_messages[j].role == 'user') {
          targetUser = _messages[j];
          break;
        }
      }
      if (targetUser != null) {
        final parsedInput = messageGenerationService.messageBuilderService
            .parseInputFromRaw(targetUser.content);
        final hasVideo = parsedInput.documents.any(
          (d) => attachmentKindFor(d.mime, d.fileName) == AttachmentKind.video,
        );
        if (hasVideo) {
          final unsupportedVideo = AttachmentModalityGate.unsupportedVideo(
            parsedInput.documents,
            gateInfo,
            nativeVideoEnabled: nativePolicy.nativeVideo && nativeInputsEnabled,
          );
          if (unsupportedVideo.isNotEmpty) {
            final l10n = AppLocalizations.of(contextProvider);
            if (l10n != null) {
              showAppSnackBar(
                contextProvider,
                message: l10n.unsupportedVideoInputBlocked,
                type: NotificationType.warning,
              );
            }
          } else {
            final mediaError = await _inlineMediaBudgetError(
              parsedInput,
              nativePolicy,
              nativeInputsEnabled,
            );
            if (mediaError != null) {
              return ChatActionResult.error(mediaError);
            }
          }
        }
      }
    } catch (_) {}

    // Create assistant message placeholder (new version)
    final assistantMessage = await messageGenerationService
        .createAssistantPlaceholder(
          conversationId: conversation.id,
          modelId: effModelId,
          providerKey: effProviderKey,
          groupId: versioning.targetGroupId,
          version: versioning.nextVersion,
        );

    final regenerationMessages = ChatActions.buildRegenerationMessages(
      messages: _messages,
      lastKeep: versioning.lastKeep,
      targetGroupId: versioning.targetGroupId,
      assistantPlaceholder: assistantMessage,
      // Phase-1 fix: project version groups to the SELECTED version so the
      // edit-and-resend context carries the edited text (the selection was
      // just set to the new version below) instead of the pre-edit version.
      versionSelections: _versionSelections,
    );

    // Pre-create streaming notifier BEFORE adding message to list
    // so that MessageListView can detect it's streaming on first render
    streamController.markStreamingStarted(assistantMessage.id);

    // Persist version selection
    final gid = assistantMessage.groupId ?? assistantMessage.id;
    _versionSelections[gid] = assistantMessage.version;
    await chatService.setSelectedVersion(
      conversation.id,
      gid,
      assistantMessage.version,
    );

    _messages.add(assistantMessage);
    onMessagesChanged?.call();

    _setConversationLoading(conversation.id, true);

    // Initialize reasoning
    final supportsReasoning = _isReasoningModel(effProviderKey, effModelId);
    final enableReasoning =
        supportsReasoning &&
        _isReasoningEnabled(
          assistant?.thinkingBudget ?? settings.thinkingBudget,
        );
    await messageGenerationService.initializeReasoningState(
      messageId: assistantMessage.id,
      enableReasoning: enableReasoning,
    );

    // Prepare API messages
    final prepared = await messageGenerationService
        .prepareApiMessagesWithInjections(
          messages: regenerationMessages,
          assistantMessageId: assistantMessage.id,

          versionSelections: _versionSelections,
          currentConversation: conversation,
          settings: settings,
          assistant: assistant,
          assistantId: assistantId,
          providerKey: effProviderKey,
          modelId: effModelId,
          enableNativeInputs: nativeInputsEnabled,
        );

    // Build user image paths
    final userImagePaths = messageGenerationService.buildUserImagePaths(
      input: null,
      lastUserImagePaths: prepared.lastUserImagePaths,
      settings: settings,
      nativePolicy: nativeInputsEnabled
          ? regenPolicy
          : NativeInputPolicy.disabled,
    );

    // Execute generation
    final ctx = messageGenerationService.buildGenerationContext(
      assistantMessage: assistantMessage,
      prepared: prepared,
      userImagePaths: userImagePaths,
      providerKey: effProviderKey,
      modelId: effModelId,
      assistant: assistant,
      settings: settings,
      supportsReasoning: supportsReasoning,
      enableReasoning: enableReasoning,
      generateTitleOnFinish: true,
    );

    if (aiTeam.enabled && aiTeam.hasProposers) {
      unawaited(_executeAiTeamGeneration(ctx, aiTeamConfig));
    } else {
      await _executeGeneration(ctx);
    }
    return ChatActionResult.success(assistantMessage);
  }

  // ============================================================================
  // Current plan (Phase 3)
  // ============================================================================

  /// Projects the current plan from the active conversation branch. Used by
  /// the plan sheet; no local todo store is involved.
  Future<TodoState?> currentTodoPlan() async {
    final conversation = _currentConversation;
    if (conversation == null) return null;
    try {
      return (await _resolveCurrentTodoPlan(conversation)).state;
    } catch (e) {
      FlutterLogger.log('currentTodoPlan failed: $e', tag: 'todo-plan');
      return null;
    }
  }

  /// Single projection seam shared by the sheet and the clear action. Honors
  /// `todoEventProjectionV1` exactly like generation: when the kill switch is
  /// off, only the read-only `todo_v1` fallback is consulted, so the sheet
  /// can never show a plan the model does not see.
  Future<
    ({TodoState? state, bool fromLegacy, List<ChatMessage> activeMessages})
  >
  _resolveCurrentTodoPlan(Conversation conversation) async {
    final activeMessages = messageGenerationService.messageBuilderService
        .collapseVersions(_messages, _versionSelections);
    final settings = contextProvider.read<SettingsProvider>();
    if (settings.todoEventProjectionV1 && activeMessages.isNotEmpty) {
      await chatService.ensureToolEventsLoaded(activeMessages.map((m) => m.id));
      final eventsByMessageId = <String, List<Map<String, dynamic>>>{
        for (final message in activeMessages)
          message.id: chatService.getToolEvents(message.id),
      };
      final projected = projectTodoState(
        activeMessages: activeMessages,
        eventsByMessageId: eventsByMessageId,
      );
      if (projected != null) {
        return (
          state: projected,
          fromLegacy: false,
          activeMessages: activeMessages,
        );
      }
    }

    // §2.5.3: conversations the one-time migration could not attach keep a
    // read-only `todo_v1` fallback until an assistant message exists.
    final legacy = await TodoV1Migration.legacyItemsFor(conversation.id);
    if (legacy != null && legacy.isNotEmpty) {
      return (
        state: TodoState(items: legacy, hasExplicitState: true),
        fromLegacy: true,
        activeMessages: activeMessages,
      );
    }
    return (state: null, fromLegacy: false, activeMessages: activeMessages);
  }

  /// User-initiated clear (Phase 3-2): appends a successful
  /// `write_todos(todos: [])` tool part with `origin=user_clear` to the
  /// active branch. The conversation event remains the single source of
  /// truth — never a UI-only flag. `write_todos` is non-replayable, so the
  /// appended part cannot produce a dangling tool call.
  Future<bool> clearTodoPlan() async {
    final conversation = _currentConversation;
    if (conversation == null) return false;
    // Never append mid-run: the stream's result-chunk handler replaces the
    // in-memory tool list with its own snapshot, which could hide the clear.
    if (_loadingConversationIds.contains(conversation.id)) return false;
    try {
      final resolved = await _resolveCurrentTodoPlan(conversation);
      final state = resolved.state;
      if (state == null) return false;

      if (resolved.fromLegacy) {
        // Legacy-only fallback (a box entry the migration could not attach
        // because the branch has no assistant message): clearing is a
        // best-effort delete of that read-only entry, not a new store write.
        await TodoV1Migration.dropConversation(conversation.id);
        onMessagesChanged?.call();
        return true;
      }
      // Already cleared → nothing to do.
      if (state.items.isEmpty) return false;

      ChatMessage? target;
      for (final message in resolved.activeMessages.reversed) {
        if (message.role == 'assistant') {
          target = message;
          break;
        }
      }
      // A projected plan always came from an assistant event.
      if (target == null) return false;

      const arguments = <String, dynamic>{'todos': <dynamic>[]};
      final content = buildTodoResultContent(
        items: const <TodoItem>[],
        changed: true,
        cleared: true,
      );
      final toolCallId = 'user_clear_${DateTime.now().microsecondsSinceEpoch}';
      await chatService.upsertToolEvent(
        target.id,
        id: toolCallId,
        name: todoToolName,
        arguments: arguments,
        content: content,
        approvalState: kApprovalAuto,
        extras: const <String, dynamic>{'origin': 'user_clear'},
      );
      streamController.appendCompletedToolPart(
        target.id,
        id: toolCallId,
        toolName: todoToolName,
        arguments: arguments,
        content: content,
      );
      onMessagesChanged?.call();
      return true;
    } catch (e) {
      FlutterLogger.log('clearTodoPlan failed: $e', tag: 'todo-clear');
      return false;
    }
  }

  // ============================================================================
  // Cancel Streaming
  // ============================================================================

  /// Cancel the active streaming for the current conversation.
  Future<void> cancelStreaming(
    Conversation? conversation, {
    bool scheduleTitle = false,
  }) async {
    final cid = conversation?.id;
    if (cid == null) return;

    // P2-2: a deliberate stop is not a successful completion; the monitor
    // reports `stopped` instead of `ready` once loading clears.
    BackgroundRunMonitor.instance.markStopped(cid);

    // P2-1: a deliberate stop is not a resumable interruption. Invalidate
    // the run fence first so a late journal write cannot recreate the row
    // after it is deleted below. Only delete the row when there was actually
    // active work: `regenerateAtMessage` calls this first, and a paused run
    // must not be wiped by an unrelated regenerate tap.
    var hadActiveWork = _runFence.cancel(cid);

    // A foreground shell command is part of the generation: stopping it must
    // terminate the process tree immediately, not wait for its timeout.
    generationController.cancelActiveShellRuns();
    // Abort an in-flight image generation too (it is billed per request).
    generationController.cancelActiveImageGenerations();
    // A direct @profile run may still be assembling its context; mark the
    // placeholder so the run cannot start after Stop was pressed.
    for (final m in _messages.reversed) {
      if (m.role == 'assistant' &&
          m.isStreaming &&
          _activeDelegatedSubagentIds.contains(m.id)) {
        _cancelledDelegatedSubagentIds.add(m.id);
        break;
      }
    }

    // Turn queue (§3.5 F3/F10): Stop always retracts steering echoes, puts
    // their text back on the queue head, and pauses the queue whenever
    // anything remains — a deliberate stop must never auto-restart a turn.
    await _settleTurnMailbox(cid, pauseQueue: true);

    // AI Team: cancel proposer phase if active (I3 + R1: complete cancel completer before cancel)
    if (_aiTeamInProposalPhase) {
      _aiTeamCancelled = true;
      hadActiveWork = true;
      if (_aiTeamCancelCompleter != null &&
          !_aiTeamCancelCompleter!.isCompleted) {
        _aiTeamCancelCompleter!.complete();
      }
      await _aiTeamProposerSub?.cancel();
      _aiTeamProposerSub = null;
      // Also cancel the underlying HTTP request for the proposer stream
      ChatApiService.cancelRequest('${cid}_proposer');
    }

    // Cancel active stream for current conversation only.
    // Order matters (docs/子代理並行實作計畫.md PR 1): cancel the transport
    // token FIRST so an `async*` generator parked in the L1 backoff sleep wakes
    // immediately. Cancelling the subscription first would leave the sleep
    // running until the timer expires (up to a 60 s `Retry-After`).
    ChatApiService.cancelRequest(cid);
    final sub = _conversationStreams.remove(cid);
    if (sub != null) hadActiveWork = true;
    await sub?.cancel();
    // Answer Review v1: the internal review / revision round runs under a
    // `${cid}_review` request id (mirrors the `${cid}_proposer` convention)
    // so a deliberate stop also aborts the in-flight review request.
    ChatApiService.cancelRequest('${cid}_review');

    // Find the latest assistant streaming message within current conversation and mark it finished
    ChatMessage? streaming;
    for (var i = _messages.length - 1; i >= 0; i--) {
      final m = _messages[i];
      if (m.role == 'assistant' && m.isStreaming) {
        streaming = m;
        break;
      }
    }
    if (streaming != null) {
      // Mark streaming as ended to allow UI rebuilds again
      streamController.markStreamingEnded(streaming.id);

      // Answer Review v1: a deliberate stop closes the card as cancelled and
      // keeps the draft. This runs before the content write below so the
      // persisted message still carries the original answer.
      final activeState = _activeStreamStates[streaming.id];
      if (activeState != null) {
        await _finalizeReviewOnAbort(activeState, cancelled: true);
      }

      // R3: persist pending AI Team proposals during aggregator phase
      final pendingProposals = _aiTeamPendingProposals.remove(streaming.id);
      final usageMeta = streaming.usageMeta;

      await chatService.updateMessage(
        streaming.id,
        content: streaming.content,
        isStreaming: false,
        totalTokens: streaming.totalTokens,
        aiTeamProposalsJson: pendingProposals,
        usageMeta: usageMeta,
      );

      final idx = _messages.indexWhere((m) => m.id == streaming!.id);
      if (idx != -1) {
        _messages[idx] = _messages[idx].copyWith(
          isStreaming: false,
          totalTokens: streaming.totalTokens,
          aiTeamProposalsJson: pendingProposals,
          usageMetaJson: usageMeta == null
              ? _messages[idx].usageMetaJson
              : jsonEncode(usageMeta.toJson()),
        );
        onMessagesChanged?.call();
      }
      _setConversationLoading(cid, false);

      // Use unified reasoning completion method
      await streamController.finishReasoningAndPersist(
        streaming.id,
        updateReasoningInDb:
            (
              String messageId, {
              String? reasoningText,
              DateTime? reasoningFinishedAt,
              DateTime? processFinishedAt,
              DateTime? processStartedAt,
              String? reasoningSegmentsJson,
            }) async {
              await chatService.updateMessage(
                messageId,
                reasoningText: reasoningText,
                reasoningFinishedAt: reasoningFinishedAt,
                processFinishedAt: processFinishedAt,
                processStartedAt: processStartedAt,
                reasoningSegmentsJson: reasoningSegmentsJson,
              );
            },
      );

      // If streaming output included inline base64 images, sanitize them even on manual cancel
      onScheduleImageSanitize?.call(
        streaming.id,
        streaming.content,
        immediate: true,
      );
    } else {
      _setConversationLoading(cid, false);
    }

    // Delete only after the stream was asked to stop; the fence above makes
    // any in-flight terminal handler a no-op.
    if (hadActiveWork) {
      await _clearRunCheckpointBestEffort(cid);
      onRunCheckpointChanged?.call();
    }
    // A deliberately stopped turn still leaves user + assistant messages
    // worth titling; the default-title gate decides whether it runs. Only
    // when there was active work — an idle Stop tap must not fire a stray
    // model call.
    if (scheduleTitle && hadActiveWork) {
      onMaybeGenerateTitle?.call(cid);
    }
    notifyTurnEnded(cid);
  }

  // ============================================================================
  // Stream Execution
  // ============================================================================

  /// Phase-1 kernel hooks (IMPORT_PLAN_COWORK.md P0-2/P0-3): the policy the
  /// kernel consults at round boundaries. Built fresh per run so the run
  /// always sees the settings/approval snapshot of its own start (generation
  /// 中 UI 變更不影響已建立的 handler — CLI v4 §四.2 semantics).
  ///
  /// `onRoundStart` duties (plan P0-2 「hooks.onRoundStart 實作」):
  /// 1. **Approval / ask_user pause judgment** — when the previous round left
  ///    an unresolved Pending tool event (approval card not yet decided, or
  ///    an ask_user card not yet answered), veto the round so the run pauses
  ///    (ADR-A5: Pending → break → user resolves → resume via [resumeRun]).
  ///    The veto is a clean stop: no request is sent, tools already executed
  ///    stay executed, and the synthesized terminal chunk has no
  ///    softStopReason — the card is the user-facing surface.
  /// 2. **Mid-run compaction re-evaluation** (P1-2) — the prep-time trigger
  ///    only runs before a run starts; a long loop can still cross the
  ///    trigger mid-flight. The hook estimates the next prompt (measured
  ///    `usage.promptTokens` vs working-list estimate) and compacts the
  ///    working list in place (projection only, ADR-A6) when it fires. The
  ///    kernel's cumulative `tokensSoFar` is reserved for the token budget.
  /// P2-1: unresolved approval / ask_user tool events for [assistantMessageId].
  /// The events are the authoritative pause source; the journal only mirrors
  /// them as a durable breadcrumb for future recovery surfaces (P2-2).
  ///
  /// Throws when the events are not loaded; [_resolvePendingTools] turns that
  /// into an explicit "unknown" result instead of a misleading empty list
  /// (which would look like "no pending tools" and could clear a pause).
  List<AgentRunPendingTool> _pendingToolsFromEvents(String assistantMessageId) {
    final out = <AgentRunPendingTool>[];
    final seen = <String>{};
    for (final e in chatService.getToolEvents(assistantMessageId)) {
      final id = (e['id'] ?? '').toString().trim();
      if (id.isEmpty || !seen.add(id)) continue;
      final name = (e['name'] ?? '').toString();
      final approvalState = (e['approvalState'] ?? '').toString();
      if (approvalState == approvalStatePending) {
        out.add(AgentRunPendingTool(id: id, name: name, kind: 'approval'));
        continue;
      }
      // ask_user cards created before an answer upsert the content: the
      // pending content JSON is the marker (the state field is absent for
      // legacy events).
      final parsedAsk = parseAskUserContent(e['content']?.toString());
      if (parsedAsk != null && parsedAsk['type'] == askUserPendingType) {
        out.add(AgentRunPendingTool(id: id, name: name, kind: 'ask_user'));
      }
    }
    return out;
  }

  /// Resolve the authoritative pending state, loading lazy tool events first.
  /// A read failure is "unknown", never "none": terminal classification must
  /// keep the existing checkpoint rather than delete a paused run.
  Future<AgentRunPendingSnapshot> _resolvePendingTools(
    String assistantMessageId,
  ) async {
    try {
      await chatService.ensureToolEventsLoaded([assistantMessageId]);
      return AgentRunPendingSnapshot.known(
        _pendingToolsFromEvents(assistantMessageId),
      );
    } catch (e) {
      FlutterLogger.log(
        'Could not read pending tool state for $assistantMessageId: $e',
        tag: 'agent-checkpoint',
      );
      return const AgentRunPendingSnapshot.unknown();
    }
  }

  Future<void> _clearRunCheckpointBestEffort(String conversationId) async {
    try {
      await _checkpointStore.delete(conversationId);
    } catch (e) {
      FlutterLogger.log(
        'Agent-run checkpoint cleanup failed: $e',
        tag: 'agent-checkpoint',
      );
    }
  }

  Future<stream_ctrl.AgentLoopHooks> _buildPhase1Hooks(
    stream_ctrl.StreamingState state,
  ) async {
    final ctx = state.ctx;
    final assistantMessageId = ctx.assistantMessage.id;
    final journal = state.agentJournal ??= AgentRunJournal(
      store: _checkpointStore,
      conversationId: state.conversationId,
      assistantMessageId: assistantMessageId,
      resolvePending: () => _resolvePendingTools(assistantMessageId),
      fence: _runFence,
    );

    return stream_ctrl.AgentLoopHooks(
      onRoundStart: (stepIndex, messages, tokensSoFar) async {
        // P2-1: this must finish before the round is dispatched. The journal
        // is the durable boundary; a write failure disables it for the rest
        // of the session instead of failing the generation.
        final shouldContinue = await journal.onRoundStart(
          stepIndex,
          tokensSoFar,
        );
        if (!shouldContinue) return false;

        // Duty 2 — mid-run compaction (P1-2). Step 0 was already evaluated
        // by the prep-time trigger; re-evaluating it here would duplicate
        // the projection. Use the prompt-size estimate, never the kernel's
        // cumulative token counter (that counter is a budget signal).
        if (stepIndex > 0) {
          try {
            final learned = await LearnedContextWindows.lookup(
              ctx.providerKey,
              ctx.modelId,
            );
            final catalogCfg = ctx.settings.getProviderConfig(ctx.providerKey);
            final userOv = catalogCfg.modelOverrides[ctx.modelId];
            final compacted = maybeApplyMidRunCompaction(
              messages,
              measuredPromptTokens: state.agentPromptTokens,
              enabled: ctx.settings.autoCompactionV1,
              modelId: ctx.modelId,
              learnedWindowTokens: learned,
              providerId: catalogCfg.catalogProviderId,
              host: catalogCfg.catalogHost,
              userContextWindow: ModelRegistry.parseIntOverride(
                userOv?['contextWindow'],
              ),
              userMaxOutput: ModelRegistry.parseIntOverride(
                userOv?['maxOutput'],
              ),
            );
            if (compacted) {
              // The measured max belongs to the pre-compaction prompt;
              // keeping it would re-trigger the same projection every round.
              // The next boundary re-estimates from the compacted list.
              state.agentPromptTokens = 0;
            }
          } catch (_) {
            // Compaction is a best-effort projection; never veto the run.
          }

          // Duty 3 — mid-turn steering drain (turn-queue plan §3.5 A). Runs
          // after mid-run compaction so injected text never enters the
          // compactor's view (R4). The kernel passes `messages` by reference,
          // so appending here reaches the next round verbatim. Step 0 never
          // drains (the initial replay covers early pushes; the rest is
          // settlement path B).
          if (!isAiTeamRunActive(state.conversationId)) {
            try {
              final entries = steeringMailbox.drain(
                state.conversationId,
                assistantMessageId,
              );
              if (entries.isNotEmpty) {
                final mergedText = entries.map((e) => e.text).join('\n\n');
                final echoIds = entries
                    .map((e) => e.echoMessageId)
                    .whereType<String>()
                    .toSet();
                for (final echoId in echoIds) {
                  await chatService.moveMessageBefore(
                    conversationId: state.conversationId,
                    messageId: echoId,
                    beforeMessageId: assistantMessageId,
                  );
                  _reorderEchoInMemory(
                    state.conversationId,
                    echoId,
                    assistantMessageId,
                  );
                }
                messages.add(<String, dynamic>{
                  'role': 'user',
                  'content': mergedText,
                });
              }
            } catch (_) {
              // Steering injection is best-effort; never veto the run.
            }
          }
        }
        ctx.subagentLaunch?.parentContext?.onRoundStart(messages);
        return true;
      },
      onToolExecuted: (call, result) async {
        ctx.subagentLaunch?.parentContext?.onToolExecuted(call, result);
      },
      onRoundEnd: (stepIndex, executed) => journal.onRoundEnd(stepIndex),
    );
  }

  /// Revision-loop policy hooks. The revision is a normal agent loop, but it
  /// must not overwrite the main run's checkpoint journal (the main loop has
  /// already finished). Only the approval pause is shared: a tool that lands
  /// in Pending stops the loop before another request, the pending call is
  /// denied (so it cannot execute later for an abandoned revision), and the
  /// driver fail-opens to the original draft.
  stream_ctrl.AgentLoopHooks _buildRevisionHooks(
    stream_ctrl.StreamingState state,
  ) {
    return stream_ctrl.AgentLoopHooks(
      onRoundStart: (stepIndex, messages, tokensSoFar) async {
        if (stepIndex == 0) {
          state.ctx.subagentLaunch?.parentContext?.onRoundStart(messages);
          return true;
        }
        final pending = await _resolvePendingTools(state.messageId);
        // Unknown is not "none": a revision must not dispatch another round
        // while a pending card may still be unresolved.
        if (!pending.isKnown) return false;
        if (!pending.hasPending) {
          state.ctx.subagentLaunch?.parentContext?.onRoundStart(messages);
          return true;
        }
        // The revision is abandoned (the driver fail-opens to the original
        // draft). Deny the pending calls now instead of leaving live approval
        // cards whose approval would execute side effects for a revision that
        // no longer exists.
        for (final tool in pending.tools.where((t) => t.kind == 'approval')) {
          final content = buildApprovalAbortedContent(toolName: tool.name);
          try {
            await chatService.setToolEventApprovalState(
              state.messageId,
              id: tool.id,
              approvalState: approvalStateDenied,
              content: content,
            );
            _refreshToolPart(
              state.messageId,
              tool.id,
              content: content,
              status: kPartStatusDenied,
            );
          } catch (_) {}
        }
        return false;
      },
      onToolExecuted: (call, result) async {
        state.ctx.subagentLaunch?.parentContext?.onToolExecuted(call, result);
      },
    );
  }

  /// P0-3 `resumeRun` facade (ADR-A5): re-enter generation from a paused
  /// checkpoint without re-asking the model. The resolved tool result already
  /// lives in the persisted tool events (the approval/answer upsert is the
  /// checkpoint), so the fresh assistant message simply replays the
  /// conversation with the resolved event included — the same mechanism the
  /// approval and ask_user resume paths use today. The facade is kept as the
  /// single resume entry point (its dispatch contract is locked by
  /// approval_lifecycle_test); the timeline card paths call [resolveApproval]
  /// and [resumeAfterAskUserAnswer] directly.
  Future<ChatMessage?> resumeRun(
    String conversationId, {
    String? assistantMessageId,
    String? toolCallId,
    bool approve = false,
    Map<String, dynamic>? answerPayload,
  }) async {
    // Turn queue (F2/R13): suppress dispatch for the whole resume transition.
    _beginInternalTransition(conversationId);
    try {
      return await _resumeRunUnlocked(
        conversationId,
        assistantMessageId: assistantMessageId,
        toolCallId: toolCallId,
        approve: approve,
        answerPayload: answerPayload,
      );
    } finally {
      _endInternalTransition(conversationId);
    }
  }

  Future<ChatMessage?> _resumeRunUnlocked(
    String conversationId, {
    String? assistantMessageId,
    String? toolCallId,
    bool approve = false,
    Map<String, dynamic>? answerPayload,
  }) async {
    // Never start a second placeholder/request for a conversation that is
    // already generating.
    if (_loadingConversationIds.contains(conversationId)) return null;

    // Dispatch on the pause kind: an approval pending resolves through the
    // approval path; an ask_user pending resolves through the answer path.
    // A bare resume (no toolCallId) just continues generation.
    if (toolCallId != null &&
        assistantMessageId != null &&
        answerPayload != null) {
      final event = _toolEvent(assistantMessageId, toolCallId);
      final content = event?['content']?.toString();
      final isAskUser =
          (event?['name']?.toString() ?? '') == askUserToolName ||
          parseAskUserContent(content)?['type'] == askUserPendingType;
      if (isAskUser) {
        return resumeAfterAskUserAnswer(
          conversationId,
          assistantMessageId,
          toolCallId,
          answerPayload,
        );
      }
      return resolveApproval(
        conversationId,
        assistantMessageId,
        toolCallId,
        approve: approve,
      );
    }
    if (toolCallId != null && assistantMessageId != null) {
      return resolveApproval(
        conversationId,
        assistantMessageId,
        toolCallId,
        approve: approve,
      );
    }
    // Bare resume: continue the paused conversation with a fresh assistant
    // message (same continuation as the resume paths, no tool to resolve).
    final conv = _currentConversation;
    if (conv == null || conv.id != conversationId) return null;
    return _continueAfterApproval(
      conv: conv,
      answeredAssistantMessageId: assistantMessageId ?? '',
    );
  }

  /// Look up a persisted tool event by id.
  Map<String, dynamic>? _toolEvent(String assistantMessageId, String id) {
    try {
      for (final e in chatService.getToolEvents(assistantMessageId)) {
        if ((e['id']?.toString() ?? '') == id) return e;
      }
    } catch (_) {}
    return null;
  }

  /// Live [StreamingState]s by assistant message id. The cancel path needs
  /// the review state to close a card that was interrupted mid-review.
  final Map<String, stream_ctrl.StreamingState> _activeStreamStates =
      <String, stream_ctrl.StreamingState>{};

  // ============================================================================
  // Turn Queue & Steering (docs/anybuff_queue_sendnow_import_plan.md)
  // ============================================================================

  /// In-memory per-conversation turn queue (v1: cleared on restart, R9).
  final TurnQueueStore turnQueue = TurnQueueStore();

  /// Per-conversation mid-turn steering mailbox (owner = run token, F5).
  final SteeringMailbox steeringMailbox = SteeringMailbox();

  /// Queue item ids whose per-item Send now is awaiting the mailbox; a rapid
  /// double-tap must not steer the same text twice.
  final Set<String> _steeringQueueItemIds = <String>{};

  /// Reference-counted internal transitions (regenerate / resume / approval
  /// resolve) per conversation. Queue dispatch is suppressed while any
  /// transition is in flight (F2/R13).
  final Map<String, int> _internalTransitionCounts = <String, int>{};

  /// Conversation id of the active AI Team run (proposer or aggregator), or
  /// null. Steering and queue dispatch are disabled for it (F6/R18).
  String? _aiTeamActiveConversationId;

  /// One-shot retry timers for failed dispatches, keyed by conversation id.
  final Map<String, Timer> _dispatchCooldownTimers = <String, Timer>{};

  /// Called whenever queue state changes (items / pause) so the UI rebuilds.
  VoidCallback? onQueueChanged;

  /// Called when repeated dispatch failures pause the queue (R10) so the UI
  /// can surface the localized `queueDockSendFailed` hint.
  VoidCallback? onQueueDispatchFailed;

  /// Called when a queued input is refused before entering the queue (for
  /// example unsupported video or the inline media budget gate) so the UI
  /// can show the localized warning instead of silently dropping the input.
  void Function(String warning)? onInputBlocked;

  /// Formal dispatch entry point, wired by HomeViewModel to its sendMessage
  /// (the full user-facing send pipeline: snackbars, title, review).
  Future<bool> Function(ChatInputData input)? onDispatchSend;

  /// Whether an AI Team run (proposer or aggregator) owns [conversationId].
  bool isAiTeamRunActive(String conversationId) =>
      _aiTeamActiveConversationId == conversationId;

  bool _isInternalTransition(String conversationId) =>
      (_internalTransitionCounts[conversationId] ?? 0) > 0;

  void _beginInternalTransition(String conversationId) {
    _internalTransitionCounts[conversationId] =
        (_internalTransitionCounts[conversationId] ?? 0) + 1;
  }

  void _endInternalTransition(String conversationId) {
    final next = (_internalTransitionCounts[conversationId] ?? 0) - 1;
    if (next <= 0) {
      _internalTransitionCounts.remove(conversationId);
    } else {
      _internalTransitionCounts[conversationId] = next;
    }
  }

  /// Enqueues [input] for [conversationId] (queue-first composer).
  Future<bool> enqueueMessage(
    String conversationId,
    ChatInputData input,
  ) async {
    final hasText = input.text.trim().isNotEmpty;
    if (!hasText && input.imagePaths.isEmpty && input.documents.isEmpty) {
      return false;
    }
    // Unsupported video / over-budget media must not enter the queue: a
    // dispatch failure would be retried or pause the queue instead of giving
    // actionable feedback.
    final blocked = await _validateQueuedInput(conversationId, input);
    if (blocked != null) {
      onInputBlocked?.call(blocked);
      return false;
    }
    turnQueue.enqueue(
      QueuedMessage(
        id: turnQueue.nextId(),
        conversationId: conversationId,
        input: ChatInputData(
          text: input.text,
          imagePaths: List<String>.of(input.imagePaths),
          documents: List<DocumentAttachment>.of(input.documents),
        ),
        createdAt: DateTime.now(),
      ),
    );
    onQueueChanged?.call();
    // Defensive wake: if the turn ended between the UI check and this call the
    // item dispatches immediately instead of waiting for another trigger.
    notifyTurnEnded(conversationId);
    return true;
  }

  /// Pushes [text] into the active run (Send now). Returns false when no run
  /// is active or the input is not steerable.
  Future<bool> steerNow(String conversationId, String text) async {
    final trimmed = text.trim();
    if (!canSteerChatInput(
      loading: _loadingConversationIds.contains(conversationId),
      text: trimmed,
    )) {
      return false;
    }
    if (isAiTeamRunActive(conversationId)) return false;
    if (steeringMailbox.ownerOf(conversationId) == null) return false;

    final entry = steeringMailbox.push(conversationId, trimmed);
    if (entry == null) return false;

    final displayed = _currentConversation;
    final isDisplayed = displayed != null && displayed.id == conversationId;
    if (entry.echoMessageId != null) {
      // Merge into the existing echo bubble (consecutive-user 400 guard, R2).
      final echoId = entry.echoMessageId!;
      final merged = entry.text;
      try {
        await chatService.updateMessage(echoId, content: merged);
      } catch (_) {}
      if (isDisplayed) {
        final idx = _messages.indexWhere((m) => m.id == echoId);
        if (idx != -1) {
          _messages[idx] = _messages[idx].copyWith(content: merged);
          onMessagesChanged?.call();
        }
      }
      return true;
    }
    try {
      // The echo must persist even when the run's conversation is not on
      // screen; otherwise the injected turn would never exist in history.
      final conv = isDisplayed
          ? displayed
          : chatService.getConversation(conversationId);
      if (conv == null) return true;
      final echo = await messageGenerationService.createUserMessage(
        conversationId: conversationId,
        input: ChatInputData(text: trimmed),
        assistant: _assistantForConversation(conv),
      );
      entry.echoMessageId = echo.id;
      if (isDisplayed) {
        // Push-time position: after the streaming assistant bubble; the
        // round-boundary drain moves it before the assistant (F15).
        _messages.add(echo);
        onMessagesChanged?.call();
      }
    } catch (_) {
      // Echo persistence is best-effort; the injection still proceeds.
    }
    return true;
  }

  List<QueuedMessage> queueItemsFor(String conversationId) =>
      turnQueue.queueFor(conversationId);

  bool isQueuePaused(String conversationId) =>
      turnQueue.isPaused(conversationId);

  void removeQueuedMessage(String conversationId, String id) {
    if (turnQueue.remove(conversationId, id) != null) onQueueChanged?.call();
  }

  void promoteQueuedMessage(String conversationId, String id) {
    if (turnQueue.promote(conversationId, id)) onQueueChanged?.call();
  }

  /// Edits a queued item's text (attachments stay untouched per §9).
  void updateQueuedMessageText(String conversationId, String id, String text) {
    QueuedMessage? existing;
    for (final item in turnQueue.queueFor(conversationId)) {
      if (item.id == id) {
        existing = item;
        break;
      }
    }
    if (existing == null) return;
    final updated = ChatInputData(
      text: text,
      imagePaths: existing.input.imagePaths,
      documents: existing.input.documents,
      subagentSessionId: existing.input.subagentSessionId,
      subagentSessionProfileId: existing.input.subagentSessionProfileId,
    );
    if (turnQueue.updateInput(conversationId, id, updated)) {
      onQueueChanged?.call();
    }
  }

  /// Dock per-item Send now: steers [id]'s text into the active run and only
  /// then removes it from the queue. Mirrors the composer gate (attachments,
  /// slash commands, AI Team, no active run) so UI and behaviour cannot drift.
  Future<bool> steerQueuedMessage(String conversationId, String id) async {
    QueuedMessage? target;
    for (final item in turnQueue.queueFor(conversationId)) {
      if (item.id == id) {
        target = item;
        break;
      }
    }
    if (target == null) return false;
    // Keep the item in place while awaiting the mailbox (removing first would
    // reorder on failure); the in-flight set blocks a second tap instead.
    if (!_steeringQueueItemIds.add(id)) return false;
    try {
      final reason = sendNowBlockReason(
        loading: _loadingConversationIds.contains(conversationId),
        text: target.input.text,
        imageCount: target.input.imagePaths.length,
        documentCount: target.input.documents.length,
        teamActive: isAiTeamRunActive(conversationId),
      );
      if (reason != SendNowBlockReason.none) return false;

      final steered = await steerNow(conversationId, target.input.text);
      if (!steered) return false;
      if (turnQueue.remove(conversationId, id) != null) {
        onQueueChanged?.call();
      }
      return true;
    } finally {
      _steeringQueueItemIds.remove(id);
    }
  }

  /// Dock「繼續」: clears the pause and dispatches immediately.
  Future<void> resumeQueue(String conversationId) async {
    turnQueue.resume(conversationId);
    onQueueChanged?.call();
    await dispatchIfIdle(conversationId);
  }

  /// Drops all queue / mailbox state for a conversation.
  void clearTurnQueue(String conversationId) {
    _dispatchCooldownTimers.remove(conversationId)?.cancel();
    steeringMailbox.abandon(conversationId);
    turnQueue.clearConversation(conversationId);
    SubagentSessionStore.shared.clearConversation(conversationId);
    onQueueChanged?.call();
  }

  /// Schedules a microtask dispatch attempt (§3.4). Deliberately not wired to
  /// generic loading events (F2): only turn terminals, conversation switches
  /// and enqueue/resume call this.
  void notifyTurnEnded(String conversationId) {
    scheduleMicrotask(() async {
      if (_loadingConversationIds.contains(conversationId)) return;
      if (_isInternalTransition(conversationId)) return;
      await dispatchIfIdle(conversationId);
    });
  }

  /// Dispatches the queue head once every gate is clear (§3.4).
  Future<void> dispatchIfIdle(String conversationId) async {
    if (!turnQueue.tryBeginDispatch(conversationId)) return;
    try {
      // Defence in depth for direct callers (resume / enqueue wake): never
      // dispatch while a run is live or a team run owns the turn.
      if (_loadingConversationIds.contains(conversationId)) return;
      if (isAiTeamRunActive(conversationId)) return;

      final conversation = chatService.getConversation(conversationId);
      if (conversation == null) {
        // Conversation was deleted: drop the stale queue (the dock follows
        // the on-screen conversation, so this only frees memory).
        clearTurnQueue(conversationId);
        return;
      }

      // Durable checkpoint gate (F1/R12): a paused run or a pending
      // approval/ask_user card must never be hijacked by auto-dispatch. A
      // failed read counts as blocked (fail-safe).
      var checkpointPaused = false;
      try {
        final checkpoint = await _checkpointStore.load(conversationId);
        checkpointPaused =
            checkpoint != null &&
            (checkpoint.phase == agentRunPhasePaused ||
                checkpoint.hasPendingUserAction);
      } catch (_) {
        checkpointPaused = true;
      }

      final canDispatch = canDispatchTurn(
        inFlight: false, // this call owns the slot
        mailboxActive: steeringMailbox.isActive(conversationId),
        queuePaused: turnQueue.isPaused(conversationId),
        internalTransition: _isInternalTransition(conversationId),
        checkpointPaused: checkpointPaused,
        isCurrentConversation: _currentConversation?.id == conversationId,
        cooldownActive: turnQueue.isCoolingDown(conversationId),
        hasItems: turnQueue.hasItems(conversationId),
      );
      if (!canDispatch) return;

      final head = turnQueue.queueFor(conversationId).first;
      turnQueue.remove(conversationId, head.id);
      onQueueChanged?.call();

      var ok = false;
      try {
        final dispatch = onDispatchSend;
        if (dispatch != null) {
          ok = await dispatch(head.input);
        } else {
          ok = (await sendMessage(
            input: head.input,
            conversation: conversation,
          )).success;
        }
      } catch (_) {
        ok = false;
      }

      if (ok) {
        turnQueue.resetFailure(conversationId);
        onQueueChanged?.call();
        // The started turn's terminal fires the next notifyTurnEnded; do not
        // continue the loop here (single-flight owns one item per turn).
        return;
      }

      turnQueue.requeueHead(conversationId, head);
      final shouldPause = turnQueue.registerFailure(conversationId, head.id);
      turnQueue.markCooldown(conversationId);
      onQueueChanged?.call();
      if (shouldPause) {
        turnQueue.pause(conversationId);
        onQueueChanged?.call();
        onQueueDispatchFailed?.call();
        return;
      }
      _scheduleDispatchRetry(conversationId);
    } finally {
      turnQueue.endDispatch(conversationId);
    }
  }

  void _scheduleDispatchRetry(String conversationId) {
    _dispatchCooldownTimers.remove(conversationId)?.cancel();
    _dispatchCooldownTimers[conversationId] = Timer(
      TurnQueueStore.failureCooldown,
      () {
        _dispatchCooldownTimers.remove(conversationId);
        notifyTurnEnded(conversationId);
      },
    );
  }

  /// Retracts steering echoes and moves their text back to the queue head
  /// (§3.5 F3). [pauseQueue] implements the Stop ruling (F10); error and
  /// team-stop keep dispatching (R14).
  Future<void> _settleTurnMailbox(
    String conversationId, {
    required bool pauseQueue,
    String? expectedOwner,
  }) async {
    final owner = steeringMailbox.ownerOf(conversationId);
    if (expectedOwner != null && owner != null && owner != expectedOwner) {
      // A newer run owns the mailbox; a stale terminal must not touch it (F5).
      return;
    }
    final entries = steeringMailbox.abandon(conversationId);
    final echoIds = entries
        .map((e) => e.echoMessageId)
        .whereType<String>()
        .toSet();
    for (final echoId in echoIds) {
      try {
        await chatService.deleteMessage(echoId);
      } catch (_) {}
      final idx = _messages.indexWhere((m) => m.id == echoId);
      if (idx >= 0) _messages.removeAt(idx);
    }

    final leftovers = <QueuedMessage>[];
    for (final entry in entries) {
      final text = entry.text.trim();
      if (text.isEmpty) continue;
      leftovers.add(
        QueuedMessage(
          id: turnQueue.nextId(),
          conversationId: conversationId,
          input: ChatInputData(text: text),
          createdAt: DateTime.now(),
        ),
      );
    }
    turnQueue.prependAll(conversationId, leftovers);

    if (pauseQueue &&
        (leftovers.isNotEmpty || turnQueue.hasItems(conversationId))) {
      turnQueue.pause(conversationId);
    }
    onQueueChanged?.call();
    if (echoIds.isNotEmpty) onMessagesChanged?.call();
  }

  /// Continues the turn after a terminal segment that received steering input
  /// during its final round (§3.5 B).
  ///
  /// Returns true when a continuation segment started (loading stays true).
  /// Returns false when the turn must settle normally — the caller then clears
  /// loading and wakes the queue (fail-open, never stuck loading).
  Future<bool> _continueSteeringSegment(
    stream_ctrl.StreamingState state,
  ) async {
    final conversationId = state.conversationId;
    final oldToken = state.messageId;
    final conv = _currentConversation;
    if (conv == null || conv.id != conversationId) {
      // The user switched away mid-turn: retract the echo back into the queue
      // instead of generating into a conversation that is not on screen.
      await _settleTurnMailbox(
        conversationId,
        pauseQueue: false,
        expectedOwner: oldToken,
      );
      steeringMailbox.deactivate(conversationId, oldToken);
      return false;
    }

    // Consume the leftover entries without appending: the echo user messages
    // are already persisted and the replay covers them (F15).
    final entries = steeringMailbox.drain(conversationId, oldToken);
    if (entries.isEmpty) {
      steeringMailbox.deactivate(conversationId, oldToken);
      return false;
    }

    final ctx = state.ctx;
    final assistant = ctx.assistant;
    ChatMessage? placeholder;
    try {
      placeholder = await messageGenerationService.createAssistantPlaceholder(
        conversationId: conversationId,
        modelId: ctx.modelId,
        providerKey: ctx.providerKey,
      );
      streamController.markStreamingStarted(placeholder.id);
      _messages.add(placeholder);
      onMessagesChanged?.call();

      // Claim the mailbox for the new segment before prepare/stream so a push
      // landing in the seam still targets the live run (F5).
      steeringMailbox.deactivate(conversationId, oldToken);
      steeringMailbox.activate(conversationId, placeholder.id);

      await messageGenerationService.initializeReasoningState(
        messageId: placeholder.id,
        enableReasoning: ctx.enableReasoning,
      );

      final prepared = await messageGenerationService
          .prepareApiMessagesWithInjections(
            messages: _messages,
            assistantMessageId: placeholder.id,
            versionSelections: _versionSelections,
            currentConversation: conv,
            settings: ctx.settings,
            assistant: assistant,
            assistantId: assistant?.id,
            providerKey: ctx.providerKey,
            modelId: ctx.modelId,
          );

      NativeInputPolicy? continuationPolicy;
      try {
        continuationPolicy = resolveNativeInputPolicy(
          ctx.settings,
          ctx.providerKey,
          ctx.modelId,
        );
      } catch (_) {}
      final userImagePaths = messageGenerationService.buildUserImagePaths(
        input: null,
        lastUserImagePaths: prepared.lastUserImagePaths,
        settings: ctx.settings,
        nativePolicy: continuationPolicy,
      );

      final nextCtx = messageGenerationService.buildGenerationContext(
        assistantMessage: placeholder,
        prepared: prepared,
        userImagePaths: userImagePaths,
        providerKey: ctx.providerKey,
        modelId: ctx.modelId,
        assistant: assistant,
        settings: ctx.settings,
        supportsReasoning: ctx.supportsReasoning,
        enableReasoning: ctx.enableReasoning,
        // R16 title suppression removed: _maybeGenerateTitleFor only fires
        // for still-default titles, so continuations cannot clobber a
        // user-renamed title.
        generateTitleOnFinish: true,
      );

      await _executeGeneration(nextCtx);
      return true;
    } catch (_) {
      // Continuation could not start: fail-open so loading never sticks and
      // no permanently "streaming" placeholder is left behind.
      final created = placeholder;
      if (created != null) {
        try {
          streamController.markStreamingEnded(created.id);
          streamController.cleanupTimers(created.id);
          await chatService.updateMessage(created.id, isStreaming: false);
          final idx = _messages.indexWhere((m) => m.id == created.id);
          if (idx != -1) {
            _messages[idx] = _messages[idx].copyWith(isStreaming: false);
          }
        } catch (_) {}
      }
      await _settleTurnMailbox(conversationId, pauseQueue: false);
      return false;
    }
  }

  /// Moves a drained echo bubble before the streaming assistant in the live
  /// message list (mirrors the storage-side `moveMessageBefore`, F15).
  void _reorderEchoInMemory(
    String conversationId,
    String echoMessageId,
    String beforeMessageId,
  ) {
    if (_currentConversation?.id != conversationId) return;
    final from = _messages.indexWhere((m) => m.id == echoMessageId);
    final to = _messages.indexWhere((m) => m.id == beforeMessageId);
    if (from < 0 || to < 0 || from == to) return;
    final message = _messages.removeAt(from);
    _messages.insert(to > from ? to - 1 : to, message);
    onMessagesChanged?.call();
  }

  /// A manual send unpauses the conversation's queue (§3.5).
  void _clearQueuePauseOnManualSend(String conversationId) {
    if (turnQueue.isPaused(conversationId)) {
      turnQueue.resume(conversationId);
      onQueueChanged?.call();
    }
  }

  /// Drops queue/mailbox state for conversations that no longer exist
  /// (conversation delete / clear all data). Cheap: only tracked ids are
  /// checked, and getConversation is a synchronous cache lookup.
  void pruneUnknownConversations() {
    for (final conversationId in turnQueue.trackedConversationIds.toList()) {
      if (chatService.getConversation(conversationId) == null) {
        clearTurnQueue(conversationId);
      }
    }
    for (final conversationId
        in steeringMailbox.trackedConversationIds.toList()) {
      if (chatService.getConversation(conversationId) == null) {
        steeringMailbox.abandon(conversationId);
      }
    }
  }

  /// Cancels pending dispatch retry timers (app teardown).
  void dispose() {
    for (final timer in _dispatchCooldownTimers.values) {
      timer.cancel();
    }
    _dispatchCooldownTimers.clear();
  }

  /// Execute generation with the given context.
  Future<void> _executeGeneration(
    stream_ctrl.GenerationContext ctx, {
    // Answer Review v1 (docs/answer_review_plan.md): the AI Team aggregator
    // passes `false` — proposals must never be reviewed (§5.2 invariant 11).
    bool enableAnswerReview = true,
    // Turn queue (docs/anybuff_queue_sendnow_import_plan.md): AI Team runs
    // never steer (F6/R18), so the aggregator disables activation.
    bool activateSteering = true,
  }) async {
    unawaited(PricingService.instance.prefetchForConfig(ctx.config));
    final state = stream_ctrl.StreamingState(ctx);
    _activeStreamStates[state.messageId] = state;
    if (activateSteering) {
      // Owner token = this segment's assistant message id (F5).
      steeringMailbox.activate(state.conversationId, state.messageId);
    }
    // Review is streaming-chat-only (§5.2 invariant 12): non-streaming runs,
    // opt-out callers, and AnswerReviewMode.off keep the off config.
    final answerReview = await resolveAnswerReviewConfig(
      settings: ctx.settings,
      enableAnswerReview: enableAnswerReview,
      streamOutput: ctx.streamOutput,
      mainProviderKey: ctx.providerKey,
      mainModelId: ctx.modelId,
      assistantThinkingBudget: ctx.assistant?.thinkingBudget,
      workspacePath: ctx.workspacePath,
      turnSignals: ctx.answerReviewSignals,
      resolveContextWindow: (revProviderKey, revModelId) =>
          _resolveAiTeamTargetContextWindow(
            ctx.settings,
            revProviderKey,
            revModelId,
          ),
      onReviewerUnavailable: (revProviderKey, revModelId) => FlutterLogger.log(
        'answer_review.reviewer_fallback reason=unavailable '
        'provider=$revProviderKey model=$revModelId',
        tag: 'answer_review',
      ),
    );
    final assistant = ctx.assistant;
    final conversationId = state.conversationId;

    // Mark this message as actively streaming to suppress UI rebuilds
    streamController.markStreamingStarted(state.messageId);

    try {
      // P0-3: generation always runs through the agent-loop kernel driver.
      // The `agent_loop_v1` kill-switch was retired once the kernel path
      // soaked; the transport no longer owns tool execution or follow-ups.
      final stream = _agentOrchestrator.run(
        config: ctx.config,
        modelId: ctx.modelId,
        messages: ctx.apiMessages,
        userImagePaths: ctx.userImagePaths,
        thinkingBudget:
            assistant?.thinkingBudget ?? ctx.settings.thinkingBudget,
        temperature: assistant?.temperature,
        topP: assistant?.topP,
        maxTokens: assistant?.maxTokens,
        tools: ctx.toolDefs.isEmpty ? null : ctx.toolDefs,
        onToolCall: ctx.onToolCall,
        hooks: await _buildPhase1Hooks(state),
        revisionHooks: _buildRevisionHooks(state),
        extraHeaders: ctx.extraHeaders,
        extraBody: ctx.extraBody,
        webFetchEnabled: ctx.settings.webFetchEnabled,
        streamOutput: ctx.streamOutput,
        requestId: conversationId,
        sessionId: conversationId,
        imageAspectRatio: ctx.settings.imageAspectRatio,
        toolImagePolicy: ctx.toolImagePolicy,
        answerReview: answerReview,
        // PR 4: only the main conversation may run pure-read subagents from
        // one round in parallel. AI Team, Answer Review and the subagent's own
        // loop keep the kernel default (null = fully serial), and a ceiling of
        // 1 short-circuits every call to the historical behaviour.
        options: stream_ctrl.AgentLoopOptions(
          canRunConcurrently: (call) =>
              generationController.canRunSubagentCallConcurrently(
                call,
                settings: ctx.settings,
                launch: ctx.subagentLaunch,
                conversationId: state.conversationId,
              ),
        ),
        // P1-4: helper tokens ride the terminal's totalTokens; helper usage
        // carries cost/provenance through the same release path.
        subagentTokens: ctx.subagentUsage == null
            ? null
            : () => ctx.subagentUsage!.tokens,
        subagentUsage: ctx.subagentUsage == null
            ? null
            : () => ctx.subagentUsage!.usage,
      );

      await _conversationStreams[conversationId]?.cancel();
      late final StreamSubscription<ChatStreamChunk> sub;
      sub = stream.listen(
        null,
        onError: (e) {
          unawaited(
            _guardStreamTask(
              () => _handleStreamError(e, state),
              state,
              routeToStreamError: false,
            ),
          );
        },
        onDone: () {
          unawaited(_guardStreamTask(() => _handleStreamDone(state), state));
        },
        cancelOnError: true,
      );
      sub.onData((chunk) {
        sub.pause();
        unawaited(_handleStreamData(chunk, state, sub));
      });
      _conversationStreams[conversationId] = sub;
    } catch (e) {
      await _handleStreamError(e, state);
    }
  }

  // ============================================================================
  // AI Team (Mixture of Agents) Execution
  // ============================================================================

  /// Execute AI Team generation: run proposers sequentially, then aggregate.
  Future<void> _executeAiTeamGeneration(
    stream_ctrl.GenerationContext ctx,
    AiTeamConfig aiTeamConfig,
  ) async {
    final conversationId = ctx.assistantMessage.conversationId;
    // Turn queue: mark the whole team run (proposers + aggregator) so the
    // steering drain and queue dispatch stay disabled until it settles (F6).
    _aiTeamActiveConversationId = conversationId;
    try {
      await _runAiTeamGeneration(ctx, aiTeamConfig);
    } finally {
      if (_aiTeamActiveConversationId == conversationId) {
        _aiTeamActiveConversationId = null;
      }
      // The terminal during the run was vetoed by the team gate; wake the
      // queue now that the run is over.
      notifyTurnEnded(conversationId);
    }
  }

  Future<void> _runAiTeamGeneration(
    stream_ctrl.GenerationContext ctx,
    AiTeamConfig aiTeamConfig,
  ) async {
    final conversationId = ctx.assistantMessage.conversationId;
    final messageId = ctx.assistantMessage.id;
    final baseApiMessages = ctx.apiMessages;
    final l10n = AppLocalizations.of(contextProvider)!;

    final isChain = aiTeamConfig.mode == AiTeamMode.chain;

    // Resolve effective prompts: built-in default or user-customized
    final effectiveProposalPrompt = aiTeamConfig.useDefaultProposalPrompt
        ? AiTeamConfigDefaults.defaultProposalPrompt
        : aiTeamConfig.proposalSystemPrompt;
    final effectiveAggregatorPrompt = aiTeamConfig.useDefaultAggregatorPrompt
        ? AiTeamConfigDefaults.defaultAggregatorPrompt
        : aiTeamConfig.aggregatorSystemPrompt;

    final effectiveChainProposerPrompt =
        aiTeamConfig.useDefaultChainProposerPrompt
        ? AiTeamConfigDefaults.defaultChainProposerPrompt
        : aiTeamConfig.chainProposerSystemPrompt;
    final effectiveChainCriticPrompt = aiTeamConfig.useDefaultChainCriticPrompt
        ? AiTeamConfigDefaults.defaultChainCriticPrompt
        : aiTeamConfig.chainCriticSystemPrompt;
    final effectiveChainAggregatorPrompt =
        aiTeamConfig.useDefaultChainAggregatorPrompt
        ? AiTeamConfigDefaults.defaultChainAggregatorPrompt
        : aiTeamConfig.chainAggregatorSystemPrompt;

    _aiTeamCancelled = false;
    _aiTeamInProposalPhase = true;

    // Throttle timestamp for reasoning updates during proposer streaming
    DateTime? lastReasoningUpdate;

    // Isolate proposer/critic tool calls from the aggregator's assistant
    // message id so intermediate tool_events, diffs, image previews, and
    // pending approval cards do not leak onto the final message or pollute
    // cross-turn replay (mirrors SubagentRunner).
    // P0: AI Team does not use image generation (no cost owner + the proposer
    // has no message card to attach a preview to). Drop the definition here and
    // keep the handler flag as a second line of defense.
    final aiTeamToolDefs = <Map<String, dynamic>>[
      for (final def in ctx.toolDefs)
        if (((def['function'] as Map?)?['name'] ?? '').toString() !=
            GenerateImageTool.name)
          def,
    ];
    final ToolCallHandler? proposerOnToolCall = aiTeamToolDefs.isNotEmpty
        ? generationController.buildToolCallHandler(
            ctx.settings,
            ctx.assistant,
            conversationId: conversationId,
            messageId: null,
            workspacePath: ctx.workspacePath,
            subagentContext: ctx.subagentLaunch?.withoutParentContext(),
            allowImageGeneration: false,
          )
        : null;

    // Run proposers sequentially
    final List<AiTeamStepOutput> stepOutputs = [];
    final activeChainModels = isChain ? aiTeamConfig.activeChainModels : [];
    final activeProposers = isChain
        ? activeChainModels
        : aiTeamConfig.activeProposers;
    final totalSteps = activeProposers.length;

    for (var idx = 0; idx < totalSteps; idx++) {
      final slot = activeProposers[idx];
      if (_aiTeamCancelled) break;

      // Labeling and Progress Text
      String label;
      String progressText;
      if (isChain) {
        if (idx == 0) {
          label = l10n.aiTeamProposerModels;
          progressText = l10n.aiTeamProposalInProgress(1, 1);
        } else {
          label = l10n.aiTeamCriticLabel(idx);
          try {
            progressText = l10n.aiTeamCriticInProgress(idx, totalSteps - 1);
          } catch (_) {
            progressText = 'AI Team running… Critic $idx/${totalSteps - 1}';
          }
        }
      } else {
        label = l10n.aiTeamProposalLabel(idx + 1);
        progressText = l10n.aiTeamProposalInProgress(idx + 1, totalSteps);
      }

      // Push progress text to streaming UI
      streamController.streamingContentNotifier.updateContent(
        messageId,
        progressText,
        0,
      );
      // Sync pending stream content so the throttle timer doesn't overwrite with stale data
      // from a previous proposer
      streamController.setPendingStreamContent(messageId, progressText);

      // Build message list for this step
      List<Map<String, dynamic>> stepMessages;
      if (isChain) {
        if (idx == 0) {
          stepMessages = AiTeamMessageBuilder.cloneForProposer(
            baseApiMessages,
            effectiveChainProposerPrompt,
          );
        } else {
          final criticWindow = aiTeamConfig.shareToolResults
              ? await _resolveAiTeamTargetContextWindow(
                  ctx.settings,
                  slot.providerKey,
                  slot.modelId,
                )
              : null;
          stepMessages = AiTeamMessageBuilder.buildChainCriticMessages(
            baseApiMessages: baseApiMessages,
            steps: stepOutputs,
            criticPrompt: effectiveChainCriticPrompt,
            shareToolResults: aiTeamConfig.shareToolResults,
            targetContextWindowTokens: criticWindow,
          );
        }
      } else {
        stepMessages = AiTeamMessageBuilder.cloneForProposer(
          baseApiMessages,
          effectiveProposalPrompt,
        );
      }

      final propConfig = ctx.settings.getProviderConfig(slot.providerKey);

      // Check if proposer model supports reasoning
      final propSupportsReasoning = _isReasoningModel(
        slot.providerKey,
        slot.modelId,
      );
      final propBudget = propSupportsReasoning
          ? (ctx.assistant?.thinkingBudget ?? ctx.settings.thinkingBudget)
          : 0;

      final stepToolImagePolicy = ctx.toolImagePolicy == null
          ? null
          : ToolImagePolicy(
              workspaceRoot: ctx.toolImagePolicy!.workspaceRoot,
              enabled: ctx.toolImagePolicy!.enabled,
              extraAllowedRoots: ctx.toolImagePolicy!.extraAllowedRoots,
              maxRawBytes: ctx.toolImagePolicy!.maxRawBytes,
            );

      AiTeamStepOutput stepOutput;
      try {
        stepOutput = await _runProposerSilent(
          conversationId: conversationId,
          providerKey: slot.providerKey,
          config: propConfig,
          modelId: slot.modelId,
          label: label,
          apiMessages: stepMessages,
          userImagePaths: ctx.userImagePaths,
          thinkingBudget: propBudget,
          temperature: ctx.assistant?.temperature,
          topP: ctx.assistant?.topP,
          maxTokens: ctx.assistant?.maxTokens,
          tools: aiTeamToolDefs.isEmpty ? null : aiTeamToolDefs,
          onToolCall: proposerOnToolCall,
          extraHeaders: ctx.extraHeaders,
          extraBody: ctx.extraBody,
          streamOutput: ctx.streamOutput,
          toolImagePolicy: stepToolImagePolicy,
          onPartialContent: ctx.streamOutput
              ? (content, reasoning, reasoningStartAt) {
                  // Push streaming content to main content area (throttled 60ms)
                  if (content.isNotEmpty) {
                    streamController.scheduleThrottledUpdate(
                      messageId,
                      conversationId,
                      content,
                      totalTokens: 0,
                      updateMessageInList: (id, c, tokens) {
                        onContentUpdated?.call(id, c, tokens);
                      },
                    );
                  }
                  // Push reasoning (throttled to ~60ms)
                  if (reasoning.isNotEmpty) {
                    final now = DateTime.now();
                    if (lastReasoningUpdate == null ||
                        now.difference(lastReasoningUpdate!) >=
                            const Duration(milliseconds: 60)) {
                      lastReasoningUpdate = now;
                      streamController.streamingContentNotifier.updateReasoning(
                        messageId,
                        reasoningText: reasoning,
                        reasoningStartAt: reasoningStartAt,
                      );
                    }
                  }
                }
              : null,
        );
      } catch (e) {
        // I1: Per-proposer error — skip, continue
        stepOutput = AiTeamStepOutput(
          providerKey: slot.providerKey,
          modelId: slot.modelId,
          label: label,
          content: '',
          reasoning: '',
          uiToolCalls: const [],
          evidenceCalls: const [],
        );
      }

      stepOutputs.add(stepOutput);

      // Push partial proposals to streaming UI for real-time display
      final partialJson = jsonEncode([
        for (final s in stepOutputs) s.toPersistedProposalJson(),
      ]);
      streamController.streamingContentNotifier.updateProposals(
        messageId,
        partialJson,
      );
      await chatService.updateMessageSilent(
        messageId,
        aiTeamProposalsJson: partialJson,
      );
      final mIdx = _messages.indexWhere((m) => m.id == messageId);
      if (mIdx != -1) {
        _messages[mIdx] = _messages[mIdx].copyWith(
          aiTeamProposalsJson: partialJson,
        );
      }
    }

    // Proposers/critics are helpers: their tokens belong to the message's
    // total (cost) but never to `promptTokens` — the context ring measures
    // the aggregator's prompt only (same contract as subagents, P1-4).
    // `AgentOrchestrator` releases one terminal per step, so each step's
    // usage is already its multi-round cumulative total.
    final proposerTokens = aiTeamProposerTokens(stepOutputs);
    final proposerUsage = aiTeamProposerUsage(stepOutputs);

    _aiTeamInProposalPhase = false;

    // Clear progress text before aggregator starts
    streamController.streamingContentNotifier.updateContent(messageId, '', 0);
    // Clear pending stream content so throttle timer doesn't push stale proposer content
    streamController.setPendingStreamContent(messageId, '');

    // If cancelled or all proposals empty, show stopped
    if (_aiTeamCancelled ||
        stepOutputs.every((s) => s.content.trim().isEmpty)) {
      final helperTokens = ctx.subagentUsage?.tokens ?? 0;
      final helperUsage = ctx.subagentUsage?.usage;
      var stoppedUsage = MessageUsage.accumulate(proposerUsage, helperUsage);
      if (helperTokens > 0 && helperUsage == null) {
        stoppedUsage = MessageUsage.accumulate(
          stoppedUsage,
          MessageUsage.unknown(),
        );
      }
      await _handleAiTeamStopped(
        ctx.assistantMessage,
        stepOutputs,
        // Proposer-spawned subagents report into ctx.subagentUsage (not into
        // any step's usage); on the stopped path no aggregator terminal ever
        // folds them, so add them here. Never do this on the success path.
        totalTokens: proposerTokens + helperTokens,
        usage: stoppedUsage,
      );
      return;
    }

    final aggWindow = aiTeamConfig.shareToolResults
        ? await _resolveAiTeamTargetContextWindow(
            ctx.settings,
            ctx.providerKey,
            ctx.modelId,
          )
        : null;

    // Build aggregator apiMessages with proposals (and optional tool evidence) injected
    final aggMessages = isChain
        ? AiTeamMessageBuilder.buildChainAggregatorMessages(
            baseApiMessages: baseApiMessages,
            steps: stepOutputs,
            criticPrompt: effectiveChainCriticPrompt,
            aggregatorPrompt: effectiveChainAggregatorPrompt,
            shareToolResults: aiTeamConfig.shareToolResults,
            targetContextWindowTokens: aggWindow,
          )
        : AiTeamMessageBuilder.buildParallelAggregatorMessages(
            baseApiMessages: baseApiMessages,
            proposals: stepOutputs,
            aggregatorSystemPrompt: effectiveAggregatorPrompt,
            aggregatorUserPrompt: l10n.aiTeamAggregatorUserPrompt,
            shareToolResults: aiTeamConfig.shareToolResults,
            targetContextWindowTokens: aggWindow,
          );

    // Store pending proposals for persistence after aggregator finishes
    _aiTeamPendingProposals[messageId] = jsonEncode([
      for (final s in stepOutputs) s.toPersistedProposalJson(),
    ]);

    // Build aggregator context (aggregator can also use tools)
    final aggCtx = stream_ctrl.GenerationContext(
      assistantMessage: ctx.assistantMessage,
      apiMessages: aggMessages,
      userImagePaths: ctx.userImagePaths,
      providerKey: ctx.providerKey,
      modelId: ctx.modelId,
      assistant: ctx.assistant,
      settings: ctx.settings,
      config: ctx.config,
      toolDefs: aiTeamToolDefs,
      onToolCall: ctx.onToolCall == null
          ? null
          : (name, args, {String? toolCallId}) {
              if (name == GenerateImageTool.name) {
                return Future<String>.value(
                  jsonEncode(<String, dynamic>{
                    'type': 'tool_error',
                    'error': 'tool_not_allowed',
                    'message':
                        'Image generation is not available in AI Team. Tell the '
                        'user to run the request in a normal chat instead.',
                    'tool': name,
                  }),
                );
              }
              return ctx.onToolCall!(name, args, toolCallId: toolCallId);
            },
      extraHeaders: ctx.extraHeaders,
      extraBody: ctx.extraBody,
      supportsReasoning: ctx.supportsReasoning,
      enableReasoning: ctx.enableReasoning,
      streamOutput: ctx.streamOutput,
      generateTitleOnFinish: ctx.generateTitleOnFinish,
      toolImagePolicy: ctx.toolImagePolicy,
      subagentUsage: ctx.subagentUsage,
      workspacePath: ctx.workspacePath,
      subagentLaunch: ctx.subagentLaunch,
    );

    // Fold the proposal phase into the same helper-token bucket the aggregator
    // terminal reports (`subagentTokens`); prompt and cache watermarks stay
    // untouched.
    ctx.subagentUsage?.addWithUsage(proposerTokens, proposerUsage);

    // Execute aggregator generation (standard flow, subscription registered in _conversationStreams per K1)
    await _executeGeneration(
      aggCtx,
      enableAnswerReview: false,
      activateSteering: false,
    );
  }

  Future<int?> _resolveAiTeamTargetContextWindow(
    SettingsProvider settings,
    String providerKey,
    String modelId,
  ) async {
    try {
      final cfg = settings.getProviderConfig(providerKey);
      final overrides = cfg.modelOverrides[modelId];
      final learned = await LearnedContextWindows.lookup(providerKey, modelId);
      return resolveContextWindowTokens(
        modelId,
        userOverride: ModelRegistry.parseIntOverride(
          overrides?['contextWindow'],
        ),
        learned: learned,
        providerId: cfg.catalogProviderId,
        host: cfg.catalogHost,
      );
    } catch (_) {
      return null;
    }
  }

  /// Run a single proposer silently (no UI push), returning [AiTeamStepOutput]
  /// with final-round content, accumulated reasoning, UI tool calls, and
  /// in-memory tool evidence.
  /// R1: Uses Future.any to race stream completion vs cancel signal to prevent deadlock.
  /// [onPartialContent]: optional callback fired (unthrottled) on each chunk with current
  /// buffered content and reasoning. The caller is responsible for throttling UI updates.
  Future<AiTeamStepOutput> _runProposerSilent({
    required String conversationId,
    required String providerKey,
    required dynamic config,
    required String modelId,
    required String label,
    required List<Map<String, dynamic>> apiMessages,
    required List<String> userImagePaths,
    required int thinkingBudget,
    double? temperature,
    double? topP,
    int? maxTokens,
    List<Map<String, dynamic>>? tools,
    ToolCallHandler? onToolCall,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    required bool streamOutput,
    ToolImagePolicy? toolImagePolicy,
    void Function(String content, String reasoning, DateTime? reasoningStartAt)?
    onPartialContent,
  }) async {
    final completer = Completer<AiTeamStepOutput>();
    final accumulator = AiTeamStepAccumulator();
    _aiTeamCancelCompleter = Completer<void>();

    // P0-3: proposers run through the kernel driver; the transport is
    // single-round only and no longer executes tools itself.
    final stream = _agentOrchestrator.run(
      config: config,
      modelId: modelId,
      messages: apiMessages,
      userImagePaths: userImagePaths,
      thinkingBudget: thinkingBudget,
      temperature: temperature,
      topP: topP,
      maxTokens: maxTokens,
      tools: tools,
      onToolCall: onToolCall,
      extraHeaders: extraHeaders,
      extraBody: extraBody,
      streamOutput: streamOutput,
      requestId: '${conversationId}_proposer',
      sessionId: conversationId,
      toolImagePolicy: toolImagePolicy,
    );

    final proposerSub = stream.listen(
      (chunk) {
        accumulator.addChunk(chunk);
        // Push partial content to caller for real-time UI display
        if (onPartialContent != null) {
          final liveContent = accumulator.liveContent;
          final liveReasoning = accumulator.liveReasoning;
          if (liveContent.isNotEmpty || liveReasoning.isNotEmpty) {
            onPartialContent(
              liveContent,
              liveReasoning,
              accumulator.reasoningStartAt,
            );
          }
        }
      },
      onError: (e) {
        if (!completer.isCompleted) {
          completer.completeError(e);
        }
      },
      onDone: () {
        if (!completer.isCompleted) {
          completer.complete(
            accumulator.buildOutput(
              providerKey: providerKey,
              modelId: modelId,
              label: label,
            ),
          );
        }
      },
      cancelOnError: true,
    );
    _aiTeamProposerSub = proposerSub;

    // R1: Race stream completion vs cancel signal to prevent deadlock
    try {
      final result = await Future.any([
        completer.future,
        _aiTeamCancelCompleter!.future.then(
          (_) => AiTeamStepOutput(
            usage: accumulator.usage,
            providerKey: providerKey,
            modelId: modelId,
            label: label,
            content: '',
            reasoning: '',
            uiToolCalls: const [],
            evidenceCalls: const [],
          ),
        ),
      ]);
      return result;
    } finally {
      await proposerSub.cancel();
      _aiTeamProposerSub = null;
    }
  }

  /// Handle AI Team stopped (cancelled or all proposals failed).
  /// R5: Persists partial proposals if any non-empty content exists.
  ///
  /// [totalTokens] is the honest spend of the stopped run: proposer/critic
  /// step usage plus helper tokens. The aggregation phase never ran, so the
  /// caller owns that sum; do NOT pass helper tokens here on the success
  /// path — the aggregator terminal already folds them (double count).
  Future<void> _handleAiTeamStopped(
    ChatMessage assistantMessage,
    List<AiTeamStepOutput> steps, {
    int totalTokens = 0,
    MessageUsage? usage,
  }) async {
    const l10nReason = 'AI Team stopped';

    // R5: Persist partial proposals if any non-empty
    String? proposalsJson;
    final hasNonEmpty = steps.any(
      (s) =>
          s.content.trim().isNotEmpty ||
          s.reasoning.trim().isNotEmpty ||
          s.uiToolCalls.isNotEmpty,
    );
    if (hasNonEmpty) {
      proposalsJson = jsonEncode([
        for (final s in steps) s.toPersistedProposalJson(),
      ]);
    }
    _aiTeamPendingProposals.remove(assistantMessage.id);

    streamController.markStreamingEnded(assistantMessage.id);
    // Cancel the proposer-phase throttle timer to prevent it from
    // overwriting message.content after cancel (Bug Fix 2)
    streamController.cleanupTimers(assistantMessage.id);
    await chatService.updateMessage(
      assistantMessage.id,
      content: l10nReason,
      // A stopped team still spent the proposers' tokens; keep the honest
      // total so the message stats do not fall back to a text estimate.
      totalTokens: totalTokens > 0 ? totalTokens : null,
      isStreaming: false,
      aiTeamProposalsJson: proposalsJson,
      usageMeta: usage,
    );

    final idx = _messages.indexWhere((m) => m.id == assistantMessage.id);
    if (idx != -1) {
      _messages[idx] = _messages[idx].copyWith(
        content: l10nReason,
        totalTokens: totalTokens > 0 ? totalTokens : null,
        isStreaming: false,
        aiTeamProposalsJson: proposalsJson,
        usageMetaJson: usage == null
            ? _messages[idx].usageMetaJson
            : jsonEncode(usage.toJson()),
      );
      onMessagesChanged?.call();
    }
    // Turn queue: AI Team never steers (F6/R18); abandon defensively so a
    // stale mailbox cannot leak into the next turn.
    await _settleTurnMailbox(
      assistantMessage.conversationId,
      pauseQueue: false,
      expectedOwner: assistantMessage.id,
    );
    _setConversationLoading(assistantMessage.conversationId, false);
    onStreamFinished?.call();
    notifyTurnEnded(assistantMessage.conversationId);
  }

  Future<void> _handleStreamData(
    ChatStreamChunk chunk,
    stream_ctrl.StreamingState state,
    StreamSubscription<ChatStreamChunk> sub,
  ) async {
    try {
      await _handleStreamChunk(chunk, state);
    } catch (e) {
      await _guardStreamTask(
        () => _handleStreamError(e, state),
        state,
        routeToStreamError: false,
      );
    } finally {
      try {
        sub.resume();
      } catch (_) {}
    }
  }

  Future<void> _guardStreamTask(
    Future<void> Function() task,
    stream_ctrl.StreamingState state, {
    bool routeToStreamError = true,
  }) async {
    try {
      await task();
    } catch (e) {
      if (!routeToStreamError) return;
      try {
        await _handleStreamError(e, state);
      } catch (_) {}
    }
  }

  // ============================================================================
  // Stream Chunk Handlers
  // ============================================================================

  /// Dispatch stream chunk to appropriate handler.
  Future<void> _handleStreamChunk(
    ChatStreamChunk chunk,
    stream_ctrl.StreamingState state,
  ) async {
    // Retry / silent-interrupt status chunk. Surfaces a "正在重試 1/3…"
    // snackbar to the user, and clears any partial content the previous
    // attempt had pushed to the UI so the new attempt's content starts
    // from a blank slate (avoids the "double text" visual glitch when
    // the second attempt streams overlapping content).
    if (chunk.errorKind != null && chunk.attempt != null) {
      // Stash the retry attempt on StreamingState so the message
      // bubble can render a live "重試中… 1/3" indicator alongside
      // (or in lieu of) the snackbar. Snackbars are easy to miss
      // when the terminal error replaces them within seconds.
      state.retryAttempt = chunk.attempt;
      state.retriesExhausted = false;
      // Push the retry status to the streaming notifier *before*
      // clearing the partial content, so the message bubble can
      // briefly show the indicator plus a faint preview of the
      // previous attempt's content (this is intentional — it makes
      // it obvious to the user that the system already tried once).
      streamController.streamingContentNotifier.updateRetryStatus(
        state.messageId,
        stream_ctrl.RetryStatus(
          attempt: chunk.attempt!,
          maxAttempts: chunk.maxAttempts ?? 3,
          isSilentInterrupt: chunk.errorKind == 'silent_interrupt_retry',
        ),
      );
      onStreamRetry?.call(
        chunk.attempt!,
        chunk.maxAttempts ?? 3,
        chunk.errorKind!,
        state.conversationId,
      );
      _resetStreamForRetry(state);
      return;
    }

    // Answer Review v1 status chunk (reviewing / revising /
    // revision_failed). Routed away from the content accumulator — status
    // chunks never carry content (§9.3).
    if (chunk.reviewPhase != null) {
      await _handleReviewPhaseChunk(chunk, state);
      return;
    }

    // Tool-image send statuses are UI-only metadata; they never carry content
    // or tool results, so handle them as a standalone chunk.
    if ((chunk.toolImageStatuses ?? const []).isNotEmpty) {
      await _handleToolImageStatusesChunk(chunk, state);
      return;
    }

    final chunkContent = chunk.content.isNotEmpty
        ? streamController.captureGeminiThoughtSignature(
            chunk.content,
            state.messageId,
          )
        : '';

    // Handle reasoning
    if ((chunk.reasoning ?? '').isNotEmpty && state.ctx.supportsReasoning) {
      await _handleReasoningChunk(chunk, state);
    }

    // Handle tool calls
    if ((chunk.toolCalls ?? const []).isNotEmpty) {
      await _handleToolCallsChunk(chunk, state);
    }

    // Handle tool results
    if ((chunk.toolResults ?? const []).isNotEmpty) {
      await _handleToolResultsChunk(chunk, state);
    }

    // P0-5: a soft stop (max steps / token budget) surfaces as a localized
    // footnote on the finished bubble so the user understands the run ended
    // by policy, not by failure, and can continue with another message.
    if ((chunk.softStopReason ?? '').isNotEmpty) {
      state.softStopReason = chunk.softStopReason;
    }

    // Handle finish or content
    if (chunk.isDone) {
      await _handleStreamFinish(chunk, state, chunkContent);
    } else {
      await _handleContentChunk(chunk, state, chunkContent);
    }
  }

  /// Answer Review v2 status chunk handler: updates the review card and, on
  /// `revising`, backs up the draft while keeping it visible until the final
  /// `replaceContent` chunk arrives. Usage / totalTokens / tool cards are
  /// intentionally untouched.
  Future<void> _handleReviewPhaseChunk(
    ChatStreamChunk chunk,
    stream_ctrl.StreamingState state,
  ) async {
    final phase = chunk.reviewPhase!;
    final messageId = state.messageId;
    final notifier = streamController.streamingContentNotifier;
    switch (phase) {
      case kReviewPhaseReviewing:
        final draft = _transformAssistantContent(state);
        state.answerReview.beginReviewing(
          draft: draft,
          at: DateTime.now(),
          report: chunk.reviewReport,
        );
        notifier.updateAnswerReview(
          messageId,
          phase: AnswerReviewPhase.reviewing,
          report: chunk.reviewReport,
          draft: draft,
        );
        await _persistAnswerReview(
          state,
          status: kPartStatusPending,
          report: chunk.reviewReport ?? const AnswerReviewReport(),
          draft: draft,
        );
        break;
      case kReviewPhaseReviewed:
        final report = chunk.reviewReport ?? state.answerReview.report;
        if (report == null) break;
        state.answerReview.applyReport(report);
        notifier.updateAnswerReview(
          messageId,
          phase: report.phase,
          report: report,
          draft: state.answerReview.draftForCard,
        );
        await _persistAnswerReview(
          state,
          status: _reviewStatusForPhase(report.phase),
          report: report,
        );
        break;
      case kReviewPhaseRevising:
        // Back up the draft BEFORE entering revision so cancel / error can
        // still restore what the user saw. Answer Review v2 (R2): keep the
        // existing draft visible on screen until the atomic replacement chunk
        // arrives (never blank the bubble or flash raw SEARCH/REPLACE markers).
        state.answerReview.beginRevision(state.fullContentRaw);
        final revisingReport = (chunk.reviewReport ?? state.answerReview.report)
            ?.copyWith(phase: AnswerReviewPhase.revising, reviewed: false);
        if (revisingReport != null) {
          state.answerReview.applyReport(revisingReport);
          notifier.updateAnswerReview(
            messageId,
            phase: AnswerReviewPhase.revising,
            report: revisingReport,
            draft: state.answerReview.draftForCard,
          );
          await _persistAnswerReview(
            state,
            status: kPartStatusPending,
            report: revisingReport,
          );
        }
        break;
      case kReviewPhaseRevisionFailed:
        final report = chunk.reviewReport ?? state.answerReview.report;
        state.answerReview.markRevisionFailed(report);
        notifier.updateAnswerReview(
          messageId,
          phase: AnswerReviewPhase.revisionFailed,
          report: report,
          draft: state.answerReview.draftForCard,
        );
        if (report != null) {
          await _persistAnswerReview(
            state,
            status: kPartStatusInterrupted,
            report: report,
          );
        }
        break;
    }
  }

  String _reviewStatusForPhase(String phase) => switch (phase) {
    AnswerReviewPhase.passed ||
    AnswerReviewPhase.revised => kPartStatusCompleted,
    AnswerReviewPhase.reviewing ||
    AnswerReviewPhase.revising => kPartStatusPending,
    _ => kPartStatusInterrupted,
  };

  /// Best-effort persistence for the review card. A failure must never block
  /// the answer from finishing; the live card remains usable.
  Future<void> _persistAnswerReview(
    stream_ctrl.StreamingState state, {
    required String status,
    required AnswerReviewReport report,
    String? draft,
  }) async {
    try {
      await chatService.upsertAnswerReview(
        messageId: state.messageId,
        report: report,
        status: status,
        draft: draft,
      );
      final record = chatService.getAnswerReview(state.messageId);
      if (record != null) {
        streamController.setAnswerReview(state.messageId, record);
      }
    } catch (e) {
      FlutterLogger.log(
        'answer_review.persist_failed messageId=${state.messageId} error=$e',
        tag: 'answer_review',
      );
    }
  }

  /// Close a review card whose run was cancelled / errored / lost its
  /// terminal. Persists `interrupted` and clears the live phase without
  /// touching the answer content (the caller owns the draft restore).
  Future<void> _finalizeReviewOnAbort(
    stream_ctrl.StreamingState state, {
    required bool cancelled,
  }) async {
    final existing = state.answerReview.report;
    if (state.answerReview.phase == null && existing == null) {
      _activeStreamStates.remove(state.messageId);
      return;
    }
    // A late error/onDone/cancel must never downgrade a review that already
    // reached a terminal phase (the answer was delivered and persisted).
    if (existing?.isTerminal == true) {
      _activeStreamStates.remove(state.messageId);
      return;
    }

    final restoredAfterRevision =
        !cancelled &&
        state.answerReview.phase == AnswerReviewPhase.revisionFailed;
    if (cancelled) {
      state.answerReview.markCancelled();
    } else if (restoredAfterRevision && existing != null) {
      // The stream ended after `takeDraftForRestore()`: keep the semantic
      // "revision failed, original kept" state instead of a generic abort.
      state.answerReview.applyReport(
        existing.copyWith(
          phase: AnswerReviewPhase.revisionFailed,
          reviewed: false,
          failReason: existing.failReason ?? 'revision_failed',
          finishedAtMs: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    } else {
      state.answerReview.markInterrupted();
    }
    final report = state.answerReview.report;
    if (report != null) {
      await _persistAnswerReview(
        state,
        status: kPartStatusInterrupted,
        report: report,
        draft: state.answerReview.draftForCard,
      );
      streamController.streamingContentNotifier.updateAnswerReview(
        state.messageId,
        clearPhase: true,
        report: report,
        draft: state.answerReview.draftForCard,
      );
    }
    _activeStreamStates.remove(state.messageId);
  }

  /// Restore the backed-up draft when a run ends (done / error) mid-revision
  /// (§9.6). The normal terminal path clears the backup via `finish()` and
  /// needs no restore.
  void _restoreReviewDraftIfNeeded(stream_ctrl.StreamingState state) {
    if (!state.answerReview.needsDraftRestore) return;
    final draft = state.answerReview.takeDraftForRestore();
    state.fullContentRaw = draft;
    // Display the processed form (assistant regexes), keep the raw text in
    // `fullContentRaw` — `_finishStreaming` re-processes it for persistence.
    streamController.streamingContentNotifier.updateContent(
      state.messageId,
      _transformAssistantContent(state, draft),
      state.totalTokens,
    );
  }

  /// Reset the streaming UI / throttle state in preparation for a fresh
  /// L1 retry attempt. Called when a `transient_retry` /
  /// `silent_interrupt_retry` status chunk arrives so the next attempt's
  /// content appears on a blank bubble instead of being appended to the
  /// already-streamed text (which would look like duplicated output).
  ///
  /// Does NOT touch reasoning / tool state — those are scoped to a
  /// single attempt's response and will be re-emitted by the new
  /// attempt if the model decides to use them again.
  void _resetStreamForRetry(stream_ctrl.StreamingState state) {
    final messageId = state.messageId;
    // The retry regenerates the whole answer; a signature captured from the
    // failed attempt no longer matches the new text and must not be replayed.
    streamController.clearGeminiThoughtSignature(messageId);
    state.fullContentRaw = '';
    state.totalTokens = 0;
    state.usage = null;
    // Cancel the throttle timer for this message so the next attempt
    // re-creates it. Leaving the old timer running would race with the
    // new attempt's content writes.
    streamController.cancelThrottleTimer(messageId);
    // Push the empty state to the UI immediately so the bubble clears
    // before the new attempt's chunks start arriving.
    streamController.streamingContentNotifier.updateContent(messageId, '', 0);
  }

  /// Handle reasoning chunk from stream.
  Future<void> _handleReasoningChunk(
    ChatStreamChunk chunk,
    stream_ctrl.StreamingState state,
  ) async {
    await streamController.handleReasoningChunk(
      chunk,
      state,
      updateReasoningInDb:
          (
            String messageId, {
            String? reasoningText,
            DateTime? reasoningStartAt,
            DateTime? processStartedAt,
            String? reasoningSegmentsJson,
          }) async {
            // Use silent update during streaming to avoid UI rebuilds
            await chatService.updateMessageSilent(
              messageId,
              reasoningText: reasoningText,
              reasoningStartAt: reasoningStartAt,
              processStartedAt: processStartedAt,
              reasoningSegmentsJson: reasoningSegmentsJson,
            );
          },
    );
  }

  /// Handle tool calls chunk from stream.
  Future<void> _handleToolCallsChunk(
    ChatStreamChunk chunk,
    stream_ctrl.StreamingState state,
  ) async {
    await streamController.handleToolCallsChunk(
      chunk,
      state,
      // 過程收褶: a tool call can open the turn (tool-only models, tool-first
      // agent loops), so the process start anchor is persisted from here too.
      updateReasoningInDb:
          (String messageId, {DateTime? processStartedAt}) async {
            await chatService.updateMessageSilent(
              messageId,
              processStartedAt: processStartedAt,
            );
          },
      updateReasoningSegmentsInDb: (String messageId, String json) async {
        // Use silent update during streaming to avoid UI rebuilds
        await chatService.updateMessageSilent(
          messageId,
          reasoningSegmentsJson: json,
        );
      },
      setToolEventsInDb:
          (String messageId, List<Map<String, dynamic>> events) async {
            await chatService.setToolEvents(messageId, events);
          },
      getToolEventsFromDb: (String messageId) =>
          chatService.getToolEvents(messageId),
    );
  }

  /// Handle tool results chunk from stream.
  Future<void> _handleToolResultsChunk(
    ChatStreamChunk chunk,
    stream_ctrl.StreamingState state,
  ) async {
    await streamController.handleToolResultsChunk(
      chunk,
      state,
      upsertToolEventInDb:
          (
            String messageId, {
            required String id,
            required String name,
            required Map<String, dynamic> arguments,
            String? content,
          }) async {
            await chatService.upsertToolEvent(
              messageId,
              id: id,
              name: name,
              arguments: arguments,
              content: content,
              // P1-3 (2026-09-11): reasoning-echo fields are persisted at
              // tool-CALL time — stream_controller.handleToolCallsChunk
              // writes the round's assistantExtras onto the placeholder
              // event — and survive this result upsert through
              // ChatService.upsertToolEvent's existing-extras merge
              // (preservedToolEventExtraKeys). Tool-RESULT chunks never
              // carry assistantExtras; the v1.8 attempt read them here,
              // which was dead code and never persisted anything.
            );
          },
      // 過程收褶: persist the process-group end stamp when the last tool
      // result of a round closes the group (frozen header timer).
      updateReasoningInDb:
          (String messageId, {DateTime? processFinishedAt}) async {
            await chatService.updateMessageSilent(
              messageId,
              processFinishedAt: processFinishedAt,
            );
          },
      // UI-only extras (search provider trace) hydrate the live tool card.
      getToolEventsFromDb: (String messageId) =>
          chatService.getToolEvents(messageId),
    );
    // The tool event write completed inside the callback above; only now is
    // the tool-result boundary durable enough to advance the journal. The
    // journal writes immediately only when a pending card appears (or is
    // resolved); ordinary results are batched into onRoundEnd so a tool-heavy
    // round does not flush the box once per call.
    await state.agentJournal?.onToolResults();
  }

  /// Persist and render the send-time image statuses for this round.
  Future<void> _handleToolImageStatusesChunk(
    ChatStreamChunk chunk,
    stream_ctrl.StreamingState state,
  ) async {
    await streamController.handleToolImageStatusesChunk(
      chunk,
      state,
      upsertImageSendInDb: (messageId, toolCallId, imageSend) =>
          chatService.updateToolEventExtras(messageId, toolCallId, {
            'imageSend': imageSend,
          }),
    );
  }

  /// Handle content chunk from stream (non-done).
  Future<void> _handleContentChunk(
    ChatStreamChunk chunk,
    stream_ctrl.StreamingState state,
    String chunkContent,
  ) async {
    final messageId = state.messageId;
    final conversationId = state.conversationId;

    // Answer Review v1 (§9.4): while any review phase is active — revising,
    // and also the post-`revision_failed` draft restore — the DB and
    // `_messages` keep the original draft; only `fullContentRaw` and the
    // live notifier advance. A cancel / crash mid-revision therefore always
    // persists the draft, never a half-revised answer.
    final reviewPhaseActive = state.answerReview.phase != null;

    if (chunk.replaceContent) {
      // Fail-open draft restore (or defensive whole-text replacement):
      // replace instead of append, and reset the signature / throttle state
      // so the restored text is not polluted by revision-era captures.
      state.fullContentRaw = chunkContent;
      streamController.clearGeminiThoughtSignature(state.messageId);
      streamController.cancelThrottleTimer(state.messageId);
    } else {
      state.fullContentRaw += chunkContent;
    }
    // Clear the retry indicator as soon as the new attempt starts
    // streaming real content. Otherwise the "重試中… 1/3" badge would
    // persist on top of the response, confusing the user.
    if (state.retryAttempt != null) {
      state.retryAttempt = null;
      streamController.streamingContentNotifier.updateRetryStatus(
        messageId,
        null,
      );
    }
    if (chunk.totalTokens > 0) {
      state.totalTokens = chunk.totalTokens;
    }
    if (chunk.usage != null) {
      state.usage = (state.usage ?? const TokenUsage()).merge(chunk.usage!);
      state.totalTokens = state.usage!.totalTokens;
      final promptTokens = chunk.usage!.promptTokens;
      if (promptTokens > state.agentPromptTokens) {
        state.agentPromptTokens = promptTokens;
      }
      final usageMeta = state.usage?.toMessageUsage();
      if (usageMeta != null && !reviewPhaseActive) {
        final index = _messages.indexWhere((m) => m.id == state.messageId);
        if (index != -1) {
          _messages[index] = _messages[index].copyWith(
            usageMetaJson: jsonEncode(usageMeta.toJson()),
          );
        }
      }
    }

    String streamingProcessed = _transformAssistantContent(state);
    if (!reviewPhaseActive) {
      if (streamingProcessed.contains('data:image') &&
          streamingProcessed.contains('base64,')) {
        try {
          final sanitized =
              await MarkdownMediaSanitizer.replaceInlineBase64Images(
                streamingProcessed,
              );
          if (sanitized != streamingProcessed) {
            streamingProcessed = sanitized;
            state.fullContentRaw = sanitized;
          }
        } catch (e) {
          // ignore
        }
      }
      onScheduleImageSanitize?.call(
        messageId,
        streamingProcessed,
        immediate: true,
      );
      // Use silent update to avoid triggering ChatService.notifyListeners()
      // which would cause side_drawer and other widgets to rebuild
      await chatService.updateMessageSilent(
        messageId,
        content: streamingProcessed,
        totalTokens: state.totalTokens,
        promptTokens: state.usage?.promptTokens,
        completionTokens: state.usage?.completionTokens,
        cachedTokens: state.usage?.cachedTokens,
      );

      if (state.ctx.streamOutput &&
          _currentConversation?.id == conversationId) {
        final index = _messages.indexWhere((m) => m.id == messageId);
        if (index != -1) {
          _messages[index] = _messages[index].copyWith(
            content: streamingProcessed,
            totalTokens: state.totalTokens,
            promptTokens: state.usage?.promptTokens,
            completionTokens: state.usage?.completionTokens,
            cachedTokens: state.usage?.cachedTokens,
          );
          // NOTE: Do NOT call onMessagesChanged here!
          // Streaming content updates are handled by StreamingContentNotifier
          // via ValueListenableBuilder, which only rebuilds the streaming message widget.
          // Calling onMessagesChanged would trigger a full page rebuild and cause lag.
        }
      }
    }

    // End reasoning when content starts (never during the review phases —
    // the reasoning timeline belongs to the main run, not the rewrite).
    if (state.ctx.streamOutput &&
        chunkContent.isNotEmpty &&
        !reviewPhaseActive) {
      await _finishReasoningOnContent(state);
    }

    // Schedule throttled UI update via StreamController
    if (state.ctx.streamOutput) {
      if (reviewPhaseActive) {
        // Live notifier only: no throttle timer, no `onContentUpdated`
        // (conversation-list) writes during the revision (§9.4).
        streamController.streamingContentNotifier.updateContent(
          messageId,
          streamingProcessed,
          state.totalTokens,
        );
      } else {
        streamController.scheduleThrottledUpdate(
          messageId,
          conversationId,
          streamingProcessed,
          totalTokens: state.totalTokens,
          updateMessageInList: (id, content, tokens) {
            onContentUpdated?.call(id, content, tokens);
          },
        );
      }
    }
  }

  /// Finish reasoning segment when content starts arriving.
  Future<void> _finishReasoningOnContent(
    stream_ctrl.StreamingState state,
  ) async {
    await streamController.finishReasoningAndPersist(
      state.messageId,
      updateReasoningInDb:
          (
            String messageId, {
            String? reasoningText,
            DateTime? reasoningFinishedAt,
            DateTime? processFinishedAt,
            DateTime? processStartedAt,
            String? reasoningSegmentsJson,
          }) async {
            // Use silent update during streaming to avoid UI rebuilds
            await chatService.updateMessageSilent(
              messageId,
              reasoningText: reasoningText,
              reasoningFinishedAt: reasoningFinishedAt,
              processFinishedAt: processFinishedAt,
              processStartedAt: processStartedAt,
              reasoningSegmentsJson: reasoningSegmentsJson,
            );
          },
    );
  }

  /// Handle stream finish (isDone == true).
  Future<void> _handleStreamFinish(
    ChatStreamChunk chunk,
    stream_ctrl.StreamingState state,
    String chunkContent,
  ) async {
    final messageId = state.messageId;
    final conversationId = state.conversationId;

    if (chunkContent.isNotEmpty) {
      state.fullContentRaw += chunkContent;
    }

    // Don't finish if tools are still loading
    final hasLoadingTool =
        (streamController.toolParts[messageId]?.any((p) => p.loading) ?? false);
    if (hasLoadingTool) {
      return;
    }

    final terminalTotal = chunk.totalTokens;
    if (terminalTotal > 0) {
      state.totalTokens = math.max(state.totalTokens, terminalTotal);
    }
    if (chunk.usage != null) {
      final terminalUsage = chunk.usage!;
      final merged = (state.usage ?? const TokenUsage()).merge(terminalUsage);
      // The terminal chunk is authoritative for cost/provenance: a mixed-round
      // aggregate may be downgraded to `unknown`, and mergeSnapshot would
      // otherwise keep the previously-streamed known snapshot (fail-closed).
      state.usage = merged.withMessageUsage(
        terminalUsage.messageUsage ?? merged.messageUsage,
      );
      // TokenUsage.merge() recomputes totalTokens as prompt + completion.
      // The driver's terminal carries the multi-round cumulative (and, with
      // the answer review, the review-summed usage) — keep the largest of
      // the observed values instead of letting the merge shrink it (§9.5).
      state.totalTokens = math.max(
        math.max(state.totalTokens, terminalTotal),
        state.usage!.totalTokens,
      );
      final promptTokens = chunk.usage!.promptTokens;
      if (promptTokens > state.agentPromptTokens) {
        state.agentPromptTokens = promptTokens;
      }
      final usageMeta = state.usage?.toMessageUsage();
      if (usageMeta != null) {
        final index = _messages.indexWhere((m) => m.id == state.messageId);
        if (index != -1) {
          _messages[index] = _messages[index].copyWith(
            usageMetaJson: jsonEncode(usageMeta.toJson()),
          );
        }
      }
    }

    // Answer Review v1 (§9.5): fold the terminal's review outcome in and
    // persist the final card before the live state is torn down.
    // `reviewUsage` is the additive subset of `chunk.usage` — recorded for
    // display only, never re-added.
    final finalReport = chunk.reviewReport ?? state.answerReview.report;
    final normalizedReport =
        finalReport != null &&
            !AnswerReviewPhase.terminal.contains(finalReport.phase)
        ? finalReport.copyWith(
            phase: AnswerReviewPhase.interrupted,
            reviewed: false,
            failReason: finalReport.failReason ?? 'interrupted',
            finishedAtMs: DateTime.now().millisecondsSinceEpoch,
          )
        : finalReport;
    state.answerReview.finish(
      reviewed: chunk.reviewed,
      reviewTokens: chunk.reviewUsage?.totalTokens ?? 0,
      report: normalizedReport,
      finalPhase: normalizedReport?.phase,
    );
    state.reviewTokens = chunk.reviewUsage?.totalTokens ?? 0;
    if (normalizedReport != null) {
      await _persistAnswerReview(
        state,
        status: _reviewStatusForPhase(normalizedReport.phase),
        report: normalizedReport,
        draft: state.answerReview.draftForCard,
      );
      streamController.streamingContentNotifier.updateAnswerReview(
        messageId,
        clearPhase: true,
        report: normalizedReport,
        draft: state.answerReview.draftForCard,
      );
    } else {
      streamController.streamingContentNotifier.updateReviewPhase(
        messageId,
        null,
      );
    }
    _activeStreamStates.remove(messageId);

    // Turn queue (§3.5 B): a steering entry that was never drained (input
    // arrived during the final round / review window) is settled by keeping
    // `loading` true and starting a continuation segment immediately.
    final mailboxPending =
        steeringMailbox.hasPending(conversationId) &&
        steeringMailbox.ownerOf(conversationId) == messageId &&
        !isAiTeamRunActive(conversationId);
    final canContinue =
        mailboxPending && _currentConversation?.id == conversationId;

    await _finishStreaming(state, keepLoading: canContinue);
    await _finishRunJournal(state);

    // Handle buffered reasoning for non-streaming mode
    if (!state.ctx.streamOutput && state.bufferedReasoning.isNotEmpty) {
      final now = DateTime.now();
      final startAt = state.reasoningStartAt ?? now;
      await chatService.updateMessage(
        messageId,
        reasoningText: state.bufferedReasoning,
        reasoningStartAt: startAt,
        reasoningFinishedAt: now,
      );
      final autoCollapse = contextProvider
          .read<SettingsProvider>()
          .autoCollapseThinking;
      streamController.reasoning[messageId] = stream_ctrl.ReasoningData()
        ..text = state.bufferedReasoning
        ..startAt = startAt
        ..finishedAt = now
        ..expanded = !autoCollapse;
    }

    await _conversationStreams.remove(conversationId)?.cancel();

    // Ensure reasoning is finished
    final r = streamController.reasoning[messageId];
    if (r != null && r.finishedAt == null) {
      r.finishedAt = DateTime.now();
      await chatService.updateMessage(
        messageId,
        reasoningText: r.text,
        reasoningFinishedAt: r.finishedAt,
      );
    }

    if (canContinue) {
      final continued = await _continueSteeringSegment(state);
      if (!continued) {
        _setConversationLoading(conversationId, false);
        notifyTurnEnded(conversationId);
      }
    } else {
      if (mailboxPending) {
        // Switched away mid-turn: retract the echo and requeue the text.
        await _settleTurnMailbox(
          conversationId,
          pauseQueue: false,
          expectedOwner: messageId,
        );
      }
      steeringMailbox.deactivate(conversationId, messageId);
      notifyTurnEnded(conversationId);
    }

    // Notify for background notification if needed (after the continuation
    // decision so a steering continuation never reports an early finish).
    onStreamFinished?.call();
  }

  /// Finish streaming and persist final state.
  Future<void> _finishStreaming(
    stream_ctrl.StreamingState state, {
    bool generateTitle = true,
    bool keepLoading = false,
  }) async {
    final messageId = state.messageId;
    final conversationId = state.conversationId;

    // Mark streaming as ended to allow UI rebuilds again
    streamController.markStreamingEnded(messageId);

    // Clean up stream throttle timer and flush final content
    streamController.cleanupTimers(messageId);

    final shouldGenerateTitle =
        generateTitle && state.ctx.generateTitleOnFinish && !state.titleQueued;
    if (state.finishHandled) {
      if (shouldGenerateTitle) {
        state.titleQueued = true;
        onMaybeGenerateTitle?.call(conversationId);
      }
      return;
    }
    state.finishHandled = true;
    if (shouldGenerateTitle) {
      state.titleQueued = true;
    }

    // Replace extremely long inline base64 images with local files to avoid jank
    final processedContent = _transformAssistantContent(state);
    // P0-5: append the localized soft-stop footnote (max steps / token
    // budget) to the persisted bubble so the stop reason outlives the
    // session — same convention as the streamInterruptedNote on errors.
    var sanitizedContent =
        await MarkdownMediaSanitizer.replaceInlineBase64Images(
          processedContent,
        );
    final softStop = state.softStopReason;
    if (softStop != null && softStop.isNotEmpty) {
      final l10n = AppLocalizations.of(contextProvider);
      final note = softStop == 'max_steps'
          ? (l10n?.softStopMaxStepsNote ??
                'The run reached its step limit and stopped; send a message to continue.')
          : (l10n?.softStopTokenBudgetNote ??
                'The run reached its token budget and stopped; send a message to continue.');
      if (sanitizedContent.isNotEmpty) {
        sanitizedContent = '$sanitizedContent\n\n$note';
      } else {
        sanitizedContent = note;
      }
    }
    // Extract pending AI Team proposals for persistence
    final pendingProposals = _aiTeamPendingProposals.remove(messageId);
    final usageMeta = state.usage?.toMessageUsage();
    await chatService.updateMessage(
      messageId,
      content: sanitizedContent,
      totalTokens: state.totalTokens,
      promptTokens: state.usage?.promptTokens,
      completionTokens: state.usage?.completionTokens,
      cachedTokens: state.usage?.cachedTokens,
      isStreaming: false,
      aiTeamProposalsJson: pendingProposals,
      usageMeta: usageMeta,
    );

    final index = _messages.indexWhere((m) => m.id == messageId);
    if (index != -1) {
      _messages[index] = _messages[index].copyWith(
        content: sanitizedContent,
        totalTokens: state.totalTokens,
        promptTokens: state.usage?.promptTokens,
        completionTokens: state.usage?.completionTokens,
        cachedTokens: state.usage?.cachedTokens,
        isStreaming: false,
        aiTeamProposalsJson: pendingProposals,
        usageMetaJson: usageMeta == null
            ? _messages[index].usageMetaJson
            : jsonEncode(usageMeta.toJson()),
      );
      onMessagesChanged?.call();
    }
    // Turn queue (§3.5 B): a steering continuation keeps `loading` true across
    // the segment seam so the queue dispatch never fires in between (R11).
    if (!keepLoading) {
      _setConversationLoading(conversationId, false);
    }

    // Use unified reasoning completion method
    await streamController.finishReasoningAndPersist(
      messageId,
      updateReasoningInDb:
          (
            String messageId, {
            String? reasoningText,
            DateTime? reasoningFinishedAt,
            DateTime? processFinishedAt,
            DateTime? processStartedAt,
            String? reasoningSegmentsJson,
          }) async {
            await chatService.updateMessage(
              messageId,
              reasoningText: reasoningText,
              reasoningFinishedAt: reasoningFinishedAt,
              processFinishedAt: processFinishedAt,
              processStartedAt: processStartedAt,
              reasoningSegmentsJson: reasoningSegmentsJson,
            );
          },
    );

    if (shouldGenerateTitle) {
      onMaybeGenerateTitle?.call(conversationId);
    }

    // Trigger summary generation check (actual logic in HomeViewModel)
    onMaybeGenerateSummary?.call(conversationId);
  }

  /// Handle stream error.
  ///
  /// Preserves the partial content the user has already seen when a
  /// transient / silent-interrupt error has exhausted its retry budget:
  /// instead of overwriting the assistant bubble with the raw error
  /// string, we keep [StreamingState.fullContentRaw] and append a short
  /// note explaining why the stream stopped. For terminal (4xx, auth,
  /// parse) errors with no prior content, the legacy behaviour of
  /// showing the raw error text is preserved.
  Future<void> _handleStreamError(
    dynamic e,
    stream_ctrl.StreamingState state,
  ) async {
    final messageId = state.messageId;
    final conversationId = state.conversationId;
    // A deliberate stop must never paint an error bubble. The transport throws
    // [StreamCancelledException] when its backoff sleep is woken by
    // `cancelRequest`; `cancelStreaming` already finalized loading state and
    // the turn, so this handler only has to stop the streaming flags.
    if (e is StreamCancelledException) {
      streamController.markStreamingEnded(messageId);
      streamController.cleanupTimers(messageId);
      return;
    }
    // P2-2: the run ends in failure, not "reply ready" — recorded before the
    // loading flag clears (the terminal phase is computed at finish()).
    BackgroundRunMonitor.instance.markFailed(conversationId);
    final l10n = AppLocalizations.of(contextProvider);
    // Only an auth failure of this account may turn the turn into the recovery
    // flow. The classifier also covers the second-401 shape, which the wrapper
    // returns after marking the account (the transport then throws HttpException
    // rather than OAuthException) — see oauth_failure.dart (plan C3).
    final bool oauthLoginRequired = isOAuthLoginRequiredFailure(
      config: state.ctx.config,
      error: e,
      accountFlagged: oauthService.isLoginRequired(state.ctx.config.id),
    );
    // Never dump raw OAuth text (English, provider-shaped) into the bubble:
    // the recovery card under the message owns the sign-in UX (plan M4/C16).
    final String oauthNotice =
        l10n?.oauthChatRecoveryNotice ??
        'This turn stopped because the account needed to sign in again.';
    final bool oauthDisabled = e is OAuthDisabledException;
    final bool isOpenCode = isOpenCodeBaseUrl(state.ctx.config.baseUrl);
    final OpenCodeErrorKind openCodeErrorKind = isOpenCode
        ? classifyOpenCodeError(e)
        : OpenCodeErrorKind.none;
    final String? openCodeNotice = switch (openCodeErrorKind) {
      OpenCodeErrorKind.missingSession => l10n?.openCodeErrorMissingSession,
      OpenCodeErrorKind.freeTier => l10n?.openCodeErrorFreeTier,
      OpenCodeErrorKind.insufficientBalance =>
        l10n?.openCodeErrorInsufficientBalance,
      OpenCodeErrorKind.protocolUnsupported =>
        l10n?.openCodeErrorProtocolUnsupported,
      OpenCodeErrorKind.none => null,
    };
    // A request body over the 32 MiB ceiling never reached the provider.
    // Show a short localized action instead of the raw exception (which only
    // carries byte counts but is still not user-facing copy).
    final requestTooLargeText = e is ApiRequestTooLargeException
        ? (l10n?.apiRequestTooLarge ??
              'The request is too large. Remove some images or shorten the message.')
        : null;
    final mediaErrorText = responsesMediaErrorText(l10n, e);
    final errorText = oauthLoginRequired
        ? oauthNotice
        : oauthDisabled
        ? (l10n?.oauthDisabledNotice ?? e.toString())
        : (requestTooLargeText ??
              mediaErrorText ??
              openCodeNotice ??
              e.toString());
    final isRetriesExhausted =
        e is TransientStreamError && e.isRetriesExhausted;

    // Answer Review v1 (§9.6): restore the backed-up draft BEFORE the error
    // message is composed so the note is appended to the original answer,
    // not to a half-revised stream.
    _restoreReviewDraftIfNeeded(state);
    await _finalizeReviewOnAbort(state, cancelled: false);

    // Mark streaming as ended to allow UI rebuilds again
    streamController.markStreamingEnded(messageId);

    streamController.cleanupTimers(messageId);

    // Decide what to write into the message bubble. When the L1 retry
    // budget was spent and we have partial content, keep it; otherwise
    // fall back to the legacy behaviour (rawContent or errorText).
    final String displayContent;
    if (oauthLoginRequired) {
      // Both the message bubble and the card are driven by the failure; the
      // registry is keyed by message id and drives the card independently of
      // the (localizable) notice text.
      oauthRecoveryRegistry.markFailed(messageId);
      // Partial output is still billed and visible, so keep it and append the
      // recovery note; the card below the message carries the action.
      final partial = state.fullContentRaw.trimRight();
      displayContent = partial.isEmpty
          ? oauthNotice
          : '$partial\n\n$oauthNotice';
    } else if (state.fullContentRaw.isNotEmpty && requestTooLargeText != null) {
      // A follow-up round can cross the 32 MiB ceiling after the model has
      // already streamed part of the answer. Keep the partial text and append
      // the actionable notice instead of silently truncating it.
      displayContent =
          '${state.fullContentRaw.trimRight()}\n\n$requestTooLargeText';
    } else if (state.fullContentRaw.isNotEmpty && isRetriesExhausted) {
      // When retries are exhausted, the error is guaranteed to be a
      // [TransientStreamError] (the only path that flips
      // [isRetriesExhausted] to true).
      final attempts = (e as TransientStreamError).attempts;
      // Localised note via the ARB key. Fall back to a hard-coded
      // string if the ARB lookup fails (e.g. context has been
      // disposed by the time the error fires).
      final note = l10n != null
          ? '\n\n${l10n.streamInterruptedNote(attempts)}'
          : '\n\n(Connection interrupted after $attempts retries)';
      displayContent = state.fullContentRaw + note;
    } else {
      final rawContent = state.fullContentRaw.isNotEmpty
          ? state.fullContentRaw
          : errorText;
      final processed = _transformAssistantContent(state, rawContent);
      displayContent = processed.isNotEmpty ? processed : errorText;
    }

    // R2: Persist pending AI Team proposals on error
    final pendingProposals = _aiTeamPendingProposals.remove(messageId);
    final usageMeta = state.usage?.toMessageUsage();
    await chatService.updateMessage(
      messageId,
      content: displayContent,
      totalTokens: state.totalTokens,
      isStreaming: false,
      aiTeamProposalsJson: pendingProposals,
      usageMeta: usageMeta,
    );

    final index = _messages.indexWhere((m) => m.id == messageId);
    if (index != -1) {
      _messages[index] = _messages[index].copyWith(
        content: displayContent,
        isStreaming: false,
        totalTokens: state.totalTokens,
        aiTeamProposalsJson: pendingProposals,
        usageMetaJson: usageMeta == null
            ? _messages[index].usageMetaJson
            : jsonEncode(usageMeta.toJson()),
      );
      onMessagesChanged?.call();
    }

    // Turn queue (§3.5 F3/R14): retract steering echoes and put the texts
    // back on the queue head before loading clears; error does not pause the
    // queue (cooldown + double-failure pause own the retry policy).
    await _settleTurnMailbox(
      conversationId,
      pauseQueue: false,
      expectedOwner: messageId,
    );

    _setConversationLoading(conversationId, false);

    // Use unified reasoning completion method on error
    await streamController.finishReasoningAndPersist(
      messageId,
      updateReasoningInDb:
          (
            String messageId, {
            String? reasoningText,
            DateTime? reasoningFinishedAt,
            DateTime? processFinishedAt,
            DateTime? processStartedAt,
            String? reasoningSegmentsJson,
          }) async {
            await chatService.updateMessage(
              messageId,
              reasoningText: reasoningText,
              reasoningFinishedAt: reasoningFinishedAt,
              processFinishedAt: processFinishedAt,
              processStartedAt: processStartedAt,
              reasoningSegmentsJson: reasoningSegmentsJson,
            );
          },
    );

    final journal = state.agentJournal;
    if (journal != null && !journal.isEnded) {
      await journal.onError();
      onRunCheckpointChanged?.call();
    }

    await _conversationStreams.remove(conversationId)?.cancel();
    onStreamError?.call(errorText);
    onStreamFinished?.call();
    // A failed turn still leaves user + (partial) assistant messages;
    // previously the title was never even attempted on this path. Fire
    // before notifyTurnEnded (same ordering as _finishStreaming and
    // cancelStreaming) so a queued dispatch cannot slip its new user
    // message into the title snapshot.
    if (state.ctx.generateTitleOnFinish) {
      onMaybeGenerateTitle?.call(conversationId);
    }
    notifyTurnEnded(conversationId);
  }

  /// Classify the run's terminal state exactly once.
  ///
  /// Called from both the terminal-chunk path (`_handleStreamFinish`, which
  /// cancels the subscription before the stream's own `onDone` can fire) and
  /// the stream `onDone` path. The journal's ended flag makes the second call
  /// a no-op.
  Future<void> _finishRunJournal(stream_ctrl.StreamingState state) async {
    final journal = state.agentJournal;
    if (journal == null || journal.isEnded) return;
    await journal.onDone(softStopReason: state.softStopReason);
    onRunCheckpointChanged?.call();
  }

  /// Handle stream done callback.
  Future<void> _handleStreamDone(stream_ctrl.StreamingState state) async {
    final conversationId = state.conversationId;

    // Answer Review v1 (§9.6): a stream that ended mid-revision (e.g. the
    // driver never released its terminal) restores the backed-up draft so
    // `_finishStreaming` below persists the original answer.
    _restoreReviewDraftIfNeeded(state);
    if (!state.finishHandled &&
        _activeStreamStates.containsKey(state.messageId)) {
      await _finalizeReviewOnAbort(state, cancelled: false);
    }

    // Ensure streaming is marked as ended
    streamController.markStreamingEnded(state.messageId);

    streamController.cleanupTimers(state.messageId);

    // Turn queue: same mailbox decision as _handleStreamFinish; the
    // `finishHandled` flag makes the already-finished path skip continuation.
    final wasHandled = state.finishHandled;
    final mailboxPending =
        !wasHandled &&
        steeringMailbox.hasPending(conversationId) &&
        steeringMailbox.ownerOf(conversationId) == state.messageId &&
        !isAiTeamRunActive(conversationId);
    final canContinue =
        mailboxPending && _currentConversation?.id == conversationId;

    if (_loadingConversationIds.contains(conversationId)) {
      await _finishStreaming(
        state,
        generateTitle: state.ctx.generateTitleOnFinish,
        keepLoading: canContinue,
      );
    }

    // P2-1 terminal classification. This also runs from _handleStreamFinish
    // because that path cancels the subscription before `onDone` can fire;
    // the journal is idempotent via its ended flag.
    await _finishRunJournal(state);

    // Remove the finished subscription before a continuation registers its
    // own (K1: one stream per conversation). When the terminal chunk already
    // handled this state, the finish path removed its subscription — do not
    // touch the map again or a live continuation could be cancelled.
    if (!wasHandled) {
      await _conversationStreams.remove(conversationId)?.cancel();
    }

    if (canContinue) {
      final continued = await _continueSteeringSegment(state);
      if (!continued) {
        _setConversationLoading(conversationId, false);
        notifyTurnEnded(conversationId);
      }
    } else if (!wasHandled) {
      if (mailboxPending) {
        await _settleTurnMailbox(
          conversationId,
          pauseQueue: false,
          expectedOwner: state.messageId,
        );
      }
      steeringMailbox.deactivate(conversationId, state.messageId);
      notifyTurnEnded(conversationId);
    }

    onStreamFinished?.call();
  }

  // ============================================================================
  // Flush Progress (for switching conversations)
  // ============================================================================

  /// Persist latest in-flight assistant message content and reasoning.
  Future<void> flushConversationProgress(Conversation? conversation) async {
    final cid = conversation?.id;
    if (cid == null || _messages.isEmpty) return;

    // Find the latest streaming assistant message in the current conversation
    ChatMessage? streaming;
    for (var i = _messages.length - 1; i >= 0; i--) {
      final m = _messages[i];
      if (m.role == 'assistant' && m.isStreaming && m.conversationId == cid) {
        streaming = m;
        break;
      }
    }
    if (streaming == null) return;

    // Use the UI-side content snapshot (may be ahead of last persisted chunk)
    String latestContent = streaming.content;
    // Also capture reasoning progress if tracked in-memory
    final r = streamController.reasoning[streaming.id];
    final segs = streamController.reasoningSegments[streaming.id];

    try {
      await chatService.updateMessage(
        streaming.id,
        content: latestContent,
        totalTokens: streaming.totalTokens,
        // Do not flip isStreaming here; just flush progress
      );
      if (r != null) {
        await chatService.updateMessage(
          streaming.id,
          reasoningText: r.text,
          reasoningStartAt: r.startAt ?? DateTime.now(),
          // keep finishedAt as-is (may be null while thinking)
        );
      }
      if (segs != null && segs.isNotEmpty) {
        await chatService.updateMessage(
          streaming.id,
          reasoningSegmentsJson: streamController.serializeReasoningSegments(
            segs,
          ),
        );
      }
      // Ensure any inline data URLs get converted even if the user navigates away mid-stream
      onScheduleImageSanitize?.call(
        streaming.id,
        latestContent,
        immediate: true,
      );
    } catch (_) {}
  }
}
