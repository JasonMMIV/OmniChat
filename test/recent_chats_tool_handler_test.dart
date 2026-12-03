// Execution-level tests for `recent_chats_search` / `recent_chats_read`
// (evaluation C′ §5.5 / §7.2). The schema-only tests live in
// recent_chats_tools_test.dart; this file exercises the handler against a
// fake ChatService: same-assistant isolation, current-conversation exclusion,
// version collapse, and the sanitise-then-recheck leak guard.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/context_checkpoint.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/recent_chats_prompts.dart';
import 'package:OmniChat/core/services/chat/recent_chats_tool_handler.dart';
import 'package:OmniChat/core/services/chat/recent_chats_tools.dart';

class _FakeChatService extends ChatService {
  _FakeChatService({required this.conversations, required this.messages});

  final List<Conversation> conversations;
  final Map<String, List<ChatMessage>> messages;

  @override
  List<Conversation> getAllConversations() => conversations;

  @override
  Conversation? getConversation(String id) {
    for (final conversation in conversations) {
      if (conversation.id == id) return conversation;
    }
    return null;
  }

  @override
  Future<List<ChatMessage>> getMessagesForReference(
    String conversationId,
  ) async => messages[conversationId] ?? const <ChatMessage>[];

  @override
  Future<List<ChatMessage>> searchMessagesForReference({
    required Iterable<String> conversationIds,
    required String query,
    required int limit,
  }) async {
    final scope = conversationIds.toSet();
    final lower = query.toLowerCase();
    final hits = <ChatMessage>[];
    for (final entry in messages.entries) {
      if (!scope.contains(entry.key)) continue;
      for (final message in entry.value) {
        if (message.content.toLowerCase().contains(lower)) hits.add(message);
      }
    }
    hits.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return hits.take(limit).toList(growable: false);
  }

  @override
  List<ContextCheckpoint> getContextCheckpoints(String conversationId) =>
      const <ContextCheckpoint>[];
}

final DateTime _base = DateTime.now().subtract(const Duration(hours: 1));

Conversation _conversation(
  String id,
  String assistantId, {
  String title = 'Conversation',
  Map<String, int> versionSelections = const <String, int>{},
}) => Conversation(
  id: id,
  title: title,
  assistantId: assistantId,
  createdAt: _base,
  updatedAt: DateTime.now(),
  versionSelections: versionSelections,
);

ChatMessage _message(
  String conversationId,
  String content, {
  String? groupId,
  int version = 0,
  int minute = 0,
}) => ChatMessage(
  role: 'user',
  content: content,
  conversationId: conversationId,
  groupId: groupId,
  version: version,
  timestamp: _base.add(Duration(minutes: minute)),
);

Map<String, dynamic> _payload(String raw) {
  expect(raw.startsWith(RecentChatsPrompts.resultOpenTag), isTrue);
  expect(raw.endsWith(RecentChatsPrompts.resultCloseTag), isTrue);
  final json = raw.substring(
    RecentChatsPrompts.resultOpenTag.length,
    raw.length - RecentChatsPrompts.resultCloseTag.length,
  );
  return (jsonDecode(json) as Map).cast<String, dynamic>();
}

