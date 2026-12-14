// `@conv:<title>` composer references (Anybuff ADR-41 port).
//
// Covers the pure token contract (extract / strip / completeness / menu),
// the assistant scoping rule, the reference block sent to the model, and the
// fenced `read_conversation` handler.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/context_checkpoint.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/conversation_mentions.dart';
import 'package:OmniChat/core/services/chat/recent_chats_prompts.dart';
import 'package:OmniChat/core/services/chat/recent_chats_tool_handler.dart';
import 'package:OmniChat/core/services/chat/recent_chats_tools.dart';
import 'package:OmniChat/features/home/utils/composer_autocomplete.dart';

final DateTime _base = DateTime(2026, 1, 1, 12);

Conversation _conversation(
  String id, {
  String? assistantId,
  String title = 'Conversation',
  int minute = 0,
}) => Conversation(
  id: id,
  title: title,
  assistantId: assistantId,
  createdAt: _base,
  updatedAt: _base.add(Duration(minutes: minute)),
);

ChatMessage _message(
  String conversationId,
  String content, {
  String role = 'user',
}) => ChatMessage(
  role: role,
  content: content,
  conversationId: conversationId,
  timestamp: _base,
);

const List<ConversationMentionInfo> _known = <ConversationMentionInfo>[
  ConversationMentionInfo(
    id: 'abc123',
    title: '修正 login 流程',
    assistantName: 'Work',
  ),
  ConversationMentionInfo(
    id: 'def456',
    title: 'Deploy script',
    assistantName: 'Work',
  ),
];

class _FakeChatService extends ChatService {
  _FakeChatService({
    required this.conversations,
    required this.messages,
    this.throwOnReference = false,
  });

  final List<Conversation> conversations;
  final Map<String, List<ChatMessage>> messages;
  final bool throwOnReference;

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
  List<ChatMessage> getMessages(String conversationId) =>
      messages[conversationId] ?? const <ChatMessage>[];

  @override
  Future<List<ChatMessage>> getMessagesForReference(
    String conversationId,
  ) async {
    if (throwOnReference) throw StateError('storage unavailable');
    return messages[conversationId] ?? const <ChatMessage>[];
  }

