import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';

import '../../models/assistant.dart';
import '../../models/chat_message.dart';
import '../../models/conversation.dart';
import '../../providers/model_provider.dart';
import '../../providers/settings_provider.dart';
import '../agent/agent_orchestrator.dart';
import '../agent/answer_review.dart';
import '../api/builtin_tools.dart';
import '../api/chat_api_service.dart';
import '../search/search_tool_service.dart';
import 'chat_service.dart';
import 'prompt_transformer.dart';
import 'tool_replay.dart';

/// 已準備好的單一 LLM turn 請求（context、system prompt、search tool 皆已組裝）。
class ChatTurnRequest {
  ChatTurnRequest({
    required this.config,
    required this.modelId,
    required this.apiMessages,
    required this.thinkingBudget,
    this.temperature,
    this.topP,
    this.maxTokens,
    required this.toolDefs,
    this.onToolCall,
    this.webFetchEnabled = true,
    this.conversationId,
  });

  final ProviderConfig config;
  final String modelId;
  final List<Map<String, dynamic>> apiMessages;
  final int? thinkingBudget;
  final double? temperature;
  final double? topP;
  final int? maxTokens;
  final List<Map<String, dynamic>> toolDefs;
  final ToolCallHandler? onToolCall;
  final bool webFetchEnabled;
  final String? conversationId;
}

/// 進行中 LLM turn 的控制 handle。
///
/// 對應現行 voice chat 的 `_streamSub` / `_streamDone` 取消模式：pause / cleanup
/// 呼叫 [cancel]；[done] 保證在最終 DB flush 完成後 complete（含 cancel 路徑，
/// 確保 assistant message 以 `isStreaming: false` 收尾）。
class ChatTurnHandle {
  ChatTurnHandle._(this.assistantMessageId, this._service);

  final ChatTurnService _service;
  final String assistantMessageId;

  final Completer<void> _done = Completer<void>();
  StreamSubscription<ChatStreamChunk>? _sub;
  Timer? _persistTimer;
  // 節流寫入串列（FIFO）：每次寫入都串接在前一次之後，確保「最終 flush
  // （isStreaming: false）」必定是最後一次寫入（last-write-wins），
  // 杜絕「節流寫入晚於最終 flush」導致訊息卡在 isStreaming: true 的競態。
  Future<void> _persistInFlight = Future<void>.value();
  String _fullContent = '';
  bool _finished = false;

  /// 累積的完整回應內容。
  String get fullContent => _fullContent;

  /// 在 stream 自然結束 / 錯誤 / [cancel] 後 complete（最終 DB 寫入已完成）。
  Future<void> get done => _done.future;

  /// 取消 stream 並確保 DB 收尾（`isStreaming: false`）。
  Future<void> cancel() async {
    await _sub?.cancel();
    _sub = null;
    await _finish();
  }

  void _appendChunk(String delta) {
    _fullContent += delta;
  }

  /// L1 retry boundary: discard the previous attempt's partial content so
  /// the retry's regenerated answer replaces it instead of concatenating
  /// (mirrors chat_actions._resetStreamForRetry). The persist queue is
  /// flushed through [_schedulePersist] by the new attempt's first chunk;
  /// [onChunk] is NOT fired here so the UI keeps the old text until real
  /// new content arrives (same UX as the main chat's bubble reset).
  void _resetContentForRetry() {
    _fullContent = '';
  }

  /// 3.2-5：Streaming 持久化節流 — 以 300ms 計時器 batch `updateMessage`，
  /// 避免逐 chunk 寫 DB（長回應 DB 寫入次數顯著下降）。
  void _schedulePersist() {
    _persistTimer?.cancel();
    _persistTimer = Timer(const Duration(milliseconds: 300), () async {
      _persistTimer = null;
      // 若已進入最終 flush（_finished），直接跳過：_finish 保證以
      // isStreaming: false 寫入最終狀態，避免與最終寫入競態。
      if (_finished) return;
      _persistInFlight = _persistInFlight.then(
        (_) => _service._persist(this, isStreaming: true),
      );
      await _persistInFlight;
    });
  }

  Future<void> _finish() async {
    if (_finished) return;
    _finished = true;
    _persistTimer?.cancel();
    _persistTimer = null;
    // 依序寫入：等所有已排程的節流寫入完成後，才寫最終 flush（isStreaming: false）。
    _persistInFlight = _persistInFlight.then(
      (_) => _service._persist(this, isStreaming: false),
    );
    await _persistInFlight;
    if (!_done.isCompleted) _done.complete();
  }
}

