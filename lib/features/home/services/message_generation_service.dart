import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/models/assistant.dart';
import '../../../core/models/chat_input_data.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/context_checkpoint.dart';
import '../../../core/models/conversation.dart';
import '../../../core/services/chat/compression/context_projection.dart';
import '../../../core/services/chat/conversation_mention_store.dart';
import '../../../core/services/chat/conversation_mentions.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/providers/model_provider.dart';
import '../../../core/providers/skills_provider.dart';
import '../../../core/services/agent/answer_review.dart'
    show AnswerReviewTurnSignals;
import '../../../core/services/agent/compaction/compaction_trigger.dart';
import '../../../core/services/agent/subagent.dart';
import '../../../core/services/agent/subagent_context.dart';
import 'context_usage_service.dart';
import '../../../core/services/api/chat_stream_chunk.dart' show ToolCallHandler;
import '../../../core/services/api/attachment_kind.dart';
import '../../../core/services/api/learned_context_windows.dart';
import '../../../core/services/api/native_input_parts.dart';
import '../../../core/services/api/native_input_policy.dart';
import '../../../core/services/api/tool_result_images.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/chat/chat_turn_service.dart';
import '../../../core/services/chat/todo_models.dart';
import '../../../core/services/chat/todo_projection.dart';
import '../../../core/services/chat/todo_v1_migration.dart';
import '../../../core/services/logging/flutter_logger.dart';
import '../../../core/services/mcp/mcp_tool_prompts.dart';
import '../../../core/services/skills/skill_invocations.dart';
import '../../../core/services/skills/skill_service.dart';
import '../../../core/services/workspace/workspace_file_map.dart';
import '../../../core/services/workspace/workspace_resolver.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/snackbar.dart';
import '../../../utils/assistant_regex.dart';
import '../../../core/models/assistant_regex.dart';
import '../controllers/stream_controller.dart' as stream_ctrl;
import '../controllers/generation_controller.dart';
import 'file_workspace_prompt.dart';
import 'message_builder_service.dart';
import 'tool_handler_service.dart';

/// Callback types for UI updates from MessageGenerationService
typedef OnMessagesChanged = void Function();
typedef OnConversationLoadingChanged = void Function(
  String conversationId,
  bool loading,
);
typedef OnScrollToBottom = void Function();
typedef OnShowError = void Function(String message);
typedef OnShowWarning = void Function(String message);
typedef OnHapticFeedback = void Function();

/// Result of preparing a message generation
class PreparedGeneration {
  final List<Map<String, dynamic>> apiMessages;
  final List<Map<String, dynamic>> toolDefs;

  /// P1-4 id-aware contract (see [ToolCallHandler]).
  final ToolCallHandler? onToolCall;
  final bool hasBuiltInSearch;
  final List<String> lastUserImagePaths;

  /// Stage 2: workspace-bound policy for send-time tool-result images.
  final ToolImagePolicy? toolImagePolicy;

  /// P1-4: helper token accumulator shared with the terminal usage merge.
  final SubagentUsageAccumulator? subagentUsage;

  /// Snapshot used by a direct `@profile` delegation. The normal
  /// `spawn_subagent` path receives the same object through `onToolCall`.
  final SubagentLaunchConfig? subagentLaunch;

  /// Workspace resolved during assembly. The direct delegation path reuses it
  /// instead of resolving the same conversation twice.
  final String? workspacePath;

  /// Option 4B per-run signals for `smart`-mode Answer Review deduplication.
  final AnswerReviewTurnSignals? answerReviewSignals;

  PreparedGeneration({
    required this.apiMessages,
    required this.toolDefs,
    this.onToolCall,
    required this.hasBuiltInSearch,
    required this.lastUserImagePaths,
    this.toolImagePolicy,
    this.subagentUsage,
    this.subagentLaunch,
    this.workspacePath,
    this.answerReviewSignals,
  });
}

/// Service for handling message generation orchestration.
///
/// This service coordinates:
/// - Message creation (user + assistant placeholder)
/// - API message preparation with all injections
/// - Stream execution and management
/// - Reasoning state initialization
///
/// UI updates are communicated through callbacks to maintain separation.
class MessageGenerationService {
  MessageGenerationService({
    required this.chatService,
    required this.messageBuilderService,
    required this.generationController,
    required this.streamController,
    required this.contextProvider,
  });

  final ChatService chatService;
  final MessageBuilderService messageBuilderService;
  final GenerationController generationController;
  final stream_ctrl.StreamController streamController;
  final BuildContext contextProvider;

  // Callbacks for UI updates (set by home_page)
  OnMessagesChanged? onMessagesChanged;
  OnConversationLoadingChanged? onConversationLoadingChanged;
  OnScrollToBottom? onScrollToBottom;
  OnShowError? onShowError;
  OnShowWarning? onShowWarning;
  OnHapticFeedback? onHapticFeedback;

