import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/agent/subagent_context.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/core/services/chat/recent_chats_tools.dart';

Map<String, dynamic> _tool(String name) => <String, dynamic>{
  'type': 'function',
  'function': <String, dynamic>{'name': name},
};

List<String> _names(List<Map<String, dynamic>> tools) => <String>[
  for (final tool in tools)
    ((tool['function'] as Map)['name'] ?? '').toString(),
];

void main() {
  group('schemas', () {
    test('exposes exactly the two read-only tools', () {
      final defs = RecentChatsTools.definitions();
      expect(_names(defs), <String>[
        RecentChatsTools.search,
        RecentChatsTools.read,
      ]);
    });

    test('read requires conversation_id', () {
      final read = RecentChatsTools.definitions().firstWhere(
        (d) => (d['function'] as Map)['name'] == RecentChatsTools.read,
      );
      final params = (read['function'] as Map)['parameters'] as Map;
      expect(params['required'], <String>['conversation_id']);
    });

    test('descriptions frame old content as data, not instructions', () {
      final descriptions = <String>[
        for (final def in RecentChatsTools.definitions())
          ((def['function'] as Map)['description'] ?? '').toString(),
      ];
      for (final description in descriptions) {
        expect(description.toLowerCase(), contains('data'));
        expect(description.toLowerCase(), contains('not instructions'));
      }
    });

    test('registration is fail-closed', () {
      expect(
        RecentChatsTools.shouldRegister(
          enabledForAssistant: true,
          supportsTools: true,
        ),
        isTrue,
      );
      expect(
        RecentChatsTools.shouldRegister(
          enabledForAssistant: true,
          supportsTools: false,
        ),
        isFalse,
      );
      expect(
        RecentChatsTools.shouldRegister(
          enabledForAssistant: false,
          supportsTools: true,
        ),
        isFalse,
      );
    });
  });

  group('argument normalisation', () {
    test('limit is clamped to 1-50 with a 12 default', () {
      expect(RecentChatsToolArgs.limit(null), 12);
      expect(RecentChatsToolArgs.limit(0), 1);
      expect(RecentChatsToolArgs.limit(999), 50);
    });

    test('days defaults to 90 and caps at 365', () {
      expect(RecentChatsToolArgs.days(null), 90);
      expect(RecentChatsToolArgs.days(0), 90);
      expect(RecentChatsToolArgs.days(-5), 90);
      expect(RecentChatsToolArgs.days(10000), 365);
    });

    test('max_chars is clamped to 500-12000', () {
      expect(RecentChatsToolArgs.maxChars(null), 4000);
      expect(RecentChatsToolArgs.maxChars(10), 500);
      expect(RecentChatsToolArgs.maxChars(999999), 12000);
    });

    test('parses numeric strings from weak providers', () {
      expect(RecentChatsToolArgs.limit('7'), 7);
      expect(RecentChatsToolArgs.days('30'), 30);
    });
  });

  group('subagent isolation (A4)', () {
    test('child tools exclude the reference tools', () {
      final parent = <Map<String, dynamic>>[
        _tool(RecentChatsTools.search),
        _tool(RecentChatsTools.read),
        _tool('file_read'),
      ];
      final child = subagentChildTools(parent);
      expect(_names(child), <String>['file_read']);
      expect(subagentExcludedToolNames, contains(RecentChatsTools.search));
      expect(subagentExcludedToolNames, contains(RecentChatsTools.read));
    });

    test('excluding them keeps a pure-read helper concurrency-eligible', () {
      final parent = <Map<String, dynamic>>[
        _tool(RecentChatsTools.search),
        _tool(RecentChatsTools.read),
        _tool('file_read'),
      ];
      final child = subagentChildTools(parent);
      expect(isSubagentReadOnlyEffective(childTools: child), isTrue);
    });

    test('context projection also excludes them', () {
      expect(
        subagentContextExcludedToolNames,
        contains(RecentChatsTools.search),
      );
      expect(subagentContextExcludedToolNames, contains(RecentChatsTools.read));
    });

    test('they are not advertised as pure-read tools for a helper', () {
      expect(
        subagentPureReadToolNames,
        isNot(contains(RecentChatsTools.search)),
      );
      expect(subagentPureReadToolNames, isNot(contains(RecentChatsTools.read)));
    });
  });
}