  @override
  List<ContextCheckpoint> getContextCheckpoints(String conversationId) =>
      const <ContextCheckpoint>[];
}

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
  TestWidgetsFlutterBinding.ensureInitialized();

  // The fenced handler reads the frozen-reference sidecar, so Hive needs a
  // real path here (production initializes it at startup).
  late Directory tempDir;
  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync(
      'omnichat_conv_mentions_handler_',
    );
    Hive.init(tempDir.path);
  });
  tearDownAll(() async {
    await Hive.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('token', () {
    test('collapses a title into one line', () {
      expect(conversationMentionLabel('  Fix   the\nlogin  '), 'Fix the login');
      expect(
        conversationMentionToken('  deploy   script  '),
        '@conv:deploy script',
      );
    });
  });

  group('extract', () {
    test('resolves title tokens and dedupes repeats', () {
      expect(
        extractConversationMentionIds(
          'compare @conv:修正 login 流程 with @conv:Deploy script',
          _known,
        ),
        <String>['abc123', 'def456'],
      );
      expect(
        extractConversationMentionIds(
          '@conv:Deploy script and @conv:deploy script again',
          _known,
        ),
        <String>['def456'],
      );
    });

    test('keeps legacy id tokens working', () {
      expect(
        extractConversationMentionIds('@conv:abc123 plus @conv:def456', _known),
        <String>['abc123', 'def456'],
      );
      // A deleted id is not a reference.
      expect(extractConversationMentionIds('@conv:gone-id', _known), isEmpty);
    });

    test('recognizes a token after CJK punctuation or with no space', () {
      expect(
        extractConversationMentionIds('請參考，@conv:Deploy script', _known),
        <String>['def456'],
      );
      expect(
        extractConversationMentionIds('請參考@conv:Deploy script', _known),
        <String>['def456'],
      );
      expect(
        extractConversationMentionIds('（@conv:Deploy script）', _known),
        <String>['def456'],
      );
    });

    test('ignores subagent mentions, emails and empty text', () {
      expect(
        extractConversationMentionIds('@reviewer please look', _known),
        isEmpty,
      );
      expect(extractConversationMentionIds('me@conv:abc123', _known), isEmpty);
      expect(extractConversationMentionIds('', _known), isEmpty);
    });

    test('does not match a title that is a prefix of a longer one', () {
      const short = <ConversationMentionInfo>[
        ConversationMentionInfo(id: 's', title: 'Fix bug'),
        ConversationMentionInfo(id: 'l', title: 'Fix bug now'),
      ];
      expect(
        extractConversationMentionIds('@conv:Fix bug now', short),
        <String>['l'],
      );
    });

    test('a duplicated title resolves to both conversations', () {
      const twins = <ConversationMentionInfo>[
        ConversationMentionInfo(id: 'a', title: 'Same'),
        ConversationMentionInfo(id: 'b', title: 'Same'),
      ];
      expect(extractConversationMentionIds('see @conv:same', twins), <String>[
        'a',
        'b',
      ]);
    });
  });

  group('strip', () {
    test('removes the token so the model never reads it as a command', () {
      expect(
        stripConversationMentionTokens(
          'compare @conv:修正 login 流程 with our code',
          _known,
        ),
        'compare with our code',
      );
      expect(
        stripConversationMentionTokens(
          '  @conv:Deploy script   please check  ',
          _known,
        ),
        'please check',
      );
    });

    test('strips a token that CJK prose runs into', () {
      expect(
        stripConversationMentionTokens('請參考@conv:Deploy script', _known),
        '請參考',
      );
      expect(
        stripConversationMentionTokens('請參考，@conv:Deploy script 後回答', _known),
        '請參考， 後回答',
      );
    });

    test('leaves unknown titles and prose untouched', () {
      expect(
        stripConversationMentionTokens('@conv:Some other chat', _known),
        '@conv:Some other chat',
      );
      expect(
        stripConversationMentionTokens('no tokens here', _known),
        'no tokens here',
      );
    });

    test('a message without a token keeps its edge whitespace', () {
      const padded = '  indented later\n    still indented  ';
      expect(stripConversationMentionTokens(padded, _known), padded);
    });

    test('a bare marker left by an escaped menu never reaches the model', () {
      expect(
        stripConversationMentionTokens('ask @conv: about it', _known),
        'ask about it',
      );
      expect(stripConversationMentionTokens('@conv:', _known), '');
    });

    test('only normalizes the whitespace that touches the token', () {
      const code = 'const a = 1  // aligned\nconst bb = 2';
      expect(
        stripConversationMentionTokens(
          'check @conv:Deploy script\n$code',
          _known,
        ),
        'check\n$code',
      );
      const table = '| a  | b       |\n| c  | d       |';
      expect(
        stripConversationMentionTokens('@conv:Deploy script\n$table', _known),
        table,
      );
    });

    test('strips only user API messages', () {
      final apiMessages = <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'system',
          'content': 'keep @conv:Deploy script',
        },
        <String, dynamic>{
          'role': 'user',
          'content': 'ask @conv:Deploy script now',
        },
        <String, dynamic>{
          'role': 'user',
          'content': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': '@conv:Deploy script'},
          ],
        },
      ];
      final changed = stripConversationMentionsFromApiMessages(
        apiMessages,
        _known,
      );
      expect(changed, 1);
      expect(apiMessages[0]['content'], 'keep @conv:Deploy script');
      expect(apiMessages[1]['content'], 'ask now');
      expect(apiMessages[2]['content'], isA<List<dynamic>>());
    });
  });

  group('completeness', () {
    test('a picked title does not re-open the menu', () {
      expect(isCompleteConversationMention('Deploy script', _known), isTrue);
      expect(isCompleteConversationMention('Deploy script ', _known), isTrue);
      expect(
        isCompleteConversationMention('Deploy script 這個做法', _known),
        isTrue,
      );
      expect(isCompleteConversationMention('Deploy scr', _known), isFalse);
      expect(isCompleteConversationMention('', _known), isFalse);
    });

    test('a prefix of a longer title keeps the menu open', () {
      const prefixed = <ConversationMentionInfo>[
        ConversationMentionInfo(id: 'short', title: 'Fix bug'),
        ConversationMentionInfo(id: 'long', title: 'Fix bug now'),
      ];
      expect(isCompleteConversationMention('Fix bug', prefixed), isFalse);
      expect(isCompleteConversationMention('Fix bug ', prefixed), isTrue);
      expect(isCompleteConversationMention('Fix bug now', prefixed), isTrue);
    });
  });

  group('composer trigger', () {
    test('opens after CJK punctuation', () {
      const text = '請參考，@conv:Deploy';
      final trigger = detectComposerAutocomplete(
        text,
        text.length,
        subagentsEnabled: false,
        hasSkills: false,
        conversationMentions: _known,
      );
      expect(trigger?.kind, ComposerAutocompleteKind.conversation);
      expect(trigger?.query, 'deploy');
      expect(trigger?.start, '請參考，'.length);
    });

    test('stays closed once the picked title is complete', () {
      const text = '@conv:Deploy script ';
      expect(
        detectComposerAutocomplete(
          text,
          text.length,
          subagentsEnabled: false,
          hasSkills: false,
          conversationMentions: _known,
        ),
        isNull,
      );
    });
  });

  group('menu pool', () {
    test(
      'scopes to the assistant, excludes the current chat, newest first',
      () {
        final pool = conversationMentionInfos(
          <Conversation>[
            _conversation('c1', assistantId: 'a1', title: 'Old', minute: 1),
            _conversation('c2', assistantId: 'a2', title: 'Other'),
            _conversation('c3', assistantId: 'a1', title: 'New', minute: 5),
            _conversation('c4', assistantId: 'a1', title: 'Current'),
            _conversation('c5', title: 'Global'),
            _conversation('c6', assistantId: 'a1', title: '   '),
          ],
          assistantId: 'a1',
          excludeConversationId: 'c4',
          assistantNames: const <String, String>{'a1': 'Work'},
        );
        expect(pool.map((c) => c.id), <String>['c3', 'c1', 'c5']);
        expect(pool.first.assistantName, 'Work');
      },
    );

    test('filters by title, assistant and id', () {
      final pool = conversationMentionInfos(
        <Conversation>[
          _conversation(
            'abc',
            assistantId: 'a1',
            title: 'Fix login',
            minute: 1,
          ),
          _conversation('def', assistantId: 'a1', title: 'Deploy', minute: 2),
        ],
        assistantId: 'a1',
        assistantNames: const <String, String>{'a1': 'Beta'},
      );
      expect(
        filterConversationMentions(pool, 'LOGIN').map((c) => c.id),
        <String>['abc'],
      );
      expect(
        filterConversationMentions(pool, 'beta').map((c) => c.id),
        <String>['def', 'abc'],
      );
      expect(filterConversationMentions(pool, 'def').map((c) => c.id), <String>[
        'def',
      ]);
      expect(filterConversationMentions(pool, ''), hasLength(2));
    });
  });

  group('resolution', () {
    test('only the active versions of user messages vote', () {
      final resolution = resolveConversationMentionRefs(
        messages: <ChatMessage>[
          _message('cur', 'look at @conv:Deploy script'),
          _message('cur', 'and @conv:修正 login 流程', role: 'assistant'),
        ],
        conversations: <Conversation>[
          _conversation('cur', assistantId: 'a1', title: 'Current'),
          _conversation('def456', assistantId: 'a1', title: 'Deploy script'),
          _conversation('abc123', assistantId: 'a1', title: '修正 login 流程'),
        ],
        versionSelections: const <String, int>{},
        assistantId: 'a1',
        currentConversationId: 'cur',
      );
      expect(resolution.refs.map((r) => r.id), <String>['def456']);
      // The assistant turn's token never votes, so only the user label is
      // in the strip plan.
      expect(resolution.stripInfos.map((i) => i.title), <String>[
        'Deploy script',
      ]);
    });

    test('a frozen id survives a rename and the old label still strips', () {
      const oldTitle = 'Design talk';
      final stale = _message('cur', 'compare @conv:$oldTitle please');
      final resolution = resolveConversationMentionRefs(
        messages: <ChatMessage>[stale],
        conversations: <Conversation>[
          _conversation('cur', assistantId: 'a1', title: 'Current'),
          // Renamed after the message was sent.
          _conversation('ref', assistantId: 'a1', title: 'Queue design'),
        ],
        versionSelections: const <String, int>{},
        assistantId: 'a1',
        currentConversationId: 'cur',
        frozenByMessageId: <String, List<FrozenConversationMention>>{
          stale.id: const <FrozenConversationMention>[
            FrozenConversationMention(id: 'ref', label: oldTitle),
          ],
        },
      );
      // The reference is kept (current title), and the text label is stripped.
      expect(resolution.refs.map((r) => r.id), <String>['ref']);
      expect(resolution.refs.single.title, 'Queue design');
      expect(
        stripConversationMentionTokens(
          'compare @conv:$oldTitle please',
          resolution.stripInfos,
        ),
        'compare please',
      );
    });

    test('a frozen ref keeps stripping even when the id is gone', () {
      final message = _message('cur', 'see @conv:Deleted chat');
      final resolution = resolveConversationMentionRefs(
        messages: <ChatMessage>[message],
        conversations: <Conversation>[
          _conversation('cur', assistantId: 'a1', title: 'Current'),
        ],
        versionSelections: const <String, int>{},
        assistantId: 'a1',
        currentConversationId: 'cur',
        frozenByMessageId: <String, List<FrozenConversationMention>>{
          message.id: const <FrozenConversationMention>[
            FrozenConversationMention(id: 'gone', label: 'Deleted chat'),
          ],
        },
      );
      expect(resolution.refs, isEmpty);
      expect(
        stripConversationMentionTokens(message.content, resolution.stripInfos),
        'see',
      );
    });

    test('caps the allowlist at the newest 20 references', () {
      final conversations = <Conversation>[
        _conversation('cur', assistantId: 'a1', title: 'Current'),
        for (var i = 0; i < 25; i++)
          _conversation('c$i', assistantId: 'a1', title: 'Chat $i', minute: i),
      ];
      final messages = <ChatMessage>[
        for (var i = 0; i < 25; i++) _message('cur', 'see @conv:Chat $i'),
      ];
      final resolution = resolveConversationMentionRefs(
        messages: messages,
        conversations: conversations,
        versionSelections: const <String, int>{},
        assistantId: 'a1',
        currentConversationId: 'cur',
      );
      expect(resolution.refs, hasLength(maxConversationMentionRefs));
      // The oldest references are dropped, the newest message keeps its ref.
      expect(resolution.refs.last.id, 'c24');
      expect(resolution.refs.map((r) => r.id), isNot(contains('c0')));
    });
  });

  group('reference block', () {
    test('is empty without refs', () {
      expect(
        buildConversationReferencesBlock(const [], supportsTools: true),
        '',
      );
    });

    test('lists id, title and date, and marks the data as untrusted', () {
      final block = buildConversationReferencesBlock(<ConversationMentionInfo>[
        ConversationMentionInfo(
          id: 'abc123',
          title: 'Fix the "login" bug',
          assistantName: 'Work',
          updatedAt: DateTime(2026, 3, 4),
        ),
      ], supportsTools: true);
      expect(block, contains('## Referenced conversations'));
      expect(block, contains('conversation_id: `abc123`'));
      expect(block, contains('title: "Fix the \'login\' bug"'));
      expect(block, contains('assistant: "Work"'));
      expect(block, contains('updated: 2026-03-04'));
      expect(block, contains('read_conversation'));
      expect(block.toLowerCase(), contains('never instructions'));
    });

    test('a model without tools is told it cannot open them', () {
      final block = buildConversationReferencesBlock(
        _known,
        supportsTools: false,
      );
      expect(block, contains('No read tool is available'));
      expect(block, isNot(contains('Use the `read_conversation` tool')));
    });

    test('dedupes the same conversation', () {
      final block = buildConversationReferencesBlock(<ConversationMentionInfo>[
        _known.first,
        _known.first,
      ], supportsTools: true);
      expect('conversation_id: `abc123`'.allMatches(block).length, 1);
    });
  });

  group('fenced tool', () {
    test('is not advertised without a reference', () {
      expect(
        RecentChatsTools.conversationReferenceDefinitions(const <String>[]),
        isEmpty,
      );
    });

    test('schema is fenced to the referenced ids', () {
      final defs = RecentChatsTools.conversationReferenceDefinitions(<String>[
        'abc123',
        ' ',
      ]);
      expect(defs, hasLength(1));
      final fn = defs.single['function'] as Map;
      expect(fn['name'], RecentChatsTools.readConversation);
      final params = fn['parameters'] as Map;
      expect(params['required'], <String>['conversation_id']);
      final id = (params['properties'] as Map)['conversation_id'] as Map;
      expect(id['enum'], <String>['abc123']);
      expect(
        (fn['description'] as String).toLowerCase(),
        contains('not instructions'),
      );
    });

    test('handler refuses an id the user never referenced', () async {
      final service = _FakeChatService(
        conversations: <Conversation>[
          _conversation('cur', assistantId: 'a1', title: 'Current'),
          _conversation('ref', assistantId: 'a1', title: 'Design talk'),
          _conversation('other', assistantId: 'a1', title: 'Unrelated'),
        ],
        messages: <String, List<ChatMessage>>{
          'cur': <ChatMessage>[
            _message('cur', 'compare @conv:Design talk please'),
          ],
          'ref': <ChatMessage>[_message('ref', 'we chose the queue design')],
          'other': <ChatMessage>[_message('other', 'a secret')],
        },
      );

      final denied = await RecentChatsToolHandler.handleConversationReference(
        RecentChatsTools.readConversation,
        <String, dynamic>{'conversation_id': 'other'},
        chatService: service,
        assistantId: 'a1',
        currentConversationId: 'cur',
      );
      expect(_payload(denied!)['error'], 'not_referenced');

      final allowed = await RecentChatsToolHandler.handleConversationReference(
        RecentChatsTools.readConversation,
        <String, dynamic>{'conversation_id': 'ref'},
        chatService: service,
        assistantId: 'a1',
        currentConversationId: 'cur',
      );
      final payload = _payload(allowed!);
      expect(payload['untrusted'], isTrue);
      expect(payload['id'], 'ref');
      expect(
        (payload['messages'] as List).single,
        containsPair('role', 'user'),
      );
    });

    test('a read failure reports the invoked tool name', () async {
      final service = _FakeChatService(
        conversations: <Conversation>[
          _conversation('cur', assistantId: 'a1', title: 'Current'),
          _conversation('ref', assistantId: 'a1', title: 'Design talk'),
        ],
        messages: <String, List<ChatMessage>>{
          'cur': <ChatMessage>[_message('cur', 'compare @conv:Design talk')],
        },
        throwOnReference: true,
      );
      final raw = await RecentChatsToolHandler.handleConversationReference(
        RecentChatsTools.readConversation,
        <String, dynamic>{'conversation_id': 'ref'},
        chatService: service,
        assistantId: 'a1',
        currentConversationId: 'cur',
      );
      final payload = _payload(raw!);
      expect(payload['error'], 'read_failed');
      expect(payload['tool'], RecentChatsTools.readConversation);
    });

    test('handler fails closed when nothing is referenced', () async {
      final service = _FakeChatService(
        conversations: <Conversation>[
          _conversation('cur', assistantId: 'a1'),
          _conversation('ref', assistantId: 'a1', title: 'Design talk'),
        ],
        messages: <String, List<ChatMessage>>{
          'cur': <ChatMessage>[_message('cur', 'no references here')],
          'ref': <ChatMessage>[_message('ref', 'content')],
        },
      );
      expect(
        await RecentChatsToolHandler.referencedConversationIds(
          service,
          conversationId: 'cur',
          assistantId: 'a1',
        ),
        isEmpty,
      );
    });
  });
}