/// 共用 LLM 送訊服務（Phase 3 任務 3.2）。
///
/// 職責：
/// 1. Context 組裝：truncateIndex 裁切、版本收斂（collapseVersions）、過濾空內容。
/// 2. System prompt placeholder 注入（PromptTransformer）。
/// 3. Search tool 注入（含 hasBuiltInSearch 判定）。
/// 4. 呼叫 [ChatApiService.sendMessageStream]，回傳統一包裝（stream + cancel
///    handle + onChunk 回調），支援 voice chat 的 `_streamSub` / `_streamDone`
///    取消模式。
/// 5. Streaming 持久化節流（見 [ChatTurnHandle._schedulePersist]）。
class ChatTurnService {
  ChatTurnService({required this.chatService, AgentOrchestrator? orchestrator})
    : _orchestrator = orchestrator ?? AgentOrchestrator();

  final ChatService chatService;

  /// P0-3: voice turns run through the same kernel driver as text chat — the
  /// transport is single-round only and never executes tools itself.
  final AgentOrchestrator _orchestrator;

  /// 3.2-1：Context 組裝 — truncateIndex 裁切 → 版本收斂 → 過濾空內容 → API messages。
  ///
  /// [includeToolMessages] 為 true 時，將已完成的 assistant 工具事件以
  /// OpenAI 中立格式（tool_calls + role:'tool'）重放，讓模型跨輪記住工具結果。
  /// [includeGeminiThoughtSignatures] defaults to false: only
  /// [prepareTurnRequest] opts in after resolving the target provider, so a
  /// direct caller cannot leak a Gemini annotation to a non-Google transport.
  List<Map<String, dynamic>> buildApiMessages({
    required Conversation conversation,
    required List<ChatMessage> messages,
    required Map<String, int> versionSelections,
    bool includeToolMessages = false,
    bool includeGeminiThoughtSignatures = false,
  }) {
    final tIndex = conversation.truncateIndex;
    // `<=` (not `<`): a boundary at the tail means "everything is isolated"
    // and must slice to empty — the same contract as MessageBuilderService.
    // With `<`, voice turns silently sent the full history after 隔離上下文.
    final List<ChatMessage> sourceAll =
        (tIndex >= 0 && tIndex <= messages.length)
        ? messages.sublist(tIndex)
        : List<ChatMessage>.of(messages);

    final List<ChatMessage> source = _collapseVersions(
      sourceAll,
      versionSelections,
    );

    // 注意：map literal 必須明確標註 <String, dynamic>{...}，否則執行期型別會是
    // _Map<String, String>（literal 值都是 String），而後續 prepareTurnRequest 的
    // apiMessages.insert(0, {'role':'system', ...}) 會因靜態型別 List<Map<String,
    // dynamic>> 被推斷為 _Map<String, dynamic>，insert 時拋出
    // 「'_Map<String, dynamic>' is not a subtype of 'Map<String, String>'」的
    // 執行期型別錯誤（Phase 3 回歸，v1.10.1 的 var 推斷不會觸發）。
    final out = <Map<String, dynamic>>[];
    for (final m in source) {
      if (includeToolMessages && m.role == 'assistant') {
        // §9.5.2: replay only completed/denied pairs. Pending and interrupted
        // events are omitted as a pair; a pending approval-protocol payload
        // is never mistaken for a tool result. `denied` replays its denial
        // JSON. This mirrors MessageBuilderService so voice chat and text
        // chat assemble identical histories.
        final pairs = buildToolReplayPairs(
          chatService.getToolEvents(m.id),
          messageId: m.id,
        );
        if (pairs.isNotEmpty) {
          final calls = <Map<String, dynamic>>[];
          final toolMessages = <Map<String, dynamic>>[];
          for (final pair in pairs) {
            Map<String, dynamic> args = const <String, dynamic>{};
            final a = pair.event['arguments'];
            if (a is Map) {
              args = a.map((k, v) => MapEntry(k.toString(), v));
            }
            String argumentsJson = '{}';
            try {
              argumentsJson = jsonEncode(args);
            } catch (_) {}
            calls.add({
              'id': pair.toolCallId,
              'type': 'function',
              'function': {'name': pair.toolName, 'arguments': argumentsJson},
            });
            final imageSha256 = pair.event['imageSha256'];
            toolMessages.add({
              'role': 'tool',
              'name': pair.toolName,
              'tool_call_id': pair.toolCallId,
              'content': pair.content,
              // Path trust never comes from persisted extras; only the
              // in-memory ledger can grant an outside-workspace path.
              if (imageSha256 is String && imageSha256.trim().isNotEmpty)
                '_tool_image_sha256': imageSha256,
            });
          }

          // P1-3 fix: re-attach persisted reasoning-echo fields —
          // DeepSeek thinking mode rejects an assistant `tool_calls`
          // message without `reasoning_content` (HTTP 400).
          String? reasoningContent;
          final reasoningDetails = <dynamic>[];
          for (final pair in pairs) {
            final rc = pair.event['reasoning_content'];
            if (reasoningContent == null && rc is String && rc.isNotEmpty) {
              reasoningContent = rc;
            }
            final rd = pair.event['reasoning_details'];
            // First-wins (matching reasoningContent): the write side
            // persists the round's echo onto every placeholder event, so a
            // multi-call round would otherwise duplicate the same details
            // list N times.
            if (reasoningDetails.isEmpty && rd is List && rd.isNotEmpty) {
              reasoningDetails.addAll(rd);
            }
          }
          // P1-3 fix (2026-09-11): heal pre-fix history — fall back to
          // the assistant message's own reasoningText when the events
          // carry no echo (same reasoning stream the transport echoes;
          // DeepSeek thinking mode requires the field on the replayed
          // assistant tool_calls message).
          if (reasoningContent == null && (m.reasoningText ?? '').isNotEmpty) {
            reasoningContent = m.reasoningText;
          }
          out.add(<String, dynamic>{
            'role': 'assistant',
            'content': '\n\n',
            'tool_calls': calls,
            if (reasoningContent != null) 'reasoning_content': reasoningContent,
            if (reasoningDetails.isNotEmpty)
              'reasoning_details': reasoningDetails,
          });
          out.addAll(toolMessages);
        }
      }
      if (m.content.isEmpty) continue;
      final isAssistant = m.role == 'assistant';
      var content = m.content;
      final hasProvider = (m.providerId ?? '').trim().isNotEmpty;
      if (isAssistant && includeGeminiThoughtSignatures) {
        final signature = chatService.getGeminiThoughtSignature(m.id);
        if (signature != null && signature.isNotEmpty) {
          content = ChatApiService.appendGeminiThoughtSignature(
            content,
            signature,
          );
        }
      }
      out.add(<String, dynamic>{
        'role': isAssistant ? 'assistant' : 'user',
        'content': content,
        if (isAssistant && hasProvider && includeGeminiThoughtSignatures)
          '_provider_id': m.providerId,
      });
    }
    return out;
  }

