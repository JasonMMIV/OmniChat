import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/services/api/chat_stream_chunk.dart' show ToolCallHandler;
import '../../../core/models/assistant.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/providers/model_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/agent/agent_loop.dart' show AgentToolCall;
import '../../../core/services/agent/answer_review.dart'
    show AnswerReviewTurnSignals;
import '../../../core/services/agent/subagent.dart';
import '../../../core/services/api/tool_result_images.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../utils/assistant_regex.dart';
import '../../../core/models/assistant_regex.dart';
import '../services/message_builder_service.dart';
import '../services/tool_handler_service.dart';
import 'chat_controller.dart';
import 'stream_controller.dart' as stream_ctrl;

/// Controller for coordinating message generation (send and regenerate).
///
/// This controller:
/// - Coordinates message sending and regeneration flows
/// - Uses MessageBuilderService to construct API messages
/// - Uses StreamController to handle streaming responses
/// - Uses ToolHandlerService to manage tool definitions and handlers
/// - Manages generation state (loading, streaming)
class GenerationController {
  GenerationController({
    required this.chatService,
    required this.chatController,
    required this.streamController,
    required this.messageBuilderService,
    required this.contextProvider,
    required this.onStateChanged,
    required this.getTitleForLocale,
  }) : toolHandlerService = ToolHandlerService(
         contextProvider: contextProvider,
         chatService: chatService,
         // Child tool progress is UI-only: fold it into the parent's
         // spawn_subagent card without touching the model-facing transcript.
         onSubagentTrace: (messageId, toolCallId, trace) {
           streamController.updateToolPartExtras(
             messageId,
             toolCallId,
             subagentTrace: trace,
           );
         },
       );

  final ChatService chatService;
  final ChatController chatController;
  final stream_ctrl.StreamController streamController;
  final MessageBuilderService messageBuilderService;

  /// Service for handling tool definitions and tool call execution
  final ToolHandlerService toolHandlerService;

  /// Build context (used for accessing providers)
  final BuildContext contextProvider;

  /// Callback when state changes (trigger setState in the widget)
  final VoidCallback onStateChanged;

  /// Function to get localized title
  final String Function(BuildContext context) getTitleForLocale;

  // ============================================================================
  // Tool Schema Sanitization (delegated to ToolHandlerService)
  // ============================================================================

  /// Sanitize/translate JSON Schema to each provider's accepted subset.
  /// Delegates to ToolHandlerService.sanitizeToolParametersForProvider.
  static Map<String, dynamic> sanitizeToolParametersForProvider(
    Map<String, dynamic> schema,
    ProviderKind kind,
  ) {
    return ToolHandlerService.sanitizeToolParametersForProvider(schema, kind);
  }

  // ============================================================================
  // Model Capability Checks
  // ============================================================================

  bool isReasoningModel(String providerKey, String modelId) {
    final settings = contextProvider.read<SettingsProvider>();
    final cfg = settings.getProviderConfig(providerKey);
    // Shared resolver: upstream `apiModelId` + catalog + override. Reading the
    // raw override map here used to lose catalog-only abilities when a no-op
    // save auto-cleaned the override.
    return ModelRegistry.effectiveForModel(
      cfg,
      modelId,
    ).abilities.contains(ModelAbility.reasoning);
  }

  bool isToolModel(String providerKey, String modelId) {
    final settings = contextProvider.read<SettingsProvider>();
    final cfg = settings.getProviderConfig(providerKey);
    return ModelRegistry.effectiveForModel(
      cfg,
      modelId,
    ).abilities.contains(ModelAbility.tool);
  }

  bool isReasoningEnabled(int? budget) {
    if (budget == null) return true; // treat null as default/auto -> enabled
    if (budget == -1) return true; // auto
    return budget >= 1024;
  }

  // ============================================================================
  // Tool Definitions Builder (delegated to ToolHandlerService)
  // ============================================================================

  /// Prepare tool definitions for API call.
  /// Delegates to ToolHandlerService.buildToolDefinitions.
  List<Map<String, dynamic>> buildToolDefinitions(
    SettingsProvider settings,
    Assistant? assistant,
    String providerKey,
    String modelId,
    bool hasBuiltInSearch, {
    required bool workspaceEnabled,
    String? workspacePath,
    List<String> referencedConversationIds = const <String>[],
  }) {
    return toolHandlerService.buildToolDefinitions(
      settings,
      assistant,
      providerKey,
      modelId,
      hasBuiltInSearch,
      workspaceEnabled: workspaceEnabled,
      isToolModel: isToolModel,
      workspacePath: workspacePath,
      referencedConversationIds: referencedConversationIds,
    );
  }

  /// Build tool call handler function.
  /// PR 4 parallel predicate: delegates to the handler's single resolver so
  /// the kernel and the handler always agree about a call's read-only verdict.
  bool canRunSubagentCallConcurrently(
    AgentToolCall call, {
    required SettingsProvider settings,
    required SubagentLaunchConfig? launch,
    String? conversationId,
  }) => toolHandlerService.canSubagentToolCallRunConcurrently(
    call,
    settings: settings,
    launch: launch,
    conversationId: conversationId,
  );

