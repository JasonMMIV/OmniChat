import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../core/models/assistant.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/context_checkpoint.dart';
import '../../../core/models/conversation.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/providers/model_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/agent/compaction/context_trim.dart';
import '../../../core/services/api/chat_api_service.dart';
import '../../../core/services/api/learned_context_windows.dart';
import '../../../core/services/api/learned_max_output_caps.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/chat/tool_replay.dart';
import '../../../core/services/chat/compression/compression_prompts.dart';
import '../../../core/services/chat/compression/compression_runner.dart';
import '../../../core/services/chat/compression/compression_source.dart';
import '../../../core/services/chat/compression/context_projection.dart';
import '../../../core/services/chat/compression/turn_range_planner.dart';
import '../services/message_generation_service.dart';

class CompressionJobState {
  CompressionJobState({
    required this.conversationId,
    required this.requestId,
    required this.startedAt,
    required this.plan,
    required this.templateId,
    required this.isRecompress,
    required this.stage,
  });

  final String conversationId;
  final String requestId;
  final DateTime startedAt;
  final CompressionPlan plan;
  final String templateId;
  final bool isRecompress;

  String stage;
  bool cancelled = false;
}

class CompressionOutcome {
  const CompressionOutcome({
    this.errorKey,
    this.errorDetail,
    this.checkpoint,
    this.newConversationId,
    this.warningKey,
  });

  final String? errorKey;
  final String? errorDetail;
  final ContextCheckpoint? checkpoint;
  final String? newConversationId;
  final String? warningKey;

  bool get ok => errorKey == null;
}

/// Orchestrates one manual compression at a time per conversation without
/// blocking the UI. The model request reuses the normal prefix but never
/// touches `compactBeforeIndex`; the checkpoint is applied only after a
/// range-fingerprint guard.
class ContextCompressionService extends ChangeNotifier {
  ContextCompressionService({
    required this.chatService,
    required this.generationService,
    required this.contextProvider,
    this.onStageChanged,
  });

  final ChatService chatService;
  final MessageGenerationService generationService;
  final BuildContext contextProvider;
  final void Function(String conversationId, String stage)? onStageChanged;

  final Map<String, CompressionJobState> _jobs =
      <String, CompressionJobState>{};
  final Set<String> _starting = <String>{};
  final Set<String> _cancelledStarting = <String>{};
  bool _disposed = false;

  Map<String, CompressionJobState> get jobs =>
      Map<String, CompressionJobState>.unmodifiable(_jobs);

  CompressionJobState? jobFor(String? conversationId) =>
      conversationId == null ? null : _jobs[conversationId];

  bool isRunning(String? conversationId) =>
      conversationId != null &&
      (_jobs.containsKey(conversationId) || _starting.contains(conversationId));

  void cancel(String conversationId) {
    final job = _jobs[conversationId];
    if (job == null) {
      if (_starting.contains(conversationId)) {
        _cancelledStarting.add(conversationId);
        _notify();
      }
      return;
    }
    if (job.cancelled) return;
    job.cancelled = true;
    ChatApiService.cancelRequest(job.requestId);
    _setStage(conversationId, 'cancelled');
  }

