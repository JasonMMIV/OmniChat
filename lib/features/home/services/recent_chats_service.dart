import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/models/assistant.dart';
import '../../../core/models/chat_message.dart';
import '../../../core/models/context_checkpoint.dart';
import '../../../core/models/conversation.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/api/chat_api_service.dart';
import '../../../core/services/api/stream_retry_policy.dart'
    show ApiHttpException;
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/chat/compression/context_projection.dart';
import '../../../core/services/chat/recent_chats_prompts.dart';
import '../../../core/services/chat/recent_chats_reference.dart';
import '../../../core/services/chat/recent_chats_snapshot.dart';
import '../../../core/services/chat/recent_chats_snapshot_store.dart';
import '../../../core/services/logging/flutter_logger.dart';

enum RecentChatsDigestOutcome { generated, skipped, rateLimited, failed }

/// Digest pipeline for cross-conversation reference (evaluation §5.6/§5.7).
///
/// Triggers are owned by `RecentChatsDigestScheduler`: turn end schedules a
/// 120 s idle debounce, app-background / conversation-switch flushes, and app
/// start runs a strictly throttled backfill. This service only knows how to
/// produce one digest.
class RecentChatsService {
  RecentChatsService({
    required this._chatService,
    required this._contextProvider,
    RecentChatsSnapshotStore? store,
    DateTime Function()? clock,
  }) : _store = store ?? RecentChatsSnapshotStore.instance,
       _now = clock ?? DateTime.now;

  final ChatService _chatService;
  final BuildContext _contextProvider;
  final RecentChatsSnapshotStore _store;
  final DateTime Function() _now;

  /// One generation per conversation, even when the idle scheduler and the
  /// startup backfill both reach the same conversation. A duplicate call is a
  /// cheap `skipped`, never a second model request.
  final Set<String> _inFlight = <String>{};

  /// Digest output is intentionally short (200-300 characters). The cap keeps
  /// a chatty reasoning model from spending the whole budget.
  static const int digestMaxTokens = 600;
  static const int digestMaxTokensAfterThinkingFallback = 1500;

  /// A model that silently spends its whole budget on reasoning returns an
  /// empty string without an HTTP error. One retry with this wider cap gives
  /// it room for the actual answer.
  static const int digestMaxTokensAfterEmptyResponse = 3000;

  /// Hard guard against a model that ignores the 200-300 character contract.
  /// Keeps one runaway digest from bloating every referencing snapshot.
  static const int maxDigestChars = 400;

  /// Per-model memory of providers that reject a thinking budget with 400,
  /// mirroring the manual-compression fallback (compression_runner).
  static final Set<String> _thinkingUnsupportedModels = <String>{};

  // ---------------------------------------------------------------------------
  // Snapshot lifecycle (shared by the assistant settings UI and the
  // per-conversation refresh row).
  // ---------------------------------------------------------------------------

  Future<int> clearSnapshotsForAssistant(String assistantId) async {
    try {
      return await _store.deleteSnapshotsForAssistant(assistantId);
    } catch (error) {
      FlutterLogger.log(
        'recent-chats snapshot purge failed for $assistantId: $error',
        tag: 'recent-chats',
      );
      return 0;
    }
  }