  /// 3.2-2/3：組裝完整請求（system prompt 注入 + search tool 注入）。
  ChatTurnRequest prepareTurnRequest({
    required Conversation conversation,
    required List<ChatMessage> messages,
    required Map<String, int> versionSelections,
    required String providerKey,
    required String modelId,
    required SettingsProvider settings,
    required Assistant? assistant,
    required BuildContext context,
    required String userNickname,
    String? memoryBlock,
  }) {
    final targetConfig = settings.getProviderConfig(providerKey);
    final includeGeminiThoughtSignatures =
        ProviderConfig.classify(
          targetConfig.id,
          explicitType: targetConfig.providerType,
        ) ==
        ProviderKind.google;
    var apiMessages = buildApiMessages(
      conversation: conversation,
      messages: messages,
      versionSelections: versionSelections,
      includeToolMessages: settings.replayToolResults,
      includeGeminiThoughtSignatures: includeGeminiThoughtSignatures,
    );

    // 注入 system prompt（placeholder 替換）
    if ((assistant?.systemPrompt.trim().isNotEmpty ?? false)) {
      final vars = PromptTransformer.buildPlaceholders(
        context: context,
        assistant: assistant!,
        modelId: modelId,
        modelName: modelId,
        userNickname: userNickname,
      );
      final sys = PromptTransformer.replacePlaceholders(
        assistant.systemPrompt,
        vars,
      );
      apiMessages.insert(0, {'role': 'system', 'content': sys});
    }

    // Voice path reads memory only (M2-7): no memory tools are registered and
    // nothing is written from the realtime call flow.
    if (memoryBlock != null && memoryBlock.trim().isNotEmpty) {
      if (apiMessages.isNotEmpty && apiMessages.first['role'] == 'system') {
        apiMessages[0]['content'] =
            '${apiMessages[0]['content'] ?? ''}\n\n${memoryBlock.trim()}';
      } else {
        apiMessages.insert(0, {
          'role': 'system',
          'content': memoryBlock.trim(),
        });
      }
    }

    final supportsTools = isToolModel(settings, providerKey, modelId);
    final hasBuiltInSearch = _hasBuiltInSearch(settings, providerKey, modelId);

    final List<Map<String, dynamic>> toolDefs = <Map<String, dynamic>>[];
    ToolCallHandler? onToolCall;

    if (settings.searchEnabled && !hasBuiltInSearch) {
      final prompt = SearchToolService.getSystemPrompt();
      if (apiMessages.isNotEmpty && apiMessages.first['role'] == 'system') {
        apiMessages[0]['content'] =
            '${apiMessages[0]['content'] ?? ''}\n\n$prompt';
      } else {
        apiMessages.insert(0, {'role': 'system', 'content': prompt});
      }
    }

    if (settings.searchEnabled && !hasBuiltInSearch && supportsTools) {
      toolDefs.add(SearchToolService.getToolDefinition());
    }

    if (toolDefs.isNotEmpty) {
      onToolCall = (name, args, {String? toolCallId}) async {
        if (name == SearchToolService.toolName && settings.searchEnabled) {
          final q = (args['query'] ?? '').toString();
          return await SearchToolService.executeSearch(q, settings);
        }
        return '';
      };
    }

    var webFetchEnabled = true;
    try {
      webFetchEnabled = settings.webFetchEnabled;
    } on NoSuchMethodError {
      // Test doubles may not implement every SettingsProvider getter.
    }
    return ChatTurnRequest(
      config: targetConfig,
      modelId: modelId,
      apiMessages: apiMessages,
      thinkingBudget: assistant?.thinkingBudget ?? settings.thinkingBudget,
      temperature: assistant?.temperature,
      topP: assistant?.topP,
      maxTokens: assistant?.maxTokens,
      toolDefs: toolDefs,
      onToolCall: onToolCall,
      webFetchEnabled: webFetchEnabled,
      conversationId: conversation.id,
    );
  }