  /// Side-effect-free request assembly for manual compression: identical to
  /// the normal path (system prompt, memory, workspace map, tool definitions,
  /// native policy) except it never writes `compactBeforeIndex` and never
  /// shows the auto-compaction UI.
  Future<PreparedGeneration> assembleRequestForCompression({
    required List<ChatMessage> messages,
    required Map<String, int> versionSelections,
    required Conversation conversation,
    required SettingsProvider settings,
    required Assistant? assistant,
    required String? assistantId,
    required String providerKey,
    required String modelId,
    bool applyManualCheckpoint = true,
  }) {
    return prepareApiMessagesWithInjections(
      messages: messages,
      assistantMessageId: 'compression:${conversation.id}',
      versionSelections: versionSelections,
      currentConversation: conversation,
      settings: settings,
      assistant: assistant,
      assistantId: assistantId,
      providerKey: providerKey,
      modelId: modelId,
      evaluateAutoCompaction: false,
      applyManualCheckpoints: applyManualCheckpoint,
      applyMechanicalCompaction: false,
      applyContextLimit: false,
      suppressWarnings: true,
      // Manual compression defaults to the SAME model and relies on a
      // byte-identical system prefix for the Layer-1 cache. Reuse the frozen
      // snapshot read-only: never rebuild it and never persist it under the
      // compression model's supportsTools verdict (that would flip the
      // snapshot and reintroduce the prefix churn this refactor removes).
      includeRecentChatsReference: true,
      recentChatsReadOnly: true,
    );
  }

  /// Check if reasoning is enabled for given budget
  bool isReasoningEnabled(int? budget) {
    if (budget == null) return true;
    if (budget == -1) return true;
    return budget >= 1024;
  }

  /// P1-2: rough chars/3 token estimate of a raw message INCLUDING its tool
  /// events (args + result bodies) — the tail budget in the trigger walk
  /// must account for what the replayed neutral messages will weigh.
  int _estimateRawMessageTokens(ChatMessage m) {
    // Shared with the context ring: storage fails closed for tool bodies that
    // were never loaded, so both estimators degrade to the message alone
    // instead of drifting apart.
    return estimateChatMessageTokensSafe(
      m,
      readToolEvents: chatService.getToolEvents,
    );
  }