void main() {
  test(
    'search scopes to the assistant and excludes the current chat',
    () async {
      final service = _FakeChatService(
        conversations: <Conversation>[
          _conversation('c1', 'a1', title: 'Design talk'),
          _conversation('c2', 'a2', title: 'Other assistant'),
          _conversation('c3', 'a1', title: 'Current chat'),
        ],
        messages: <String, List<ChatMessage>>{
          'c1': <ChatMessage>[_message('c1', 'we chose the queue design')],
          'c2': <ChatMessage>[_message('c2', 'we chose the queue design')],
          'c3': <ChatMessage>[_message('c3', 'we chose the queue design')],
        },
      );

      final raw = await RecentChatsToolHandler.handle(
        RecentChatsTools.search,
        <String, dynamic>{'query': 'queue design'},
        chatService: service,
        assistantId: 'a1',
        currentConversationId: 'c3',
      );
      final payload = _payload(raw!);
      expect(payload['untrusted'], isTrue);
      expect(payload['count'], 1);
      final results = (payload['results'] as List).cast<Map>();
      expect(results.single['id'], 'c1');
      expect(
        (results.single['snippets'] as List).single,
        contains('queue design'),
      );
    },
  );

  test('search drops raw-only matches hidden inside thinking blocks', () async {
    // Build the tags dynamically so this test file never contains a literal
    // reasoning block (mirrors the sanitizer contract).
    String tag(String name, {bool closing = false}) =>
        '${String.fromCharCode(60)}${closing ? '/' : ''}$name>';
    final content =
        '${tag('think')}the needle is secret${tag('think', closing: true)} '
        'harmless tail';
    final service = _FakeChatService(
      conversations: <Conversation>[_conversation('c1', 'a1')],
      messages: <String, List<ChatMessage>>{
        'c1': <ChatMessage>[_message('c1', content)],
      },
    );

    final raw = await RecentChatsToolHandler.handle(
      RecentChatsTools.search,
      <String, dynamic>{'query': 'needle'},
      chatService: service,
      assistantId: 'a1',
    );
    final payload = _payload(raw!);
    expect(payload['count'], 0);
    expect(payload['results'], isEmpty);
  });

  test(
    'search drops raw-only matches hidden inside local file markers',
    () async {
      const content =
          r'[file:C:\Users\me\secret.pdf|report.pdf|application/pdf] harmless';
      final service = _FakeChatService(
        conversations: <Conversation>[_conversation('c1', 'a1')],
        messages: <String, List<ChatMessage>>{
          'c1': <ChatMessage>[_message('c1', content)],
        },
      );

      final raw = await RecentChatsToolHandler.handle(
        RecentChatsTools.search,
        <String, dynamic>{'query': 'Users'},
        chatService: service,
        assistantId: 'a1',
      );
      expect(_payload(raw!)['count'], 0);
    },
  );

  test('search respects the selected retry version', () async {
    final service = _FakeChatService(
      conversations: <Conversation>[
        _conversation('c1', 'a1', versionSelections: <String, int>{'g1': 0}),
      ],
      messages: <String, List<ChatMessage>>{
        'c1': <ChatMessage>[
          _message('c1', 'needle old answer', groupId: 'g1', version: 0),
          _message(
            'c1',
            'needle new answer',
            groupId: 'g1',
            version: 1,
            minute: 1,
          ),
        ],
      },
    );

    final raw = await RecentChatsToolHandler.handle(
      RecentChatsTools.search,
      <String, dynamic>{'query': 'needle'},
      chatService: service,
      assistantId: 'a1',
    );
    final results = (_payload(raw!)['results'] as List).cast<Map>();
    final snippet = (results.single['snippets'] as List).single as String;
    expect(snippet, contains('old answer'));
    expect(snippet, isNot(contains('new answer')));
  });

  test('read rejects the current conversation and unknown ids', () async {
    final service = _FakeChatService(
      conversations: <Conversation>[
        _conversation('c1', 'a1'),
        _conversation('c3', 'a1'),
      ],
      messages: <String, List<ChatMessage>>{
        'c1': <ChatMessage>[_message('c1', 'stored text')],
      },
    );

    final current = _payload(
      (await RecentChatsToolHandler.handle(
        RecentChatsTools.read,
        <String, dynamic>{'conversation_id': 'c3'},
        chatService: service,
        assistantId: 'a1',
        currentConversationId: 'c3',
      ))!,
    );
    expect(current['error'], 'current_conversation');

    final foreign = _payload(
      (await RecentChatsToolHandler.handle(
        RecentChatsTools.read,
        <String, dynamic>{'conversation_id': 'c1'},
        chatService: service,
        assistantId: 'a2',
      ))!,
    );
    expect(foreign['error'], 'not_found');
  });

  test('read strips reasoning before returning messages', () async {
    String tag(String name, {bool closing = false}) =>
        '${String.fromCharCode(60)}${closing ? '/' : ''}$name>';
    final service = _FakeChatService(
      conversations: <Conversation>[_conversation('c1', 'a1')],
      messages: <String, List<ChatMessage>>{
        'c1': <ChatMessage>[
          _message(
            'c1',
            'visible answer ${tag('think')}hidden${tag('think', closing: true)}',
          ),
        ],
      },
    );

    final payload = _payload(
      (await RecentChatsToolHandler.handle(
        RecentChatsTools.read,
        <String, dynamic>{'conversation_id': 'c1'},
        chatService: service,
        assistantId: 'a1',
      ))!,
    );
    final messages = (payload['messages'] as List).cast<Map>();
    expect(messages.single['content'], 'visible answer');
  });
}