  /// 3.2-4：啟動 turn — 送 stream + 節流持久化。
  ///
  /// [onChunk] 每個 chunk 回呼（供 UI 即時更新字幕）；[onError] 在 stream
  /// 錯誤 / 建立失敗時回呼。回傳的 [ChatTurnHandle] 支援 [ChatTurnHandle.cancel]
  /// 取消（pause / cleanup 使用）。
  ChatTurnHandle startTurn({
    required ChatTurnRequest request,
    required String assistantMessageId,
    void Function(String fullContent)? onChunk,
    void Function(String error)? onError,
    void Function(int attempt, int maxAttempts, String errorKind)? onRetry,
  }) {
    final handle = ChatTurnHandle._(assistantMessageId, this);
    // 安全網：若 _run 因任何原因失敗（理論上不會），確保 handle.done 仍會完成，
    // 避免呼叫端（voice chat 的 _sendToLLM）卡在 await handle.done。
    unawaited(
      _run(handle, request, onChunk, onError, onRetry).catchError((
        Object e,
      ) async {
        onError?.call(e.toString());
        await handle._finish();
      }),
    );
    return handle;
  }

  Future<void> _run(
    ChatTurnHandle handle,
    ChatTurnRequest request,
    void Function(String fullContent)? onChunk,
    void Function(String error)? onError,
    void Function(int attempt, int maxAttempts, String errorKind)? onRetry,
  ) async {
    // The kernel driver is async* as well: creation never throws synchronously,
    // transport errors arrive through the stream's onError.
    final stream = _orchestrator.run(
      config: request.config,
      modelId: request.modelId,
      messages: request.apiMessages,
      userImagePaths: const [],
      thinkingBudget: request.thinkingBudget,
      temperature: request.temperature,
      topP: request.topP,
      maxTokens: request.maxTokens,
      tools: request.toolDefs.isEmpty ? null : request.toolDefs,
      onToolCall: request.onToolCall,
      extraHeaders: null,
      extraBody: null,
      webFetchEnabled: request.webFetchEnabled,
      streamOutput: true,
      requestId: request.conversationId ?? handle.assistantMessageId,
      sessionId: request.conversationId,
      // Answer Review v1: the voice path is an explicit opt-out (§5.2
      // invariant 11). The default is off too — this marker only guards
      // against a future default flip.
      answerReview: const AnswerReviewConfig.off(),
    );
    handle._sub = stream.listen(
      (chunk) {
        // Forward L1 retry / silent-interrupt status chunks so the
        // voice-chat UI can show "正在重試 X/3…" feedback if it wants
        // to. The current voice controller doesn't pass an [onRetry]
        // hook, so this is a no-op there.
        if (chunk.errorKind != null && chunk.attempt != null) {
          // L1 retry: the new attempt re-issues the SAME request and
          // regenerates the whole answer, so the previous attempt's
          // accumulated content must be discarded — otherwise the two
          // attempts' full answers concatenate onto one message (the
          // "answered 4×" regression surfaced by the legacy-loop flags
          // fix; chat_actions._resetStreamForRetry does the same for
          // the main chat path).
          handle._resetContentForRetry();
          unawaited(
            chatService.removeGeminiThoughtSignature(handle.assistantMessageId),
          );
          onRetry?.call(
            chunk.attempt!,
            chunk.maxAttempts ?? 3,
            chunk.errorKind!,
          );
          return;
        }
        if ((chunk.toolImageStatuses ?? const []).isNotEmpty) {
          // UI-only send metadata; the voice path has no tool-image cards.
          return;
        }
        final captured = ChatApiService.stripGeminiThoughtSignature(
          chunk.content,
        );
        final signature = captured.payload;
        if (signature != null && signature.isNotEmpty) {
          unawaited(
            chatService.setGeminiThoughtSignature(
              handle.assistantMessageId,
              signature,
            ),
          );
        }
        handle._appendChunk(captured.cleaned);
        onChunk?.call(handle.fullContent);
        handle._schedulePersist();
      },
      onError: (Object e) {
        onError?.call(e.toString());
        unawaited(handle._finish());
      },
      onDone: () {
        unawaited(handle._finish());
      },
      cancelOnError: true,
    );
  }

