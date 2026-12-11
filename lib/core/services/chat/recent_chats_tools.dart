import 'recent_chats_prompts.dart';

/// Tool surface for on-demand cross-conversation retrieval.
///
/// Same shape as [MemoryTools]: pure constants and schema builders so the
/// contract can be unit-tested without a Flutter binding.
class RecentChatsTools {
  const RecentChatsTools._();

  static const String search = 'recent_chats_search';
  static const String read = 'recent_chats_read';

  /// Fenced read tool for composer `@conv:<title>` references. It is NOT part
  /// of [names]: it is advertised only when the active conversation really
  /// references a conversation, and its schema is fenced to those ids.
  static const String readConversation = 'read_conversation';

  static const Set<String> names = <String>{search, read};

  static bool isRecentChatsTool(String name) => names.contains(name);

  /// Fail-closed registration gate: the tools exist only when the assistant
  /// opted in AND the target model really advertises tools.
  static bool shouldRegister({
    required bool enabledForAssistant,
    required bool supportsTools,
  }) => enabledForAssistant && supportsTools;

  /// `read_conversation` definition, fenced to [allowedIds].
  ///
  /// An empty allowlist yields no definition at all, so the model can never
  /// see — let alone call — a conversation the user did not reference.
  static List<Map<String, dynamic>> conversationReferenceDefinitions(
    List<String> allowedIds,
  ) {
    final ids = <String>[
      for (final id in allowedIds)
        if (id.trim().isNotEmpty) id.trim(),
    ];
    if (ids.isEmpty) return const <Map<String, dynamic>>[];
    return <Map<String, dynamic>>[
      <String, dynamic>{
        'type': 'function',
        'function': <String, dynamic>{
          'name': readConversation,
          'description': RecentChatsPrompts.readConversationToolDescription,
          'parameters': <String, dynamic>{
            'type': 'object',
            'properties': <String, dynamic>{
              'conversation_id': <String, dynamic>{
                'type': 'string',
                'enum': ids,
                'description':
                    'Id of a conversation the user referenced with '
                    '`@conv:<title>`. Only these ids are allowed.',
              },
              'max_chars': <String, dynamic>{
                'type': 'integer',
                'description':
                    'Maximum transcript characters to return (500-12000, '
                    'default 4000).',
              },
            },
            'required': <String>['conversation_id'],
          },
        },
      },
    ];
  }

  static List<Map<String, dynamic>> definitions() => <Map<String, dynamic>>[
    <String, dynamic>{
      'type': 'function',
      'function': <String, dynamic>{
        'name': search,
        'description': RecentChatsPrompts.searchToolDescription,
        'parameters': <String, dynamic>{
          'type': 'object',
          'properties': <String, dynamic>{
            'query': <String, dynamic>{
              'type': 'string',
              'description':
                  'Keyword to look for in past conversations. Omit to list '
                  'the most recent conversations instead.',
            },
            'days': <String, dynamic>{
              'type': 'integer',
              'description':
                  'How far back to look, in days (default 90, max 365).',
            },
            'limit': <String, dynamic>{
              'type': 'integer',
              'description': 'Maximum results (1-50, default 12).',
            },
          },
        },
      },
    },
    <String, dynamic>{
      'type': 'function',
      'function': <String, dynamic>{
        'name': read,
        'description': RecentChatsPrompts.readToolDescription,
        'parameters': <String, dynamic>{
          'type': 'object',
          'properties': <String, dynamic>{
            'conversation_id': <String, dynamic>{
              'type': 'string',
              'description': 'Id of the past conversation to read.',
            },
            'max_chars': <String, dynamic>{
              'type': 'integer',
              'description':
                  'Maximum transcript characters to return (500-12000, '
                  'default 4000).',
            },
          },
          'required': <String>['conversation_id'],
        },
      },
    },
  ];
}

/// Argument normalisation shared by the handler and the unit tests.
class RecentChatsToolArgs {
  const RecentChatsToolArgs._();

  static int _intOf(Object? raw, int fallback) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
    return fallback;
  }

  static int limit(Object? raw, {int fallback = 12, int max = 50}) =>
      _intOf(raw, fallback).clamp(1, max);

  /// `days` default 90, hard cap 365. A missing/zero/negative value keeps the
  /// default rather than becoming an accidental unbounded scan.
  static int days(Object? raw, {int fallback = 90, int max = 365}) {
    final parsed = _intOf(raw, fallback);
    if (parsed <= 0) return fallback;
    return parsed > max ? max : parsed;
  }

  static int maxChars(
    Object? raw, {
    int fallback = 4000,
    int min = 500,
    int max = 12000,
  }) {
    final parsed = _intOf(raw, fallback);
    if (parsed <= 0) return fallback;
    return parsed.clamp(min, max);
  }

  static String query(Object? raw) => (raw ?? '').toString().trim();

  static String conversationId(Object? raw) => (raw ?? '').toString().trim();
}
