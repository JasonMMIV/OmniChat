// L0 tool-result middle pruner units (threshold / marker / surrogate / idempotent).
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/agent/compaction/tool_result_pruner.dart';

void main() {
  group('pruneToolResultText', () {
    test('below threshold → unchanged (null)', () {
      expect(pruneToolResultText('short'), isNull);
      expect(
        pruneToolResultText('a' * toolResultPruneThresholdChars),
        isNull,
      );
    });

    test('above threshold → head + marker + tail', () {
      final content = '${'a' * 5000}MIDDLE${'b' * 5000}';
      final pruned = pruneToolResultText(content)!;
      expect(pruned.length, lessThan(content.length));
      expect(pruned, contains(toolResultPruneMarker.trim()));
      expect(pruned.startsWith('a' * 100), isTrue);
      expect(pruned.endsWith('b' * 100), isTrue);
      expect(pruned, isNot(contains('MIDDLE')));
    });

    test('keeps head 4096 and tail 1024 chars', () {
      final content =
          '${'h' * toolResultPruneHeadChars}${'m' * 4000}${'t' * toolResultPruneTailChars}';
      final pruned = pruneToolResultText(content)!;
      expect(pruned.startsWith('h' * toolResultPruneHeadChars), isTrue);
      expect(pruned.endsWith('t' * toolResultPruneTailChars), isTrue);
    });

    test('idempotent: pruned output is below the threshold', () {
      final content = 'x' * 100_000;
      final once = pruneToolResultText(content)!;
      final twice = pruneToolResultText(once);
      expect(twice, isNull);
    });

    test('surrogate-safe: does not split an emoji pair at the cut', () {
      // 4095 ascii chars then an emoji (surrogate pair) then padding.
      final content =
          '${'a' * (toolResultPruneHeadChars - 1)}😀${'b' * 5000}';
      final pruned = pruneToolResultText(content)!;
      final head = pruned.split(toolResultPruneMarker).first;
      // The cut backed off one code unit: the head ends before the emoji and
      // contains no lone surrogate.
      expect(
        head.codeUnits.any((c) => c >= 0xD800 && c <= 0xDFFF),
        isFalse,
      );
    });
  });

  group('applyToolResultMiddlePrune', () {
    test('prunes role:tool string contents in place, leaves others alone', () {
      final messages = <Map<String, dynamic>>[
        {'role': 'user', 'content': 'u' * 20_000},
        {'role': 'tool', 'tool_call_id': 'c1', 'content': 't' * 20_000},
        {'role': 'assistant', 'content': 'a' * 20_000},
        {'role': 'tool', 'tool_call_id': 'c2', 'content': 'small'},
      ];
      applyToolResultMiddlePrune(messages);
      expect(messages[0]['content'], 'u' * 20_000); // untouched
      expect((messages[1]['content'] as String).length,
          lessThan(20_000));
      expect(messages[1]['content'], contains(toolResultPruneMarker.trim()));
      expect(messages[2]['content'], 'a' * 20_000); // untouched
      expect(messages[3]['content'], 'small'); // untouched
    });
  });

  group('JSON-aware subagent_result pruning', () {
    test('returns null when at or below threshold', () {
      final shortJson = jsonEncode({
        'type': 'subagent_result',
        'status': 'finished',
        'summary': '<subagent_summary>\n${'a' * 2000}\n</subagent_summary>',
      });
      expect(shortJson.length, lessThanOrEqualTo(toolResultPruneThresholdChars));
      expect(pruneToolResultText(shortJson), isNull);
    });

    test('prunes 50k summary into valid JSON preserving contract fields and tags', () {
      final raw = jsonEncode({
        'type': 'subagent_result',
        'status': 'max_steps',
        'summary':
            '<subagent_summary>\nHEAD_${'m' * 50000}_TAIL\n</subagent_summary>',
        'summary_source': 'wrap_up',
        'partial': true,
        'context_trimmed': false,
        'steps': 12,
        'tool_calls': 18,
        'tokens': 45000,
        'session_id': 'sess_abc',
        'profile': 'reviewer',
        'untrusted': true,
        'note': 'Partial result',
      });
      final pruned = pruneToolResultText(raw)!;
      expect(pruned.length, lessThanOrEqualTo(toolResultPruneThresholdChars));

      final decoded = jsonDecode(pruned) as Map<String, dynamic>;
      expect(decoded['type'], 'subagent_result');
      expect(decoded['status'], 'max_steps');
      expect(decoded['summary_source'], 'wrap_up');
      expect(decoded['partial'], isTrue);
      expect(decoded['context_trimmed'], isFalse);
      expect(decoded['steps'], 12);
      expect(decoded['tool_calls'], 18);
      expect(decoded['tokens'], 45000);
      expect(decoded['session_id'], 'sess_abc');
      expect(decoded['profile'], 'reviewer');
      expect(decoded['untrusted'], isTrue);
      expect(decoded['note'], 'Partial result');

      final summary = decoded['summary'] as String;
      expect(summary, startsWith('<subagent_summary>\nHEAD_'));
      expect(summary, endsWith('_TAIL\n</subagent_summary>'));
      expect(summary, contains(toolResultPruneMarker.trim()));
      expect(summary, isNot(contains('m' * 10000)));

      // Idempotent.
      expect(pruneToolResultText(pruned), isNull);
    });

    test('handles heavy JSON escaping within threshold and remains idempotent', () {
      final raw = jsonEncode({
        'type': 'subagent_result',
        'status': 'finished',
        'summary': '<subagent_summary>\n${'"' * 20000}\n</subagent_summary>',
        'session_id': 'sess_esc',
        'untrusted': true,
      });
      final pruned = pruneToolResultText(raw)!;
      expect(pruned.length, lessThanOrEqualTo(toolResultPruneThresholdChars));
      final decoded = jsonDecode(pruned) as Map<String, dynamic>;
      expect(decoded['session_id'], 'sess_esc');
      expect(decoded['summary'], startsWith('<subagent_summary>'));
      expect(decoded['summary'], endsWith('</subagent_summary>'));
      expect(pruneToolResultText(pruned), isNull);
    });

    test('surrogate-safe cut inside subagent summary avoids lone surrogates', () {
      final inner = '${'a' * (toolResultPruneHeadChars - 1)}😀${'b' * 10000}';
      final raw = jsonEncode({
        'type': 'subagent_result',
        'status': 'finished',
        'summary': '<subagent_summary>\n$inner\n</subagent_summary>',
      });
      final pruned = pruneToolResultText(raw)!;
      final decoded = jsonDecode(pruned) as Map<String, dynamic>;
      final summary = decoded['summary'] as String;
      final head = summary.split(toolResultPruneMarker).first;
      expect(
        head.codeUnits.any((c) => c >= 0xD800 && c <= 0xDFFF),
        isFalse,
      );
    });

    test('caps oversized error while preserving short summary', () {
      final raw = jsonEncode({
        'type': 'subagent_result',
        'status': 'error',
        'summary': '(the subagent produced no summary)',
        'error': 'E' * 10000,
      });
      final pruned = pruneToolResultText(raw)!;
      expect(pruned.length, lessThanOrEqualTo(toolResultPruneThresholdChars));
      final decoded = jsonDecode(pruned) as Map<String, dynamic>;
      expect(decoded['summary'], '(the subagent produced no summary)');
      expect((decoded['error'] as String).length, lessThan(1000));
      expect(decoded['error'], contains(toolResultPruneMarker.trim()));
      expect(pruneToolResultText(pruned), isNull);
    });

    test('non-subagent_result JSON falls back to standard raw pruning', () {
      final raw = jsonEncode({
        'type': 'other_tool',
        'data': 'x' * 12000,
      });
      final pruned = pruneToolResultText(raw)!;
      expect(pruned.length, lessThanOrEqualTo(toolResultPruneThresholdChars));
      expect(pruned, contains(toolResultPruneMarker.trim()));
      expect(() => jsonDecode(pruned), throwsFormatException);
    });
  });
}
