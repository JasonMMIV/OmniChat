import 'dart:convert';

import '../../models/chat_message.dart';
import '../logging/flutter_logger.dart';
import '../../models/conversation.dart';
import 'chat_service.dart';
import 'compression/context_projection.dart';
import 'conversation_mention_store.dart';
import 'conversation_mentions.dart';
import 'recent_chats_prompts.dart';
import 'recent_chats_reference.dart';
import 'recent_chats_snapshot.dart' show clipRecentChatsDigest;
import 'recent_chats_tools.dart';

/// Read-only execution surface for `recent_chats_search` /
/// `recent_chats_read` (evaluation C′ §5.5).
///
/// Scope and safety invariants:
/// - only conversations of the SAME assistant (no cross-assistant leakage),
/// - the current conversation is always excluded,
/// - only `role` + sanitised `content` ever leave the device; reasoning,
///   tool arguments, tool results and attachment bytes never do,
/// - old retry versions are filtered through the shared
///   `collapseMessageVersions` contract,
/// - every result is explicitly marked `untrusted`.
class RecentChatsToolHandler {
  const RecentChatsToolHandler._();

  static bool handles(String name) => RecentChatsTools.isRecentChatsTool(name);

  /// Returns the tool-result string, or null when [name] is not a
  /// recent-chats tool.
  static Future<String?> handle(
    String name,
    Map<String, dynamic> args, {
    required ChatService chatService,
    required String assistantId,
    String? currentConversationId,
  }) async {
    if (!handles(name)) return null;
    try {
      if (name == RecentChatsTools.search) {
        return await _search(
          chatService,
          args,
          assistantId: assistantId,
          currentConversationId: currentConversationId,
        );
      }
      if (name == RecentChatsTools.read) {
        return await _read(
          chatService,
          args,
          assistantId: assistantId,
          currentConversationId: currentConversationId,
        );
      }
      return null;
    } catch (error, stackTrace) {
      FlutterLogger.log(
        'recent-chats tool "$name" failed: $error\n$stackTrace',
        tag: 'recent-chats',
      );
      return _error(
        'execution_error',
        'The reference tool failed. Try again or answer from the snapshot.',
        name,
      );
    }
  }

  /// Ids the user referenced in [conversationId] with `@conv:<title>`.
  ///
  /// This is the fence for `read_conversation`: it is recomputed from the
  /// stored user messages at call time, so a model cannot invent an id. Fail
  /// closed — an unreadable conversation yields an empty set.
  static Future<Set<String>> referencedConversationIds(
    ChatService chatService, {
    required String? conversationId,
    required String assistantId,
  }) async {
    if (conversationId == null || conversationId.isEmpty) {
      return const <String>{};
    }
    final conversation = chatService.getConversation(conversationId);
    if (conversation == null) return const <String>{};
    List<ChatMessage> raw;
    try {
      raw = chatService.getMessages(conversationId);
    } catch (_) {
      return const <String>{};
    }
    // The fence must accept exactly what assembly advertised, so it reads the
    // same frozen ids (they survive a rename; legacy rows re-resolve).
    Map<String, List<FrozenConversationMention>> frozen;
    try {
      frozen = await ConversationMentionStore.instance.loadMany(<String>[
        for (final message in raw)
          if (message.role == 'user') message.id,
      ]);
    } catch (_) {
      // A sidecar failure must not open the fence or crash the handler; an
      // empty map falls back to title resolution below.
      frozen = const <String, List<FrozenConversationMention>>{};
    }
    final resolution = resolveConversationMentionRefs(
      messages: raw,
      conversations: chatService.getAllConversations(),
      versionSelections: conversation.versionSelections,
      assistantId: conversation.assistantId ?? assistantId,
      currentConversationId: conversationId,
      frozenByMessageId: frozen,
    );
    return <String>{for (final ref in resolution.refs) ref.id};
  }

  /// Fenced `read_conversation` execution. Returns null when [name] is a
  /// different tool.
  static Future<String?> handleConversationReference(
    String name,
    Map<String, dynamic> args, {
    required ChatService chatService,
    required String assistantId,
    String? currentConversationId,
  }) async {
    if (name != RecentChatsTools.readConversation) return null;
    final conversationId = RecentChatsToolArgs.conversationId(
      args['conversation_id'],
    );
    if (conversationId.isEmpty) {
      return _error(
        'invalid_arguments',
        'conversation_id is required.',
        RecentChatsTools.readConversation,
      );
    }
    final allowed = await referencedConversationIds(
      chatService,
      conversationId: currentConversationId,
      assistantId: assistantId,
    );
    if (!allowed.contains(conversationId)) {
      return _error(
        'not_referenced',
        'The user did not reference that conversation in this chat. Only '
            'conversations referenced with `@conv:<title>` can be read.',
        RecentChatsTools.readConversation,
      );
    }
    // The fence above already applied the same-assistant scope, which resolves
    // a null owner to the current assistant. Reuse the target's own owner so
    // `_read` cannot reject an id the fence just allowed (for example when the
    // assistant record is gone but the conversation still is).
    final target = chatService.getConversation(conversationId);
    return _read(
      chatService,
      args,
      assistantId: target?.assistantId ?? assistantId,
      currentConversationId: currentConversationId,
      toolName: RecentChatsTools.readConversation,
    );
  }