  /// Prepare API messages with all injections applied.
  Future<PreparedGeneration> prepareApiMessagesWithInjections({
    required List<ChatMessage> messages,
    required String assistantMessageId,
    required Map<String, int> versionSelections,
    required Conversation? currentConversation,
    required SettingsProvider settings,
    required Assistant? assistant,
    required String? assistantId,
    required String providerKey,
    required String modelId,
    // AI Team (and any other multi-model fan-out) must not use the selected
    // model's native-input capability for every proposer (plan §7 F10).
    bool enableNativeInputs = true,
    // Manual compression reuses the normal prefix but must never mutate the
    // persisted `compactBeforeIndex` marker as a side effect.
    bool evaluateAutoCompaction = true,
    // Re-compressing an existing checkpoint must read the original range, not
    // the summary envelope the current checkpoint would project.
    bool applyManualCheckpoints = true,
    // Compression plans raw messages; an existing L1 marker must not silently
    // replace the source range before the model sees it.
    bool applyMechanicalCompaction = true,
    // Compression must not silently drop the oldest part of its own source
    // range before the summarizer sees it.
    bool applyContextLimit = true,
    // Background compression must not surface /skill warnings as snackbars.
    bool suppressWarnings = false,
    // Background assembly can disable the reference block entirely. Manual
    // compression keeps it with `recentChatsReadOnly` so its system prefix
    // stays byte-identical to the chat request.
    bool includeRecentChatsReference = true,
    // Manual compression reuses the frozen bytes without rebuilding;
    // omitted when the cache is cold or the target's tool support differs.
    bool recentChatsReadOnly = false,
  }) async {
    // Tool replay reads full events synchronously. The timeline only preloads
    // summaries, so fetch the full bodies for this slice before assembly
    // (including the token estimate below).
    await chatService.ensureToolEventsLoaded(messages.map((m) => m.id));
    final excludedVideoTurnIds = chatService
        .videoTurnMessageIdsForMessages(messages)
        .allIds;

    // P1-2 trigger evaluation (assembly-time projection, ADR-A6): if the
    // measured usage of the last completed assistant turn is over the
    // model's trigger(W), move the compaction marker so the older history
    // becomes a deterministic mechanical summary at assembly time.
    var conversation = currentConversation;

    // Captured before any await (use_build_context_synchronously guard).
    final l10n = AppLocalizations.of(contextProvider);

    // Resolve the effective workspace BEFORE buildApiMessages so the file
    // tools and the workspace prompt agree. `write_todos` is independent of
    // this decision (Phase 3-4); its gate is the planning switch + model
    // tool support, shared with the compaction knowledge block (§2.3.1).
    final workspaceResolution = currentConversation == null
        ? null
        : await WorkspaceResolver.resolve(
            conversation: currentConversation,
            project: assistant,
            conversationConfig: chatService.getConversationWorkspaceConfig(
              currentConversation.id,
            ),
            defaultConfig: settings.defaultWorkspaceConfig,
          );
    final workspacePath = workspaceResolution?.path;

    // P1-3 (plan §2.1/§2.3): the latest successful `write_todos` conversation
    // event is the single source of truth. The projection replaces the old
    // TodoService Hive read; the injection gate shares the exact predicate
    // that registers the tool, so a disabled workspace/toggle/model can no
    // longer surface a plan the model cannot update.
    final supportsTools = ChatTurnService.isToolModel(
      settings,
      providerKey,
      modelId,
    );
    var hasWriteTodos = false;
    try {
      hasWriteTodos = ToolHandlerService.hasWriteTodosEnabled(
        settings,
        supportsTools: supportsTools,
      );
    } catch (_) {}

    TodoState? todoState;
    if (settings.todoEventProjectionV1) {
      try {
        final activeMessages = messageBuilderService.collapseVersions(
          messages,
          versionSelections,
          excludedMessageIds: excludedVideoTurnIds,
        );
        final eventsByMessageId = <String, List<Map<String, dynamic>>>{
          for (final m in activeMessages) m.id: chatService.getToolEvents(m.id),
        };
        todoState = projectTodoState(
          activeMessages: activeMessages,
          eventsByMessageId: eventsByMessageId,
          onDebugLog: (message) =>
              FlutterLogger.log(message, tag: 'todo-projection'),
        );
      } catch (e) {
        FlutterLogger.log('todo projection failed: $e', tag: 'todo-projection');
      }
    }
    if (todoState == null && conversation != null) {
      // §2.5.3: conversations the one-time migration could not attach (no
      // assistant message on the branch) keep a read-only `todo_v1` entry
      // until one exists; the projection falls back to it.
      try {
        final legacy = await TodoV1Migration.legacyItemsFor(conversation.id);
        if (legacy != null && legacy.isNotEmpty) {
          todoState = TodoState(items: legacy, hasExplicitState: true);
        }
      } catch (_) {}
    }
    // Composer `@conv:<title>` references (`## Referenced conversations`).
    // Resolved from the active user messages before tool definitions are
    // built, because `read_conversation` is fenced to exactly these ids.
    var conversationMentionRefs = const <ConversationMentionInfo>[];
    var conversationMentionStripInfos = const <ConversationMentionInfo>[];
    if (conversation != null) {
      try {
        // Ids frozen at send time win over re-reading the title: a rename
        // afterwards must not drop the reference (or leave the token in the
        // prompt). Messages without a record fall back to live resolution.
        final frozenMentions = await ConversationMentionStore.instance.loadMany(
          <String>[
            for (final message in messages)
              if (message.role == 'user') message.id,
          ],
        );
        final resolution = resolveConversationMentionRefs(
          messages: messages,
          conversations: chatService.getAllConversations(),
          versionSelections: versionSelections,
          assistantId: conversation.assistantId ?? assistantId,
          currentConversationId: conversation.id,
          frozenByMessageId: frozenMentions,
          excludedMessageIds: excludedVideoTurnIds,
        );
        conversationMentionRefs = resolution.refs;
        conversationMentionStripInfos = resolution.stripInfos;
      } catch (e) {
        FlutterLogger.log(
          'conversation mention resolution failed: $e',
          tag: 'conversation-mentions',
        );
        conversationMentionRefs = const <ConversationMentionInfo>[];
        conversationMentionStripInfos = const <ConversationMentionInfo>[];
      }
    }
    final todoNextAction = hasWriteTodos ? todoNextActionOf(todoState) : null;
    final todoSummary = hasWriteTodos
        ? buildTodoCompactionSummary(todoState)
        : null;

    final manualCheckpoints = applyManualCheckpoints && conversation != null
        ? chatService.getContextCheckpoints(conversation.id)
        : const <ContextCheckpoint>[];
    final hasAppliedManualCheckpoint =
        manualCheckpoints.isNotEmpty &&
        projectContext(
          messages: messages,
          versionSelections: versionSelections,
          conversation: conversation,
          checkpoints: manualCheckpoints,
          excludedMessageIds: excludedVideoTurnIds,
        ).hasAppliedCheckpoint;

    if (evaluateAutoCompaction &&
        !hasAppliedManualCheckpoint &&
        settings.autoCompactionV1 &&
        conversation != null) {
      final conv = conversation;
      int? measured;
      for (var i = messages.length - 1; i >= 0; i--) {
        final m = messages[i];
        if (m.role == 'assistant' && (m.promptTokens ?? 0) > 0) {
          measured = m.promptTokens;
          break;
        }
      }
      final learned = await LearnedContextWindows.lookup(providerKey, modelId);
      final catalogCfg = settings.getProviderConfig(providerKey);
      // Explicit user configuration (Token limits fields) wins over the
      // learned window / catalog reserve (compaction plan §5).
      final userOv = catalogCfg.modelOverrides[modelId];
      final compactionMessages = excludedVideoTurnIds.isEmpty
          ? messages
          : <ChatMessage>[
              for (final m in messages)
                if (!excludedVideoTurnIds.contains(m.id)) m,
            ];
      final trigger = evaluatePrepTimeCompaction(
        messages: compactionMessages,
        measuredPromptTokens: measured,
        modelId: modelId,
        learnedWindowTokens: learned,
        providerId: catalogCfg.catalogProviderId,
        host: catalogCfg.catalogHost,
        userContextWindow: ModelRegistry.parseIntOverride(
          userOv?['contextWindow'],
        ),
        userMaxOutput: ModelRegistry.parseIntOverride(userOv?['maxOutput']),
        estimateMessageTokens: _estimateRawMessageTokens,
        hasToolEvents: (m) => chatService.getToolEvents(m.id).isNotEmpty,
      );
      if (trigger.shouldCompact) {
        // Map the boundary back from the filtered list onto the raw-index space
        // without splitting a video turn (its user+assistant stay excluded).
        var rawBoundary = trigger.boundaryIndex;
        if (excludedVideoTurnIds.isNotEmpty) {
          if (compactionMessages.isEmpty) {
            rawBoundary = 0;
          } else if (rawBoundary >= compactionMessages.length) {
            rawBoundary = messages.length;
          } else if (rawBoundary > 0) {
            final targetId = compactionMessages[rawBoundary].id;
            final mapped = messages.indexWhere((m) => m.id == targetId);
            rawBoundary = mapped < 0 ? 0 : mapped;
          }
        }
        if (rawBoundary > conv.compactBeforeIndex) {
          await chatService.setCompactBeforeIndex(conv.id, rawBoundary);
          conversation = conv.copyWith(compactBeforeIndex: rawBoundary);
        }
      }
    }

    // Build API messages
    final apiMessages = messageBuilderService.buildApiMessages(
      messages: messages,
      versionSelections: versionSelections,
      currentConversation: conversation,
      includeToolMessages: settings.replayToolResults,
      enableAutoCompaction:
          applyMechanicalCompaction && settings.autoCompactionV1,
      compactionNextAction: todoNextAction,
      compactionTodoSummary: todoSummary,
      includeGeminiThoughtSignatures: _isGoogleProviderKey(
        settings,
        providerKey,
      ),
      contextCheckpoints: manualCheckpoints,
      excludedMessageIds: excludedVideoTurnIds,
    );

    // Process user messages (documents, OCR, templates). Native audio/PDF
    // parts are resolved here so the transport only appends prebuilt parts
    // (the size guard / base64 work happens exactly once per request).
    final nativePolicy = enableNativeInputs
        ? resolveNativeInputPolicy(settings, providerKey, modelId)
        : NativeInputPolicy.disabled;
    final lastUserImagePaths = await messageBuilderService
        .processUserMessagesForApi(
          apiMessages,
          settings,
          assistant,
          nativePolicy: nativePolicy,
        );

    // Inject the assistant system prompt. The `[File Workspace]` block is
    // appended after toolDefs are built so it only mentions tools that are
    // actually advertised in this request.
    messageBuilderService.injectSystemPrompt(apiMessages, assistant, modelId);
    await messageBuilderService.injectMemory(
      apiMessages,
      assistant,
      settings: settings,
      supportsTools: supportsTools,
    );

    final hasBuiltInSearch = messageBuilderService.hasGeminiBuiltInTools(
      settings,
      providerKey,
      modelId,
    );

    messageBuilderService.injectSearchPrompt(
      apiMessages,
      settings,
      hasBuiltInSearch,
    );
    await messageBuilderService.injectInstructionPrompts(
      apiMessages,
      assistantId,
    );

    // Warm the skills global root BEFORE both skill consumers: `/skill`
    // resolution below reads `cachedGlobalRoot`, and the sync scan inside
    // buildToolDefinitions needs it too. On a cold start (provider init not
    // finished) a null cache would wrongly report every skill as missing.
    // Also creates the dir on desktop first-use.
    try {
      await SkillService.globalSkillsRoot();
    } catch (_) {}

    // Keep the input-bar skills button hint fresh: its gate reads
    // `SkillsProvider.hasAnyKnownSkills`, and the project-skill hint used to
    // update only when the menu opened — which itself needed a visible
    // button, so project-only setups (no global skills) never got a menu
    // entry. Assembly time is the first moment the conversation workspace is
    // known (PLAN_AGENT_SKILLS.md §2.3) — best-effort, never breaks assembly.
    try {
      if (contextProvider.mounted) {
        contextProvider.read<SkillsProvider>().noteProjectSkills(workspacePath);
      }
    } catch (_) {}

    // Agent Skills: resolve `/skill <name>` tokens in user messages. Works
    // in BOTH preload modes — the user-invocation path is independent of the
    // `skill` tool (PLAN_AGENT_SKILLS.md §6.2/§6.3). The invoked skill's
    // content rides the SAME user message (user-turn delivery — a system
    // append made models process the token-stripped remnant as a plain
    // request and never start the skill; 2026-10-06 hands-on fix). Pure
    // function over the in-memory assembly; Hive history is never
    // rewritten.
    var skillDisablesSelfReview = false;
    try {
      final resolution = SkillInvocations.resolveInMessages(
        apiMessages,
        loadSkill: (name) => SkillService.loadSkillByName(
          name,
          workspacePath: workspacePath,
          globalRoot: SkillService.cachedGlobalRoot,
        ),
      );
      skillDisablesSelfReview = resolution.lastUserMessageDisablesSelfReview;
      if (!suppressWarnings && resolution.failedNames.isNotEmpty) {
        final firstName = resolution.failedNames.first;
        final warning =
            l10n?.skillInvocationFailed(firstName) ??
            'Skill "$firstName" is not installed.';
        // Nothing in the app assigns `onShowWarning` (home_page_controller
        // never wires the callbacks), so a misspelled skill name used to fail
        // completely silently — the exact confusion the `/skill` badge was
        // added to remove. Fall back to a direct snackbar.
        if (onShowWarning != null) {
          onShowWarning!(warning);
        } else if (contextProvider.mounted) {
          showAppSnackBar(
            contextProvider,
            message: warning,
            type: NotificationType.warning,
          );
        }
      }
    } catch (_) {}

    // Apply context limit. Local Markdown images are intentionally NOT
    // inlined here anymore: ChatApiService normalizes every local image at
    // transport time (per protocol target / model tier) via
    // VisionRequestImagePlanner.
    if (applyContextLimit) {
      messageBuilderService.applyContextLimit(apiMessages, assistant);
    }

    // The reference index names the conversations; the token itself is data
    // the model must not read as a command, so strip it from the user turn
    // (same contract as Anybuff ADR-41).
    // Gated on the strip plan, not the refs: a renamed conversation can leave
    // zero refs while the old label still has to be removed from the turn.
    if (conversationMentionStripInfos.isNotEmpty) {
      try {
        stripConversationMentionsFromApiMessages(
          apiMessages,
          conversationMentionStripInfos,
        );
      } catch (e) {
        FlutterLogger.log(
          'conversation mention strip failed: $e',
          tag: 'conversation-mentions',
        );
      }
    }

    final toolDefs = generationController.buildToolDefinitions(
      settings,
      assistant,
      providerKey,
      modelId,
      hasBuiltInSearch,
      workspaceEnabled: workspaceResolution?.enabled ?? false,
      workspacePath: workspacePath,
      referencedConversationIds: <String>[
        for (final ref in conversationMentionRefs) ref.id,
      ],
    );

    // The workspace prompt is rendered from the real toolDefs: disabled tools
    // are not advertised, and file_grep / file_view_image /
    // get_console_errors / shell_run are included when offered. It lands after
    // the memory/search/instruction blocks because this is the first point
    // where toolDefs are final; it still precedes the MCP tool policy and the
    // workspace file map.
    final workspacePrompt = buildFileWorkspacePrompt(workspacePath, toolDefs);
    if (workspacePrompt != null) {
      messageBuilderService.appendToSystemMessage(apiMessages, workspacePrompt);
    }

    // Tool usage policies (e.g. `illustrate`) — same-source with toolDefs:
    // inject only when the tool is really advertised in this request. Gemini
    // native built-ins are the documented exception: chat_api_service strips
    // function declarations AFTER assembly, so `forRequest` gates them too.
    final toolPrompt = McpToolPrompts.forRequest(
      defs: toolDefs,
      hasBuiltInSearch: hasBuiltInSearch,
    );
    if (toolPrompt != null) {
      messageBuilderService.appendToSystemMessage(apiMessages, toolPrompt);
    }

    // P2-6 L3 (plan §2.9): workspace file map — a fixed-position tail of the
    // system message listing the tree so the model does not have to discover
    // it through file_list round-trips (or guess paths). Rendered only from
    // stable tree facts (paths + sizes), so an unchanged workspace keeps the
    // system prefix byte-identical across turns. Gated on the SAME predicate
    // that registers the file tools (§2.3.1 doctrine): `file_list` must
    // actually be advertised in this request.
    String? workspaceFileMap;
    if (workspacePath != null &&
        (workspaceResolution?.enabled ?? false) &&
        toolDefs.any((def) {
          try {
            return ((def['function'] as Map)['name'] ?? '').toString() ==
                'file_list';
          } catch (_) {
            return false;
          }
        })) {
      try {
        // Files the agent wrote this conversation (FileRecord persistence)
        // get the `agent-written` marker in the map. Collapse to the active
        // version set first — unselected versions must not vote. Recent-
        // window capped: agent-written files are recent by nature, and a
        // full-timeline per-message sqlite query would tax the every-send
        // assembly path on long conversations.
        final activeMessages = messageBuilderService.collapseVersions(
          messages,
          versionSelections,
          excludedMessageIds: excludedVideoTurnIds,
        );
        final recentMessages = activeMessages.length > 200
            ? activeMessages.sublist(activeMessages.length - 200)
            : activeMessages;
        final toolWrittenPaths = <String>[];
        for (final m in recentMessages) {
          try {
            for (final record in chatService.getMessageFileRecords(m.id)) {
              toolWrittenPaths.add(record.path);
            }
          } catch (_) {}
        }
        final fileMap = await WorkspaceFileMap.build(
          workspacePath: workspacePath,
          toolWrittenAbsolutePaths: toolWrittenPaths,
        );
        if (fileMap.isNotEmpty) {
          // P0-3: keep the rendered map for the helper brief — a spawn must
          // not rescan the workspace during a parent tool call.
          workspaceFileMap = fileMap;
          messageBuilderService.appendToSystemMessage(apiMessages, fileMap);
        }
      } catch (e) {
        // The map is a navigation aid only — never break assembly over it.
        FlutterLogger.log(
          'workspace file map failed: $e',
          tag: 'workspace-map',
        );
      }
    }

    // Cross-conversation reference (evaluation C′ §5.2/§5.3): a frozen
    // directory placed at the TAIL of the system message — after the
    // workspace file map — so a rebuild invalidates only the history that
    // follows it, never the memory / search / instruction / workspace prefix.
    // The snapshot service returns the cached bytes unless the provider
    // prefix cache is already cold. Fail-open: reference is an aid, never a
    // reason to break assembly.
    if (includeRecentChatsReference &&
        assistant?.enableRecentChatsReference == true) {
      try {
        final recentChats = await messageBuilderService
            .renderRecentChatsSnapshot(
              assistant,
              currentConversationId: currentConversation?.id,
              messages: messages,
              supportsTools: supportsTools,
              readOnly: recentChatsReadOnly,
            );
        if (recentChats != null && recentChats.trim().isNotEmpty) {
          messageBuilderService.appendToSystemMessage(apiMessages, recentChats);
        }
      } catch (e) {
        FlutterLogger.log(
          'recent chats injection failed: $e',
          tag: 'recent-chats',
        );
      }
    }

    // Explicit conversation references sit after the recent-chats snapshot:
    // a per-message reference is the strongest signal the user can give.
    if (conversationMentionRefs.isNotEmpty) {
      try {
        messageBuilderService.appendToSystemMessage(
          apiMessages,
          buildConversationReferencesBlock(
            conversationMentionRefs,
            // Gemini native built-ins strip every function declaration AFTER
            // assembly, so the tool only really exists when none is active.
            supportsTools:
                !hasBuiltInSearch &&
                toolDefs.any((def) {
                  try {
                    return ((def['function'] as Map)['name'] ?? '')
                            .toString() ==
                        'read_conversation';
                  } catch (_) {
                    return false;
                  }
                }),
          ),
        );
      } catch (e) {
        FlutterLogger.log(
          'conversation reference block failed: $e',
          tag: 'conversation-mentions',
        );
      }
    }

    // §2.3.1: the predicate and the actual tool list must agree. Log any
    // drift and trust the tool list (it is what the model really receives).
    final toolHasTodo = toolDefs.any((def) {
      try {
        return ((def['function'] as Map)['name'] ?? '').toString() ==
            todoToolName;
      } catch (_) {
        return false;
      }
    });
    if (toolHasTodo != hasWriteTodos) {
      FlutterLogger.log(
        'write_todos gating drift: predicate=$hasWriteTodos '
        'toolDefs=$toolHasTodo',
        tag: 'todo-projection',
      );
    }
    if (shouldAppendTodoStatePair(
      toolHasTodo: toolHasTodo,
      hasBuiltInSearch: hasBuiltInSearch,
      state: todoState,
    )) {
      try {
        appendTodoStatePair(apiMessages, todoState!);
      } catch (e) {
        FlutterLogger.log(
          'appendTodoStatePair failed: $e',
          tag: 'todo-projection',
        );
      }
    }

    // Test doubles may not implement every SettingsProvider getter.
    var sendToolImages = true;
    try {
      sendToolImages = settings.sendToolImages;
    } catch (_) {}

    // P1-4: helper tokens are reported through the launch config and folded
    // into the terminal usage by the orchestrator (totalTokens only; the
    // context ring must not move).
    final subagentUsage = SubagentUsageAccumulator();
    final parentContext = SubagentParentContext(initialMessages: apiMessages);
    // Built even when the parent model has no tool support: a direct
    // `@profile` delegation must still be able to run a text-only helper.
    final subagentLaunch = SubagentLaunchConfig(
      providerKey: providerKey,
      modelId: modelId,
      tools: toolDefs,
      extraHeaders: generationController.buildCustomHeaders(assistant),
      extraBody: generationController.buildCustomBody(assistant),
      maxTokens: assistant?.maxTokens,
      temperature: assistant?.temperature,
      topP: assistant?.topP,
      thinkingBudget: assistant?.thinkingBudget ?? settings.thinkingBudget,
      toolImagesEnabled: sendToolImages,
      projectInstructions: assistant?.systemPrompt,
      workspaceFileMap: workspaceFileMap,
      parentContext: parentContext,
      onUsage: (tokens, usage) {
        subagentUsage.addWithUsage(tokens, usage);
      },
    );
    final answerReviewSignals = AnswerReviewTurnSignals(
      skillDisablesSelfReview: skillDisablesSelfReview,
    );
    final onToolCall = toolDefs.isNotEmpty
        ? generationController.buildToolCallHandler(
            settings,
            assistant,
            conversationId: currentConversation?.id,
            messageId: assistantMessageId,
            workspacePath: workspacePath,
            // P2-3/P1-6: `spawn_subagent` inherits the generation snapshot —
            // provider/model, the tools actually advertised here, the
            // assistant's custom headers/body + output cap, the run's sampling
            // settings, and the brief material (P0-3).
            subagentContext: subagentLaunch,
            answerReviewSignals: answerReviewSignals,
            // Attachments of the ACTIVE user message are the only extra
            // source `generate_image({images: [...]})` may use beyond the
            // workspace and the exact-path ledger (ADR-17).
            currentUserImagePaths: lastUserImagePaths,
          )
        : null;

    return PreparedGeneration(
      apiMessages: apiMessages,
      toolDefs: toolDefs,
      onToolCall: onToolCall,
      hasBuiltInSearch: hasBuiltInSearch,
      lastUserImagePaths: lastUserImagePaths,
      toolImagePolicy: ToolImagePolicy(
        workspaceRoot: workspacePath,
        enabled: sendToolImages,
      ),
      subagentUsage: subagentUsage,
      subagentLaunch: subagentLaunch,
      workspacePath: workspacePath,
      answerReviewSignals: answerReviewSignals,
    );
  }

