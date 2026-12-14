import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/agent/compaction/tool_result_pruner.dart';
import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/chat/tool_replay.dart';

void main() {
  group('spawn_subagent replay & L0 JSON-aware pruning', () {
    test('a large persisted result passes through buildToolReplayPairs without 2k pre-compaction', () {
      final summary =
          '<subagent_summary>\nHEAD_${'a' * 24000}_TAIL\n</subagent_summary>';
      final content = jsonEncode({
        'type': 'subagent_result',
        'status': 'max_steps',
        'summary': summary,
        'summary_source': 'wrap_up',
        'partial': true,
        'steps': 16,
        'tool_calls': 21,
        'tokens': 98234,
        'session_id': 'sub_1',
        'profile': 'explore',
        'untrusted': true,
      });

      final pairs = buildToolReplayPairs([
        {
          'id': 'call_1',
          'name': spawnSubagentToolName,
          'arguments': {'task': 'x'},
          'content': content,
          'approvalState': 'auto',
        },
      ], messageId: 'm1');

      expect(pairs, hasLength(1));
      expect(pairs.single.content, content);
      expect(pairs.single.content, isNot(contains('replay_truncated')));

      final messages = <Map<String, dynamic>>[
        {
          'role': 'tool',
          'name': spawnSubagentToolName,
          'tool_call_id': 'call_1',
          'content': pairs.single.content,
        },
      ];
      applyToolResultMiddlePrune(messages);
      final pruned = messages.single['content'] as String;
      expect(pruned.length, lessThanOrEqualTo(toolResultPruneThresholdChars));
      final parsed = jsonDecode(pruned) as Map;
      expect(parsed['status'], 'max_steps');
      expect(parsed['session_id'], 'sub_1');
      expect(parsed['profile'], 'explore');
      expect(parsed['untrusted'], isTrue);
      final prunedSummary = parsed['summary'] as String;
      expect(prunedSummary, startsWith('<subagent_summary>'));
      expect(prunedSummary, endsWith('</subagent_summary>'));
      expect(prunedSummary, contains('HEAD_'));
      expect(prunedSummary, contains('_TAIL'));
    });

    test('legacy image markers in persisted spawn_subagent results are neutralized on replay', () {
      final content = jsonEncode({
        'type': 'subagent_result',
        'status': 'finished',
        'summary': 'found [image:/tmp/secret.png]',
      });
      final pairs = buildToolReplayPairs([
        {
          'id': 'call_img',
          'name': spawnSubagentToolName,
          'arguments': {'task': 'x'},
          'content': content,
          'approvalState': 'auto',
        },
      ], messageId: 'm1');
      expect(pairs.single.content, isNot(contains('[image:')));
      expect(pairs.single.content, contains('[image-ref: '));
    });

    test('other tools are replayed untouched', () {
      final content = 'x' * 5000;
      final pairs = buildToolReplayPairs([
        {
          'id': 'call_2',
          'name': 'file_read',
          'arguments': {'path': 'a.txt'},
          'content': content,
          'approvalState': 'auto',
        },
      ], messageId: 'm1');
      expect(pairs.single.content.length, 5000);
    });

    test('a direct @profile delegation is UI-only and never replayed', () {
      final pairs = buildToolReplayPairs([
        {
          'id': 'delegate_1',
          'name': delegateSubagentToolName,
          'arguments': {'agent': 'explore', 'task': 'x'},
          'content': '{"type":"subagent_result","summary":"done"}',
          'approvalState': 'auto',
        },
      ], messageId: 'm1');
      expect(pairs, isEmpty);
    });

    test('a short helper result is not rewritten', () {
      final content = jsonEncode({
        'type': 'subagent_result',
        'status': 'finished',
        'summary': 'done',
      });
      final pairs = buildToolReplayPairs([
        {
          'id': 'call_3',
          'name': spawnSubagentToolName,
          'arguments': const <String, dynamic>{},
          'content': content,
          'approvalState': 'auto',
        },
      ], messageId: 'm1');
      expect(pairs.single.content, content);
    });
  });
}