  // ---------------------------------------------------------------------------
  // Search
  // ---------------------------------------------------------------------------

  static Future<String> _search(
    ChatService chatService,
    Map<String, dynamic> args, {
    required String assistantId,
    required String? currentConversationId,
  }) async {
    final query = RecentChatsToolArgs.query(args['query']);
    final days = RecentChatsToolArgs.days(args['days']);
    final limit = RecentChatsToolArgs.limit(args['limit']);
    final now = DateTime.now();
    final cutoff = now.subtract(Duration(days: days));

    final scoped = _scopedConversations(
      chatService,
      assistantId: assistantId,
      currentConversationId: currentConversationId,
    ).where((c) => !c.updatedAt.isBefore(cutoff)).toList(growable: false);

    if (query.isEmpty) {
      final rows = <Map<String, dynamic>>[];
      for (final conversation in scoped) {
        if (rows.length >= limit) break;
        rows.add(_directoryRow(chatService, conversation));
      }
      return _wrap(<String, dynamic>{
        'untrusted': true,
        'mode': 'list',
        'count': rows.length,
        'results': rows,
      });
    }

    // Narrow the scan first: newest 200 conversations of this assistant,
    // then the SQL content filter, then version filtering per hit.
    final scanScope = scoped.take(200).toList(growable: false);
    final candidates = await chatService.searchMessagesForReference(
      conversationIds: scanScope.map((c) => c.id),
      query: query,
      limit: limit * 6,
    );
    if (candidates.isEmpty) {
      return _wrap(<String, dynamic>{
        'untrusted': true,
        'mode': 'search',
        'query': query,
        'count': 0,
        'results': const <Map<String, dynamic>>[],
      });
    }

    final candidatesByConversation = <String, List<ChatMessage>>{};
    for (final message in candidates) {
      (candidatesByConversation[message.conversationId] ??= <ChatMessage>[])
          .add(message);
    }

    final conversationsById = <String, Conversation>{
      for (final conversation in scanScope) conversation.id: conversation,
    };
    final rows = <Map<String, dynamic>>[];
    final lowerQuery = query.toLowerCase();
    // Loading a handful of hit conversations is cheaper and more correct than
    // reconstructing version-selection SQL; cap the distinct loads.
    for (final entry in candidatesByConversation.entries.take(30)) {
      if (rows.length >= limit) break;
      final conversation = conversationsById[entry.key];
      if (conversation == null) continue;
      final selectedIds = await _selectedMessageIds(chatService, conversation);
      final snippets = <String>[];
      for (final message in entry.value) {
        if (!selectedIds.contains(message.id)) continue;
        final content = sanitizeReferenceContent(message.content);
        if (content.isEmpty) continue;
        // The SQL filter matched the RAW row, which may contain a reasoning
        // block or a local attachment path. After sanitisation the keyword
        // may be gone; `buildReferenceSnippet` would then fall back to a head
        // snippet, confirming that hidden text existed. Re-check the
        // sanitised text instead (evaluation C′ §5.5 leak guard).
        if (!content.toLowerCase().contains(lowerQuery)) continue;
        final snippet = buildReferenceSnippet(content, query);
        if (snippet.isEmpty) continue;
        if (!snippets.contains(snippet)) snippets.add(snippet);
        if (snippets.length >= 3) break;
      }
      if (snippets.isEmpty) continue;
      rows.add(<String, dynamic>{
        ..._directoryRow(chatService, conversation),
        'snippets': snippets,
      });
    }

    return _wrap(<String, dynamic>{
      'untrusted': true,
      'mode': 'search',
      'query': query,
      'count': rows.length,
      'results': rows,
    });
  }

  // ---------------------------------------------------------------------------
  // Read
  // ---------------------------------------------------------------------------