  /// Create user message from input data.
  Future<ChatMessage> createUserMessage({
    required String conversationId,
    required ChatInputData input,
    required Assistant? assistant,
  }) async {
    final content = input.text.trim();
    final imageMarkers = input.imagePaths.map((p) => '\n[image:$p]').join();
    final docMarkers = input.documents
        .map((d) => '\n[file:${d.path}|${d.fileName}|${d.mime}]')
        .join();

    final processedUserText = applyAssistantRegexes(
      content,
      assistant: assistant,
      scope: AssistantRegexScope.user,
      visual: false,
    );

    final message = await chatService.addMessage(
      conversationId: conversationId,
      role: 'user',
      content: processedUserText + imageMarkers + docMarkers,
    );
    await _freezeConversationMentions(
      message: message,
      text: processedUserText,
      assistant: assistant,
    );
    return message;
  }

  /// Captures the ids behind the `@conv:` tokens of a new user message.
  ///
  /// Assembly later prefers these ids over re-parsing the title, so a rename
  /// keeps the reference alive and the stored label keeps stripping the old
  /// token. Fail-open: a missed freeze only restores the old title behaviour.
  Future<void> _freezeConversationMentions({
    required ChatMessage message,
    required String text,
    required Assistant? assistant,
  }) async {
    if (!text.contains('@conv:')) return;
    try {
      final conversation = chatService.getConversation(message.conversationId);
      if (conversation == null) return;
      final known = conversationMentionInfos(
        chatService.getAllConversations(),
        assistantId: conversation.assistantId ?? assistant?.id ?? '',
        excludeConversationId: conversation.id,
      );
      if (known.isEmpty) return;
      final hits = extractConversationMentionHits(text, known);
      if (hits.isEmpty) return;
      await ConversationMentionStore.instance.save(
        message.id,
        <FrozenConversationMention>[
          for (final hit in hits)
            FrozenConversationMention(id: hit.conversationId, label: hit.label),
        ],
      );
    } catch (e) {
      FlutterLogger.log(
        'conversation mention freeze failed: $e',
        tag: 'conversation-mentions',
      );
    }
  }