  /// Delegates to ToolHandlerService.buildToolCallHandler (P1-4 id-aware
  /// contract: the returned handler accepts the optional provider
  /// `toolCallId`). [approvedResolvedPath] carries the user-approved
  /// out-of-workspace path on the approval resume path (P1-1 v1.6).
  ToolCallHandler? buildToolCallHandler(
    SettingsProvider settings,
    Assistant? assistant, {
    String? conversationId,
    String? messageId,
    String? workspacePath,
    String? approvedResolvedPath,
    String? approvedShellCommand,
    SubagentLaunchConfig? subagentContext,
    AnswerReviewTurnSignals? answerReviewSignals,
    bool allowImageGeneration = true,
    List<String> currentUserImagePaths = const <String>[],
    void Function(Map<String, dynamic> image)? onImageGenerated,
  }) {
    return toolHandlerService.buildToolCallHandler(
      settings,
      assistant,
      conversationId: conversationId,
      messageId: messageId,
      workspacePath: workspacePath,
      approvedResolvedPath: approvedResolvedPath,
      approvedShellCommand: approvedShellCommand,
      subagentContext: subagentContext,
      answerReviewSignals: answerReviewSignals,
      allowImageGeneration: allowImageGeneration,
      currentUserImagePaths: currentUserImagePaths,
      onImageGenerated: onImageGenerated,
    );
  }

  /// Stop every shell process tree started by the current tool handler.
  void cancelActiveShellRuns() => toolHandlerService.cancelActiveShellRuns();

  /// Stop every in-flight image generation started by the current handler.
  void cancelActiveImageGenerations() =>
      toolHandlerService.cancelActiveImageGenerations();

  // ============================================================================
  // Custom Headers/Body Builders
  // ============================================================================

  /// Build custom headers from assistant settings.
  Map<String, String>? buildCustomHeaders(Assistant? assistant) {
    if ((assistant?.customHeaders.isNotEmpty ?? false)) {
      final headers = <String, String>{
        for (final e in assistant!.customHeaders)
          if ((e['name'] ?? '').trim().isNotEmpty)
            (e['name']!.trim()): (e['value'] ?? ''),
      };
      return headers.isEmpty ? null : headers;
    }
    return null;
  }

  /// Build custom body from assistant settings.
  Map<String, dynamic>? buildCustomBody(Assistant? assistant) {
    if ((assistant?.customBody.isNotEmpty ?? false)) {
      final body = <String, dynamic>{
        for (final e in assistant!.customBody)
          if ((e['key'] ?? '').trim().isNotEmpty)
            (e['key']!.trim()): (e['value'] ?? ''),
      };
      return body.isEmpty ? null : body;
    }
    return null;
  }

  // ============================================================================
  // Assistant Content Transform
  // ============================================================================

  /// Transform raw content using assistant regexes.
  String transformAssistantContent(String raw, Assistant? assistant) {
    return applyAssistantRegexes(
      raw,
      assistant: assistant,
      scope: AssistantRegexScope.assistant,
      visual: false,
    );
  }

  // ============================================================================
  // Generation Context Builder
  // ============================================================================

  /// Build generation context with all necessary data for streaming.
  stream_ctrl.GenerationContext buildGenerationContext({
    required ChatMessage assistantMessage,
    required List<Map<String, dynamic>> apiMessages,
    required List<String> userImagePaths,
    required String providerKey,
    required String modelId,
    required Assistant? assistant,
    required SettingsProvider settings,
    required ProviderConfig config,
    required List<Map<String, dynamic>> toolDefs,
    ToolCallHandler? onToolCall,
    Map<String, String>? extraHeaders,
    Map<String, dynamic>? extraBody,
    required bool supportsReasoning,
    required bool enableReasoning,
    required bool streamOutput,
    bool generateTitleOnFinish = true,
    ToolImagePolicy? toolImagePolicy,
    SubagentUsageAccumulator? subagentUsage,
    String? workspacePath,
    SubagentLaunchConfig? subagentLaunch,
    AnswerReviewTurnSignals? answerReviewSignals,
  }) {
    return stream_ctrl.GenerationContext(
      assistantMessage: assistantMessage,
      apiMessages: apiMessages,
      userImagePaths: userImagePaths,
      providerKey: providerKey,
      modelId: modelId,
      assistant: assistant,
      settings: settings,
      config: config,
      toolDefs: toolDefs,
      onToolCall: onToolCall,
      extraHeaders: extraHeaders,
      extraBody: extraBody,
      supportsReasoning: supportsReasoning,
      enableReasoning: enableReasoning,
      streamOutput: streamOutput,
      generateTitleOnFinish: generateTitleOnFinish,
      toolImagePolicy: toolImagePolicy,
      subagentUsage: subagentUsage,
      workspacePath: workspacePath,
      subagentLaunch: subagentLaunch,
      answerReviewSignals: answerReviewSignals,
    );
  }
}