  static Future<String> _read(
    ChatService chatService,
    Map<String, dynamic> args, {
    required String assistantId,
    required String? currentConversationId,
    String toolName = RecentChatsTools.read,
  }) async {
    final conversationId = RecentChatsToolArgs.conversationId(
      args['conversation_id'],
    );
    final maxChars = RecentChatsToolArgs.maxChars(args['max_chars']);
    if (conversationId.isEmpty) {
      return _error(
        'invalid_arguments',
        'conversation_id is required.',
        toolName,
      );
    }
    if (conversationId == currentConversationId) {
      // The current conversation is already in the model's context; reading
      // it through this tool would only duplicate it.
      return _error(
        'current_conversation',
        'The current conversation cannot be read through this tool.',
        toolName,
      );
    }

    final conversation = chatService.getConversation(conversationId);
    // A null owner is the app-wide / default assistant (visible everywhere).
    if (conversation == null ||
        (conversation.assistantId ?? assistantId) != assistantId) {
      return _error(
        'not_found',
        'No past conversation with this id exists for this assistant.',
        toolName,
      );
    }

    List<ChatMessage> raw;
    try {
      raw = await chatService.getMessagesForReference(conversationId);
    } catch (error, stackTrace) {
      FlutterLogger.log(
        'recent-chats read failed: $error\n$stackTrace',
        tag: 'recent-chats',
      );
      return _error(
        'read_failed',
        'Could not read that conversation. Try again.',
        toolName,
      );
    }
    final excluded = (await chatService.getVideoTurnMessageIdsFromStorage(
      conversationId,
    )).allIds;
    final collapsed = collapseMessageVersions(
      raw,
      conversation.versionSelections,
      excludedMessageIds: excluded,
    );

    final messages = <Map<String, dynamic>>[];
    var used = 0;
    var truncated = false;
    for (var i = collapsed.length - 1; i >= 0; i--) {
      final message = collapsed[i];
      // A conversation elsewhere can still be streaming; never expose a
      // partial reply to another conversation.
      if (message.isStreaming) continue;
      final content = sanitizeReferenceContent(message.content);
      if (content.isEmpty) continue;
      if (used + content.length > maxChars) {
        if (messages.isEmpty) {
          final room = maxChars - 20;
          if (room > 40) {
            messages.insert(0, <String, dynamic>{
              'role': message.role,
              'content':
                  '[...truncated...] ${content.substring(content.length - room)}',
            });
          }
        }
        truncated = true;
        break;
      }
      messages.insert(0, <String, dynamic>{
        'role': message.role,
        'content': content,
      });
      used += content.length;
    }

    final digest = _digestOf(chatService, conversation);
    return _wrap(<String, dynamic>{
      'untrusted': true,
      'id': conversation.id,
      'title': conversation.title,
      'date': _isoDate(conversation.updatedAt),
      'digest': clipRecentChatsDigest(digest.digest),
      'digest_source': digest.source,
      'truncated': truncated,
      'messages': messages,
    });
  }

  // ---------------------------------------------------------------------------
  // Shared helpers
  // ---------------------------------------------------------------------------

  static List<Conversation> _scopedConversations(
    ChatService chatService, {
    required String assistantId,
    required String? currentConversationId,
  }) {
    final conversations = chatService
        .getAllConversations()
        .where(
          (c) =>
              c.assistantId == assistantId &&
              c.id != currentConversationId &&
              c.title.trim().isNotEmpty,
        )
        .toList();
    // Explicit order: never rely on the storage layer's implicit sort.
    conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return conversations;
  }

  static Future<Set<String>> _selectedMessageIds(
    ChatService chatService,
    Conversation conversation,
  ) async {
    try {
      final raw = await chatService.getMessagesForReference(conversation.id);
      final excluded = (await chatService.getVideoTurnMessageIdsFromStorage(
        conversation.id,
      )).allIds;
      final collapsed = collapseMessageVersions(
        raw,
        conversation.versionSelections,
        excludedMessageIds: excluded,
      );
      return <String>{
        for (final message in collapsed)
          if (!message.isStreaming) message.id,
      };
    } catch (_) {
      return <String>{};
    }
  }

  static ({String digest, String source}) _digestOf(
    ChatService chatService,
    Conversation conversation,
  ) {
    final summary = (conversation.summary ?? '').trim();
    if (summary.isNotEmpty) {
      return (digest: summary, source: 'conversation_summary');
    }
    try {
      for (final checkpoint in chatService.getContextCheckpoints(
        conversation.id,
      )) {
        if (!checkpoint.isActive) continue;
        final text = checkpoint.summary.trim();
        if (text.isNotEmpty) {
          return (digest: text, source: 'checkpoint_summary');
        }
        break;
      }
    } catch (_) {}
    return (digest: '', source: 'title_only');
  }

  static Map<String, dynamic> _directoryRow(
    ChatService chatService,
    Conversation conversation,
  ) {
    final digest = _digestOf(chatService, conversation);
    return <String, dynamic>{
      'id': conversation.id,
      'title': conversation.title,
      'date': _isoDate(conversation.updatedAt),
      'digest': clipRecentChatsDigest(digest.digest),
      'digest_source': digest.source,
    };
  }

  static String _isoDate(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  static String _wrap(Map<String, dynamic> payload) =>
      RecentChatsPrompts.wrapToolResult(jsonEncode(payload));

  static String _error(String code, String message, String tool) =>
      _wrap(<String, dynamic>{
        'untrusted': true,
        'error': code,
        'message': message,
        'tool': tool,
      });
}