  Future<CompressionOutcome> start({
    required Conversation conversation,
    required List<ChatMessage> messages,
    required int keepTurns,
    required String templateId,
    String? focus,
    bool applyToNewConversation = false,
    ContextCheckpoint? recompressTarget,
  }) async {
    if (_jobs.containsKey(conversation.id) ||
        _starting.contains(conversation.id)) {
      return const CompressionOutcome(errorKey: 'already_running');
    }
    _starting.add(conversation.id);
    _cancelledStarting.remove(conversation.id);
    try {
      final settings = contextProvider.read<SettingsProvider>();
      final assistantProvider = contextProvider.read<AssistantProvider>();
      final assistant = conversation.assistantId == null
          ? assistantProvider.currentAssistant
          : assistantProvider.getById(conversation.assistantId!);
      final model = _resolveCompressionModel(settings, assistant);
      if (model == null) {
        return const CompressionOutcome(errorKey: 'no_model');
      }
      final versionSelections = chatService.getVersionSelections(
        conversation.id,
      );
      // The pending-tool guard and template preselection read tool events; load
      // them before planning or the guard can silently see an empty list.
      await chatService.ensureToolEventsLoaded(messages.map((m) => m.id));
      if (_disposed || _cancelledStarting.contains(conversation.id)) {
        return const CompressionOutcome(errorKey: 'cancelled');
      }
      final planResult = TurnRangePlanner.plan(
        rawMessages: messages,
        versionSelections: versionSelections,
        conversation: conversation,
        checkpoints: chatService.getContextCheckpoints(conversation.id),
        keepTurns: keepTurns,
        windowTokens: await _resolveWindow(
          settings,
          model.providerKey,
          model.modelId,
        ),
        estimateMessageTokens: (m) => estimateChatMessageTokensForCompression(
          m,
          readEvents: chatService.getToolEvents,
        ),
        hasToolEvents: (m) => chatService.getToolEvents(m.id).isNotEmpty,
        isPendingTool: isPendingToolEvent,
        readEvents: chatService.getToolEvents,
        recompressTarget: recompressTarget,
        excludedMessageIds: chatService
            .getVideoTurnMessageIds(conversation.id)
            .allIds,
      );
      if (planResult.plan == null) {
        return CompressionOutcome(errorKey: planResult.error ?? 'no_range');
      }
      final plan = planResult.plan!;
      if (_disposed || _cancelledStarting.contains(conversation.id)) {
        return const CompressionOutcome(errorKey: 'cancelled');
      }
      final effectiveTemplateId =
          settings.compressCustomTemplate.trim().isNotEmpty
          ? kCompressionTemplateCustom
          : templateId;
      final requestId =
          '${conversation.id}_compress_${DateTime.now().microsecondsSinceEpoch}';
      final job = CompressionJobState(
        conversationId: conversation.id,
        requestId: requestId,
        startedAt: DateTime.now(),
        plan: plan,
        templateId: effectiveTemplateId,
        isRecompress: plan.isRecompress,
        stage: 'preparing',
      );
      _jobs[conversation.id] = job;
      _notify();

      try {
        _setStage(conversation.id, 'preparing');
        final prepared = await generationService.assembleRequestForCompression(
          messages: messages,
          versionSelections: versionSelections,
          conversation: conversation,
          settings: settings,
          assistant: assistant,
          assistantId: conversation.assistantId,
          providerKey: model.providerKey,
          modelId: model.modelId,
          applyManualCheckpoint: recompressTarget == null,
        );
        if (_disposed || _cancelledStarting.contains(conversation.id)) {
          return const CompressionOutcome(errorKey: 'cancelled');
        }
        if (job.cancelled) {
          return const CompressionOutcome(errorKey: 'cancelled');
        }

        final cfg = settings.getProviderConfig(model.providerKey);
        final window = await _resolveWindow(
          settings,
          model.providerKey,
          model.modelId,
        );
        final desiredMaxTokens = await _resolveMaxOutput(
          settings,
          model.providerKey,
          model.modelId,
        );
        if (_disposed || _cancelledStarting.contains(conversation.id)) {
          return const CompressionOutcome(errorKey: 'cancelled');
        }
        final thinkingBudget = settings.compressGenerationThinkingBudgetFor(
          assistant?.thinkingBudget,
        );
        // Structured tool replay requires a matching tools schema. If the
        // compression model advertises no tools (capability or toggles), use
        // the textual tool-record fallback instead.
        final prefixHasToolEvents = messages.any(
          (m) =>
              m.role == 'assistant' &&
              chatService.getToolEvents(m.id).isNotEmpty,
        );
        final preferTextSource =
            prepared.toolDefs.isEmpty && prefixHasToolEvents;
        _setStage(conversation.id, 'requesting');
        final result = await CompressionRunner.run(
          CompressionRunRequest(
            config: cfg,
            modelId: model.modelId,
            conversationId: conversation.id,
            requestId: requestId,
            prefixMessages: prepared.apiMessages,
            toolDefs: prepared.toolDefs,
            plan: plan,
            locale: _localeTag(),
            templateId: effectiveTemplateId,
            focus: focus,
            customTemplate: settings.compressCustomTemplate,
            thinkingBudget: thinkingBudget,
            windowTokens: window,
            desiredMaxTokens: desiredMaxTokens,
            preferTextSource: preferTextSource,
            renderSource: (level, maxChars) => renderCompressionSource(
              plan.sourceMessages,
              level: level,
              maxChars: maxChars,
              readEvents: _safeEvents,
            ),
          ),
          onStage: (stage) => _setStage(conversation.id, stage),
        );
        if (job.cancelled) {
          return const CompressionOutcome(errorKey: 'cancelled');
        }
        if (!result.ok) {
          return CompressionOutcome(
            errorKey: result.errorKey ?? 'failed',
            errorDetail: result.errorDetail,
          );
        }

        _setStage(conversation.id, 'applying');
        final guardError = _validateRange(
          conversation: conversation,
          messages: chatService.getMessages(conversation.id),
          plan: plan,
        );
        if (guardError != null) {
          return CompressionOutcome(errorKey: guardError);
        }

        if (applyToNewConversation) {
          final newConversationId = await _forkWithSummary(
            conversation: conversation,
            plan: plan,
            summary: result.summary!,
          );
          return CompressionOutcome(newConversationId: newConversationId);
        }

        final checkpoint = await _persistCheckpoint(
          conversation: conversation,
          plan: plan,
          summary: result.summary!,
          summaryTokens: result.summaryTokens ?? 0,
          modelProvider: model.providerKey,
          modelId: model.modelId,
          templateId: effectiveTemplateId,
          focus: focus,
        );
        return CompressionOutcome(
          checkpoint: checkpoint,
          warningKey: result.warningKey,
        );
      } catch (error) {
        return CompressionOutcome(
          errorKey: 'exception',
          errorDetail: error.toString(),
        );
      } finally {
        _jobs.remove(conversation.id);
        _notify();
      }
    } catch (error) {
      return CompressionOutcome(
        errorKey: 'exception',
        errorDetail: error.toString(),
      );
    } finally {
      _starting.remove(conversation.id);
      _cancelledStarting.remove(conversation.id);
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final job in _jobs.values) {
      job.cancelled = true;
      ChatApiService.cancelRequest(job.requestId);
    }
    _jobs.clear();
    _starting.clear();
    _cancelledStarting.clear();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> editSummary(String checkpointId, String summary) =>
      chatService.updateContextCheckpointSummary(
        id: checkpointId,
        summary: summary,
        summaryTokens: estimateTextTokens(summary),
      );

  Future<void> revoke(String checkpointId) =>
      chatService.revokeContextCheckpoint(checkpointId);

  Future<void> restore(String checkpointId) =>
      chatService.restoreContextCheckpoint(checkpointId);

  Future<void> deletePermanently(String checkpointId) =>
      chatService.deleteContextCheckpointPermanently(checkpointId);

  List<Map<String, dynamic>> _safeEvents(String messageId) {
    try {
      return chatService.getToolEvents(messageId);
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }

  void _setStage(String conversationId, String stage) {
    final job = _jobs[conversationId];
    if (job != null) {
      job.stage = stage;
      onStageChanged?.call(conversationId, stage);
      _notify();
    }
  }

  String? _validateRange({
    required Conversation conversation,
    required List<ChatMessage> messages,
    required CompressionPlan plan,
  }) {
    final current = projectContext(
      messages: messages,
      versionSelections: chatService.getVersionSelections(conversation.id),
      conversation: conversation,
      checkpoints: const <ContextCheckpoint>[],
      excludedMessageIds: chatService
          .getVideoTurnMessageIds(conversation.id)
          .allIds,
    );
    final fingerprint = buildContextFingerprint(
      current.collapsed,
      startGroupId: plan.sourceStartGroupId,
      endGroupId: plan.sourceEndGroupId,
    );
    if (fingerprint.isEmpty || fingerprint != plan.sourceFingerprint) {
      return 'range_changed';
    }
    // The keep anchor may have been deleted while the model ran; spec 2.6(c)
    // says to fall forward to the next safe user boundary. Allow a leading
    // prefix of the planned tail to disappear, but reject any missing or
    // rewritten group after the first surviving planned group.
    if (plan.retainedTailGroupIds.isNotEmpty) {
      var survivingSeen = false;
      for (final gid in plan.retainedTailGroupIds) {
        final exists = current.collapsed.any((m) => contextGroupId(m) == gid);
        if (!exists) {
          if (survivingSeen) return 'range_changed';
          continue;
        }
        final expected = plan.retainedTailGroupFingerprints[gid];
        final actual = buildContextFingerprint(
          current.collapsed,
          startGroupId: gid,
          endGroupId: gid,
        );
        if (expected == null || actual.isEmpty || actual != expected) {
          return 'range_changed';
        }
        survivingSeen = true;
      }
    }
    return null;
  }

  Future<ContextCheckpoint> _persistCheckpoint({
    required Conversation conversation,
    required CompressionPlan plan,
    required String summary,
    required int summaryTokens,
    required String modelProvider,
    required String modelId,
    required String templateId,
    String? focus,
  }) async {
    final now = DateTime.now();
    final messages = chatService.getMessages(conversation.id);
    final selections = chatService.getVersionSelections(conversation.id);
    final visible = projectContext(
      messages: messages,
      versionSelections: selections,
      conversation: conversation,
      checkpoints: const <ContextCheckpoint>[],
      excludedMessageIds: chatService
          .getVideoTurnMessageIds(conversation.id)
          .allIds,
    ).collapsed;
    final endPos = visible.indexWhere(
      (m) => contextGroupId(m) == plan.sourceEndGroupId,
    );
    var keepFrom = plan.keepFromGroupId;
    if (keepFrom != null &&
        !visible.any((m) => contextGroupId(m) == keepFrom)) {
      final safe = findSafeUserBoundary(visible, endPos);
      keepFrom = safe < visible.length ? contextGroupId(visible[safe]) : null;
    }
    final supersedesId = plan.recompressTargetId ?? plan.previousCheckpointId;
    final checkpoint = ContextCheckpoint(
      id: const Uuid().v4(),
      conversationId: conversation.id,
      summary: summary,
      originalSummary: summary,
      sourceStartGroupId: plan.sourceStartGroupId,
      sourceEndGroupId: plan.sourceEndGroupId,
      keepFromGroupId: keepFrom,
      sourceFingerprint: plan.sourceFingerprint,
      templateId: templateId,
      focus: focus,
      modelProvider: modelProvider,
      modelId: modelId,
      sourceTokens: plan.sourceTokens,
      summaryTokens: summaryTokens,
      status: ContextCheckpointStatus.active,
      supersedesId: supersedesId,
      createdAt: now,
      updatedAt: now,
    );
    if (supersedesId != null) {
      await chatService.applyNewCheckpointSupersedingPrevious(
        checkpoint,
        reason: plan.supersedeReason,
      );
    } else {
      await chatService.upsertContextCheckpoint(checkpoint);
    }
    return checkpoint;
  }

  Future<String> _forkWithSummary({
    required Conversation conversation,
    required CompressionPlan plan,
    required String summary,
  }) async {
    // The plan's retained tail is a snapshot from before the model call. New
    // messages may have been appended while it ran; the apply guard allows
    // that, so re-derive the tail from current storage before forking.
    final current = projectContext(
      messages: chatService.getMessages(conversation.id),
      versionSelections: chatService.getVersionSelections(conversation.id),
      conversation: conversation,
      checkpoints: const <ContextCheckpoint>[],
      excludedMessageIds: chatService
          .getVideoTurnMessageIds(conversation.id)
          .allIds,
    );
    final endPos = current.collapsed.indexWhere(
      (m) => contextGroupId(m) == plan.sourceEndGroupId,
    );
    var retainedStart = endPos < 0 ? current.collapsed.length : endPos + 1;
    if (endPos >= 0 && plan.keepFromGroupId != null) {
      final keepPos = current.collapsed.indexWhere(
        (m) => contextGroupId(m) == plan.keepFromGroupId,
      );
      retainedStart = keepPos > endPos
          ? keepPos
          : findSafeUserBoundary(current.collapsed, endPos);
    }
    if (retainedStart < 0) retainedStart = 0;
    if (retainedStart > current.collapsed.length) {
      retainedStart = current.collapsed.length;
    }
    final retained = current.collapsed.sublist(retainedStart);
    final summaryMessage = ChatMessage(
      role: 'user',
      content: buildCheckpointEnvelope(
        summary,
        continuationNotice: retained.isEmpty || retained.first.role != 'user',
      ),
      conversationId: conversation.id,
    );
    final sourceMessages = <ChatMessage>[summaryMessage, ...retained];
    final newConversation = await chatService.forkConversation(
      title: conversation.title,
      assistantId: conversation.assistantId,
      sourceMessages: sourceMessages,
      versionSelections: chatService.getVersionSelections(conversation.id),
    );
    return newConversation.id;
  }

  ({String providerKey, String modelId})? _resolveCompressionModel(
    SettingsProvider settings,
    Assistant? assistant,
  ) {
    final providerKey =
        settings.compressModelProvider ??
        assistant?.chatModelProvider ??
        settings.currentModelProvider;
    final modelId =
        settings.compressModelId ??
        assistant?.chatModelId ??
        settings.currentModelId;
    if (providerKey == null ||
        providerKey.isEmpty ||
        modelId == null ||
        modelId.isEmpty) {
      return null;
    }
    return (providerKey: providerKey, modelId: modelId);
  }

  /// Window used by the preview dialog; the actual run uses the same helper.
  Future<int> windowForModel(String providerKey, String modelId) {
    final settings = contextProvider.read<SettingsProvider>();
    return _resolveWindow(settings, providerKey, modelId);
  }

  Future<int> _resolveWindow(
    SettingsProvider settings,
    String providerKey,
    String modelId,
  ) async {
    final cfg = settings.getProviderConfig(providerKey);
    final user = ModelRegistry.parseIntOverride(
      cfg.modelOverrides[modelId]?['contextWindow'],
    );
    final learned = await LearnedContextWindows.lookup(providerKey, modelId);
    final catalog = ModelRegistry.catalogContextWindow(cfg, modelId);
    return user ??
        (learned != null && learned > 0 ? learned : null) ??
        (catalog != null && catalog > 0 ? catalog : null) ??
        200000;
  }

  Future<int> _resolveMaxOutput(
    SettingsProvider settings,
    String providerKey,
    String modelId,
  ) async {
    final cfg = settings.getProviderConfig(providerKey);
    final user = ModelRegistry.parseIntOverride(
      cfg.modelOverrides[modelId]?['maxOutput'],
    );
    final learned = await LearnedMaxOutputCaps.lookup(providerKey, modelId);
    final catalog = ModelRegistry.effectiveForModel(cfg, modelId).maxOutput;
    final value =
        user ??
        (learned != null && learned > 0 ? learned : null) ??
        (catalog != null && catalog > 0 ? catalog : null) ??
        8192;
    return value;
  }

  String _localeTag() {
    try {
      return Localizations.localeOf(contextProvider).toLanguageTag();
    } catch (_) {
      return 'en';
    }
  }
}

/// chars/3 estimate with tool bodies, sharing the usage-ring ruler.
int estimateChatMessageTokensForCompression(
  ChatMessage message, {
  required List<Map<String, dynamic>> Function(String messageId) readEvents,
}) {
  var chars = message.content.length;
  try {
    for (final event in readEvents(message.id)) {
      chars += (event['arguments']?.toString() ?? '').length;
      chars += (event['content']?.toString() ?? '').length;
    }
  } catch (_) {}
  return (chars / charsPerToken).ceil();
}