  /// Drops one conversation's frozen directory. Returns false when the
  /// sidecar could not be written (a Hive failure must not throw out of a
  /// UI tap handler).
  Future<bool> refreshSnapshot(String conversationId) async {
    try {
      await _store.deleteSnapshot(conversationId);
      return true;
    } catch (error) {
      FlutterLogger.log(
        'recent-chats snapshot refresh failed for $conversationId: $error',
        tag: 'recent-chats',
      );
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Digest
  // ---------------------------------------------------------------------------

  /// Produces (or skips) the digest for one conversation.
  ///
  /// Exactly one generation runs per conversation at a time; the scheduler
  /// owns debounce/retry and the startup backfill goes through this same
  /// guard. Failures never escape — a broken digest must not disturb the
  /// main chat.
  Future<RecentChatsDigestOutcome> generateDigest(String conversationId) async {
    if (conversationId.isEmpty) return RecentChatsDigestOutcome.skipped;
    if (!_inFlight.add(conversationId)) {
      return RecentChatsDigestOutcome.skipped;
    }
    try {
      return await _generateDigest(conversationId);
    } finally {
      _inFlight.remove(conversationId);
    }
  }

  Future<RecentChatsDigestOutcome> _generateDigest(
    String conversationId,
  ) async {
    final conversation = _chatService.getConversation(conversationId);
    if (conversation == null) return RecentChatsDigestOutcome.skipped;

    final Assistant? assistant = _assistantFor(conversation);
    if (assistant?.enableRecentChatsReference != true) {
      return RecentChatsDigestOutcome.skipped;
    }

    final settings = _readSettings();
    if (settings == null) return RecentChatsDigestOutcome.skipped;

    List<ChatMessage> rawMessages;
    try {
      rawMessages = await _chatService.getMessagesForReference(conversationId);
    } catch (error) {
      FlutterLogger.log(
        'recent-chats digest read failed for $conversationId: $error',
        tag: 'recent-chats',
      );
      return RecentChatsDigestOutcome.failed;
    }
    if (rawMessages.isEmpty) return RecentChatsDigestOutcome.skipped;

    final excluded = (await _chatService.getVideoTurnMessageIdsFromStorage(
      conversationId,
    )).allIds;
    final collapsed = collapseMessageVersions(
      rawMessages,
      conversation.versionSelections,
      excludedMessageIds: excluded,
    );
    // A live streaming placeholder must never become digest material: its
    // content is partial, and covering its group would stop the finished
    // conclusion from ever being read (the anchor already points past it).
    final stable = collapsed
        .where((message) => !message.isStreaming)
        .toList(growable: false);
    if (stable.isEmpty) return RecentChatsDigestOutcome.skipped;

    final anchor = await _safeLoadAnchor(conversationId);
    final startIndex = resolveDigestStartIndex(
      orderedGroupIds: <String>[
        for (final message in stable) message.groupId ?? message.id,
      ],
      orderedVersions: <int>[for (final message in stable) message.version],
      lastCoveredGroupId: anchor?.lastCoveredGroupId,
      lastCoveredVersion: anchor?.lastCoveredVersion ?? 0,
      lastSummarizedMessageCount: conversation.lastSummarizedMessageCount,
    );
    final newMessages = stable.sublist(startIndex);
    if (newMessages.isEmpty) return RecentChatsDigestOutcome.skipped;

    final previousDigest = (conversation.summary ?? '').trim();
    final manualEditedAt = anchor?.manualEditedAt;
    // The anchor hash is written with every generated digest. A mismatch
    // means the summary changed outside this pipeline (hand edit through an
    // older code path, legacy summary pass, backup restore); treat it as a
    // manual edit so this run cannot silently overwrite newer text.
    final summaryHash = previousDigest.isEmpty
        ? ''
        : sha256.convert(utf8.encode(previousDigest)).toString();
    final summaryChangedOutOfBand =
        anchor != null &&
        anchor.contentHash.isNotEmpty &&
        summaryHash.isNotEmpty &&
        summaryHash != anchor.contentHash;
    // Tool-only assistant rounds carry no text; they must not satisfy the
    // "enough new material" gates.
    final meaningfulNew = newMessages
        .where((message) => message.content.trim().isNotEmpty)
        .toList(growable: false);
    if (shouldSkipDigestForInsufficientMaterial(
      meaningfulNewCount: meaningfulNew.length,
      hasPreviousDigest: previousDigest.isNotEmpty,
      // A hand-edited digest is authoritative until at least 6 new messages
      // accumulate (§5.6); this stops the next automatic run from silently
      // overwriting the user's edit.
      manualEdited: manualEditedAt != null || summaryChangedOutOfBand,
    )) {
      return RecentChatsDigestOutcome.skipped;
    }

    // §5.7: when the head of the conversation was already compressed into an
    // active checkpoint, feed its summary instead of re-reading (and
    // re-paying for) those raw messages. The digest still covers through the
    // tail, which is what other conversations need.
    var transcriptInput = newMessages;
    var checkpointPrefix = '';
    if (startIndex == 0) {
      final checkpoint = _activeCheckpoint(conversationId);
      final keepId = checkpoint?.keepFromGroupId;
      if (checkpoint != null && keepId != null && keepId.isNotEmpty) {
        final keepIndex = stable.indexWhere(
          (message) => (message.groupId ?? message.id) == keepId,
        );
        if (keepIndex > 0 && keepIndex < stable.length) {
          transcriptInput = stable.sublist(keepIndex);
          checkpointPrefix = checkpoint.summary.trim();
        }
      }
    }

    final transcript = buildDigestTranscript(<ReferenceMessage>[
      for (final message in transcriptInput)
        ReferenceMessage(
          role: message.role,
          content: message.content,
          groupId: message.groupId,
          version: message.version,
        ),
    ]);
    if (transcript.isEmpty) return RecentChatsDigestOutcome.skipped;
    final digestInput = checkpointPrefix.isEmpty
        ? transcript
        : '[Earlier compressed context]\n$checkpointPrefix\n\n$transcript';

    final providerKey =
        settings.summaryModelProvider ??
        assistant?.chatModelProvider ??
        settings.currentModelProvider;
    final modelId =
        settings.summaryModelId ??
        assistant?.chatModelId ??
        settings.currentModelId;
    if (providerKey == null || modelId == null) {
      return RecentChatsDigestOutcome.skipped;
    }

    ProviderConfig config;
    try {
      config = settings.getProviderConfig(providerKey);
    } catch (_) {
      return RecentChatsDigestOutcome.skipped;
    }

    final prompt = RecentChatsPrompts.renderDigestPrompt(
      settings.summaryPrompt,
      previousDigest: previousDigest,
      transcript: digestInput,
    );

    String summary;
    try {
      summary = await _generateDigestText(
        config: config,
        providerKey: providerKey,
        modelId: modelId,
        prompt: prompt,
        sessionId: conversationId,
      ).timeout(const Duration(seconds: 90));
    } on TimeoutException catch (error) {
      FlutterLogger.log(
        'recent-chats digest timed out for $conversationId: $error',
        tag: 'recent-chats',
      );
      return RecentChatsDigestOutcome.failed;
    } on ApiHttpException catch (error) {
      if (error.statusCode == 429) {
        return RecentChatsDigestOutcome.rateLimited;
      }
      FlutterLogger.log(
        'recent-chats digest HTTP ${error.statusCode}: ${error.body}',
        tag: 'recent-chats',
      );
      return RecentChatsDigestOutcome.failed;
    } catch (error) {
      FlutterLogger.log(
        'recent-chats digest failed for $conversationId: $error',
        tag: 'recent-chats',
      );
      return RecentChatsDigestOutcome.failed;
    }

    summary = summary.trim();
    if (summary.isEmpty) return RecentChatsDigestOutcome.failed;
    if (summary.length > maxDigestChars) {
      summary = '${summary.substring(0, maxDigestChars)}…';
    }

    // The model call can take up to 90 s. If the user edited the digest (or
    // another pipeline replaced it) while we were waiting, this output is
    // stale: never overwrite newer text or clear its manual-edit marker.
    final latest = _chatService.getConversation(conversationId);
    if (latest == null) return RecentChatsDigestOutcome.skipped;
    final latestAnchor = await _safeLoadAnchor(conversationId);
    if (shouldDiscardDigestWrite(
      previousDigest: previousDigest,
      previousManualEditedAt: manualEditedAt,
      hadAnchor: anchor != null,
      latestSummary: latest.summary,
      latestAnchorExists: latestAnchor != null,
      latestManualEditedAt: latestAnchor?.manualEditedAt,
    )) {
      FlutterLogger.log(
        'recent-chats digest discarded for $conversationId: the summary or '
        'its manual-edit marker changed while the digest was running.',
        tag: 'recent-chats',
      );
      return RecentChatsDigestOutcome.skipped;
    }

    try {
      // Suppress the intermediate notification: the anchor write below
      // notifies once, after both the summary and `digestAt` are visible.
      await _chatService.updateConversationSummary(
        conversationId,
        summary,
        conversation.messageIds.length,
        notify: false,
      );
    } catch (error) {
      FlutterLogger.log(
        'recent-chats digest persist failed for $conversationId: $error',
        tag: 'recent-chats',
      );
      return RecentChatsDigestOutcome.failed;
    }

    // A conversation deleted while the digest was in flight must not leave an
    // orphan anchor behind (deleteConversation already cleaned the sidecar).
    if (_chatService.getConversation(conversationId) == null) {
      return RecentChatsDigestOutcome.skipped;
    }

    final last = stable.last;
    await _safeSaveAnchor(
      RecentChatsDigestAnchor(
        conversationId: conversationId,
        lastCoveredGroupId: last.groupId ?? last.id,
        lastCoveredVersion: last.version,
        contentHash: sha256.convert(utf8.encode(summary)).toString(),
        digestAt: _now(),
        // The 6-message gate applies to the FIRST update after a hand edit
        // (the edited text becomes <previous_digest>), not forever.
        manualEditedAt: null,
      ),
    );

    // A digest change invalidates this conversation's own frozen directory
    // only when something else references it; the next assembly of that
    // other conversation decides via the cold-cache rule. Deleting the
    // snapshot here would be wrong: it belongs to another conversation.
    return RecentChatsDigestOutcome.generated;
  }

  /// Startup catch-up: only conversations whose digest is behind AND which
  /// were active in the last [maxAge] are considered. At most [maxRuns] run,
  /// newest first, and any error/429 aborts the batch so a rate-limited key
  /// never stalls startup.
  Future<int> backfill({
    int maxRuns = 4,
    Duration maxAge = const Duration(days: 30),
  }) async {
    final assistants = _readAssistants();
    if (assistants == null) return 0;
    final enabledAssistantIds = <String>{
      for (final assistant in assistants.assistants)
        if (assistant.enableRecentChatsReference) assistant.id,
    };
    if (enabledAssistantIds.isEmpty) return 0;

    final now = _now();
    final candidates = _chatService
        .getAllConversations()
        .where(
          (conversation) =>
              enabledAssistantIds.contains(conversation.assistantId) &&
              conversation.messageIds.isNotEmpty &&
              now.difference(conversation.updatedAt) <= maxAge &&
              _digestBehind(conversation),
        )
        .toList();
    // Explicit order: `listConversations` already sorts by updatedAt desc,
    // but backfill must never depend on an implicit storage contract.
    candidates.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    var generated = 0;
    for (final conversation in candidates) {
      if (generated >= maxRuns) break;
      final outcome = await generateDigest(conversation.id);
      if (outcome == RecentChatsDigestOutcome.generated) {
        generated += 1;
        continue;
      }
      if (outcome == RecentChatsDigestOutcome.rateLimited ||
          outcome == RecentChatsDigestOutcome.failed) {
        break;
      }
    }
    return generated;
  }

  // ---------------------------------------------------------------------------
  // Internal helpers
  // ---------------------------------------------------------------------------

  bool _digestBehind(Conversation conversation) {
    final summary = (conversation.summary ?? '').trim();
    if (summary.isEmpty) return true;
    if (conversation.lastSummarizedMessageCount < 0) return true;
    return conversation.lastSummarizedMessageCount <
        conversation.messageIds.length;
  }

  ContextCheckpoint? _activeCheckpoint(String conversationId) {
    try {
      for (final checkpoint in _chatService.getContextCheckpoints(
        conversationId,
      )) {
        if (checkpoint.isActive) return checkpoint;
      }
    } catch (_) {}
    return null;
  }

  static Future<String> _generateDigestText({
    required ProviderConfig config,
    required String providerKey,
    required String modelId,
    required String prompt,
    required String sessionId,
  }) async {
    final key = '$providerKey::$modelId';
    // Match the transport that generateText will actually use (Kimi and other
    // per-model protocols can change the provider type for one model).
    final effectiveConfig = config.forModelProtocol(modelId);
    // Reuse the settings-level resolver so this call site can never disagree
    // with the chat transport about a model's reasoning capabilities.
    final capabilities = SettingsProvider.reasoningCapabilitiesFor(
      effectiveConfig,
      modelId,
    );
    // Only a truly always-on model ignores `thinkingBudget = 0`. Adaptive
    // models (Claude 4.6+) can still honour Off, so they keep the tight plan
    // and rely on the empty-response retry if the provider ignores it.
    final alwaysThinking = capabilities.thinkingAlwaysOn;
    final unsupported = _thinkingUnsupportedModels.contains(key);
    final initialBudget = (unsupported || alwaysThinking) ? null : 0;
    final initialMaxTokens = alwaysThinking || unsupported
        ? digestMaxTokensAfterThinkingFallback
        : digestMaxTokens;

    String text;
    try {
      text = await ChatApiService.generateText(
        config: effectiveConfig,
        modelId: modelId,
        prompt: prompt,
        thinkingBudget: initialBudget,
        maxTokens: initialMaxTokens,
        sessionId: sessionId,
      );
    } on ApiHttpException catch (error) {
      if (error.statusCode == 400 && _isThinking400(error)) {
        // Retry once with the provider auto chain and a wider output cap so
        // an always-thinking model cannot return an empty, reasoning-only
        // response. Only memoise after the retry succeeds: a failed retry
        // must not poison every later digest for this model.
        final retry = await ChatApiService.generateText(
          config: effectiveConfig,
          modelId: modelId,
          prompt: prompt,
          thinkingBudget: null,
          maxTokens: digestMaxTokensAfterThinkingFallback,
          sessionId: sessionId,
        );
        if (retry.trim().isNotEmpty) _thinkingUnsupportedModels.add(key);
        return retry;
      }
      rethrow;
    }
    if (text.trim().isNotEmpty) return text;

    // Providers that silently ignore `thinkingBudget = 0` return an empty
    // string. Give the model one wider retry; only memoise on success.
    final retry = await ChatApiService.generateText(
      config: effectiveConfig,
      modelId: modelId,
      prompt: prompt,
      thinkingBudget: null,
      maxTokens: digestMaxTokensAfterEmptyResponse,
      sessionId: sessionId,
    );
    if (retry.trim().isNotEmpty) _thinkingUnsupportedModels.add(key);
    return retry;
  }

  /// Test seam: exercises the thinking plan, 400 fallback and empty-response
  /// retry without a provider tree or a real ChatService.
  @visibleForTesting
  static void debugResetDigestThinkingCache() =>
      _thinkingUnsupportedModels.clear();

  @visibleForTesting
  static Future<String> debugGenerateDigestText({
    required ProviderConfig config,
    required String providerKey,
    required String modelId,
    required String prompt,
    String sessionId = 'digest-test',
  }) => _generateDigestText(
    config: config,
    providerKey: providerKey,
    modelId: modelId,
    prompt: prompt,
    sessionId: sessionId,
  );

  static bool _isThinking400(ApiHttpException error) {
    if (error.statusCode != 400) return false;
    final lower = error.body.toLowerCase();
    return lower.contains('thinking') ||
        lower.contains('reasoning') ||
        lower.contains('budget') ||
        lower.contains('effort');
  }

  Assistant? _assistantFor(Conversation conversation) {
    final assistants = _readAssistants();
    if (assistants == null) return null;
    final id = conversation.assistantId;
    if (id == null || id.isEmpty) return assistants.currentAssistant;
    return assistants.getById(id);
  }

  AssistantProvider? _readAssistants() {
    try {
      return _contextProvider.read<AssistantProvider>();
    } catch (_) {
      return null;
    }
  }

  SettingsProvider? _readSettings() {
    try {
      return _contextProvider.read<SettingsProvider>();
    } catch (_) {
      return null;
    }
  }

  Future<RecentChatsDigestAnchor?> _safeLoadAnchor(
    String conversationId,
  ) async {
    try {
      return await _store.loadAnchor(conversationId);
    } catch (_) {
      return null;
    }
  }

  Future<void> _safeSaveAnchor(RecentChatsDigestAnchor anchor) async {
    try {
      await _store.saveAnchor(anchor);
    } catch (error) {
      FlutterLogger.log(
        'recent-chats anchor save failed: $error',
        tag: 'recent-chats',
      );
    } finally {
      // The anchor lives outside Conversation; bump the service revision so a
      // settings badge already on screen re-reads `digestAt`. Notify even on a
      // failed write: the caller suppressed its summary notification, so
      // listeners still need to pick up the new summary text.
      _chatService.noteRecentChatsAnchorChanged();
    }
  }
}