  Future<void> _persist(
    ChatTurnHandle handle, {
    required bool isStreaming,
  }) async {
    try {
      await chatService.updateMessage(
        handle.assistantMessageId,
        content: handle.fullContent,
        isStreaming: isStreaming,
      );
    } catch (_) {
      // 忽略：持久化失敗不中斷 stream
    }
  }

  /// 模型是否支援 tool calling（modelOverrides 優先，其次 ModelRegistry.infer）。
  static bool isToolModel(
    SettingsProvider settings,
    String providerKey,
    String modelId,
  ) {
    final cfg = settings.getProviderConfig(providerKey);
    // Shared resolver: upstream `apiModelId` + catalog + override, so a
    // catalog-only ability survives an auto-cleaned override.
    return ModelRegistry.effectiveForModel(
      cfg,
      modelId,
    ).abilities.contains(ModelAbility.tool);
  }

  /// Provider-side search / Gemini built-in detection for the voice turn.
  /// Uses the same `builtInTools` truth source as text generation.
  static bool _hasBuiltInSearch(
    SettingsProvider settings,
    String providerKey,
    String modelId,
  ) {
    final cfg = settings.getProviderConfig(providerKey);
    return BuiltInToolsHelper.isNativeWebSearchEnabled(
      cfg: cfg,
      modelId: modelId,
    );
  }

  /// 版本收斂：同一 groupId 的訊息只保留使用者選定（或最後）版本。
  List<ChatMessage> _collapseVersions(
    List<ChatMessage> items,
    Map<String, int> versionSelections,
  ) {
    final Map<String, List<ChatMessage>> byGroup =
        <String, List<ChatMessage>>{};
    final List<String> order = <String>[];
    for (final m in items) {
      final gid = (m.groupId ?? m.id);
      final list = byGroup.putIfAbsent(gid, () {
        order.add(gid);
        return <ChatMessage>[];
      });
      list.add(m);
    }
    for (final e in byGroup.entries) {
      e.value.sort((a, b) => a.version.compareTo(b.version));
    }
    final out = <ChatMessage>[];
    for (final gid in order) {
      final vers = byGroup[gid]!;
      final sel = versionSelections[gid];
      final idx = (sel != null && sel >= 0 && sel < vers.length)
          ? sel
          : (vers.length - 1);
      out.add(vers[idx]);
    }
    return out;
  }
}