  /// Create assistant message placeholder.
  Future<ChatMessage> createAssistantPlaceholder({
    required String conversationId,
    required String modelId,
    required String providerKey,
    String? groupId,
    int version = 0,
  }) async {
    return chatService.addMessage(
      conversationId: conversationId,
      role: 'assistant',
      content: '',
      modelId: modelId,
      providerId: providerKey,
      isStreaming: true,
      groupId: groupId,
      version: version,
    );
  }

  /// Initialize reasoning state for a message if reasoning is enabled.
  Future<void> initializeReasoningState({
    required String messageId,
    required bool enableReasoning,
  }) async {
    if (enableReasoning) {
      final rd = stream_ctrl.ReasoningData();
      streamController.reasoning[messageId] = rd;
      await chatService.updateMessage(
        messageId,
        reasoningStartAt: DateTime.now(),
      );
    }
  }

  /// Build GenerationContext for streaming.
  stream_ctrl.GenerationContext buildGenerationContext({
    required ChatMessage assistantMessage,
    required PreparedGeneration prepared,
    required List<String> userImagePaths,
    required String providerKey,
    required String modelId,
    required Assistant? assistant,
    required SettingsProvider settings,
    required bool supportsReasoning,
    required bool enableReasoning,
    required bool generateTitleOnFinish,
  }) {
    return stream_ctrl.GenerationContext(
      assistantMessage: assistantMessage,
      apiMessages: prepared.apiMessages,
      userImagePaths: userImagePaths,
      providerKey: providerKey,
      modelId: modelId,
      assistant: assistant,
      settings: settings,
      config: settings.getProviderConfig(providerKey),
      toolDefs: prepared.toolDefs,
      onToolCall: prepared.onToolCall,
      extraHeaders: generationController.buildCustomHeaders(assistant),
      extraBody: generationController.buildCustomBody(assistant),
      supportsReasoning: supportsReasoning,
      enableReasoning: enableReasoning,
      streamOutput: assistant?.streamOutput ?? true,
      generateTitleOnFinish: generateTitleOnFinish,
      toolImagePolicy: prepared.toolImagePolicy,
      subagentUsage: prepared.subagentUsage,
      workspacePath: prepared.workspacePath,
      subagentLaunch: prepared.subagentLaunch,
      answerReviewSignals: prepared.answerReviewSignals,
    );
  }

  /// Whether the target provider uses the Google Gemini wire. Thought
  /// signatures must only travel back to the provider that produced them.
  bool _isGoogleProviderKey(SettingsProvider settings, String providerKey) {
    final cfg = settings.getProviderConfig(providerKey);
    return ProviderConfig.classify(cfg.id, explicitType: cfg.providerType) ==
        ProviderKind.google;
  }

  /// Get current model and provider from assistant or global settings.
  ({String? providerKey, String? modelId}) getModelConfig(
    SettingsProvider settings,
    Assistant? assistant,
  ) {
    return (
      providerKey:
          assistant?.chatModelProvider ?? settings.currentModelProvider,
      modelId: assistant?.chatModelId ?? settings.currentModelId,
    );
  }

  /// Calculate version info for regeneration.
  ({String? targetGroupId, int nextVersion, int lastKeep})
  calculateRegenerationVersioning({
    required ChatMessage message,
    required List<ChatMessage> messages,
    required bool assistantAsNewReply,
  }) {
    final idx = messages.indexWhere((m) => m.id == message.id);
    if (idx < 0) {
      return (targetGroupId: null, nextVersion: 0, lastKeep: -1);
    }

    String? targetGroupId;
    int nextVersion = 0;
    int lastKeep;

    if (message.role == 'assistant') {
      lastKeep = idx;
      if (assistantAsNewReply) {
        targetGroupId = null;
        nextVersion = 0;
      } else {
        targetGroupId = message.groupId ?? message.id;
        int maxVer = -1;
        for (final m in messages) {
          final gid = (m.groupId ?? m.id);
          if (gid == targetGroupId) {
            if (m.version > maxVer) maxVer = m.version;
          }
        }
        nextVersion = maxVer + 1;
      }
    } else {
      // User message
      final userGroupId = message.groupId ?? message.id;
      int userFirst = -1;
      for (int i = 0; i < messages.length; i++) {
        final gid0 = (messages[i].groupId ?? messages[i].id);
        if (gid0 == userGroupId) {
          userFirst = i;
          break;
        }
      }
      if (userFirst < 0) userFirst = idx;

      int aid = -1;
      for (int i = userFirst + 1; i < messages.length; i++) {
        if (messages[i].role == 'assistant') {
          aid = i;
          break;
        }
      }

      if (aid >= 0) {
        lastKeep = aid;
        targetGroupId = messages[aid].groupId ?? messages[aid].id;
        int maxVer = -1;
        for (final m in messages) {
          final gid = (m.groupId ?? m.id);
          if (gid == targetGroupId) {
            if (m.version > maxVer) maxVer = m.version;
          }
        }
        nextVersion = maxVer + 1;
      } else {
        lastKeep = userFirst;
        targetGroupId = null;
        nextVersion = 0;
      }
    }

    return (
      targetGroupId: targetGroupId,
      nextVersion: nextVersion,
      lastKeep: lastKeep,
    );
  }

  /// Remove trailing messages after regeneration cut point.
  Future<List<String>> removeTrailingMessages({
    required List<ChatMessage> messages,
    required int lastKeep,
    required String? targetGroupId,
  }) async {
    if (lastKeep >= messages.length - 1) {
      return const [];
    }

    // Collect groups that appear at or before lastKeep
    final keepGroups = <String>{};
    for (int i = 0; i <= lastKeep && i < messages.length; i++) {
      final g = (messages[i].groupId ?? messages[i].id);
      keepGroups.add(g);
    }
    if (targetGroupId != null) keepGroups.add(targetGroupId);

    final trailing = messages.sublist(lastKeep + 1);
    final removeIds = <String>[];
    for (final m in trailing) {
      final gid = (m.groupId ?? m.id);
      final shouldKeep = keepGroups.contains(gid);
      if (!shouldKeep) removeIds.add(m.id);
    }

    for (final id in removeIds) {
      try {
        await chatService.deleteMessage(id);
      } catch (_) {}
      streamController.reasoning.remove(id);
      streamController.toolParts.remove(id);
      streamController.reasoningSegments.remove(id);
    }

    return removeIds;
  }

  /// Build user image paths considering OCR mode and the native-video policy.
  ///
  /// Video paths only stay on the planner path for Gemini / OpenAI-compatible
  /// chat when [nativePolicy] allows native video. Responses hosted video is
  /// carried by `_native_media`; unsupported models/providers must never send
  /// the video (and never a fake placeholder). A null policy keeps the legacy
  /// unfiltered behaviour for callers without capability context.
  List<String> buildUserImagePaths({
    required ChatInputData? input,
    required List<String> lastUserImagePaths,
    required SettingsProvider settings,
    NativeInputPolicy? nativePolicy,
  }) {
    final bool ocrActive =
        settings.ocrEnabled &&
        settings.ocrModelProvider != null &&
        settings.ocrModelId != null;

    if (ocrActive) {
      return const <String>[];
    }

    final allowPlannerVideo =
        nativePolicy == null ||
        (nativePolicy.nativeVideo &&
            nativePolicy.protocol != NativeInputProtocol.responses);
    bool keepPath(String path) =>
        allowPlannerVideo || !isVideoAttachmentPath(path);

    if (input != null) {
      final currentVideoPaths = <String>[
        for (final d in input.documents)
          if (d.mime.toLowerCase().startsWith('video/')) d.path,
      ].where(keepPath).toList();
      return <String>[
        ...input.imagePaths.where(keepPath),
        ...currentVideoPaths,
      ];
    }

    return lastUserImagePaths.where(keepPath).toList();
  }
}
