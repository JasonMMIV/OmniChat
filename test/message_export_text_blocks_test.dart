import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/answer_review.dart';
import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/features/chat/widgets/message_export_sheet.dart';
import 'package:OmniChat/l10n/app_localizations.dart';
import 'package:OmniChat/l10n/app_localizations_en.dart';

// Overrides the whole getter, so the fake works without Hive initialisation:
// the real ChatService would otherwise return null until `_initialized`.
class _AnswerReviewChatService extends ChatService {
  _AnswerReviewChatService(this.record);

  final AnswerReviewRecord? record;

  @override
  AnswerReviewRecord? getAnswerReview(String assistantMessageId) => record;
}

String _compose({
  List<({String text, int toolStartIndex})> reasoning = const [],
  List<({String name, String? content})> tools = const [],
  bool includeThinking = true,
  bool includeTools = true,
  bool markdown = true,
}) {
  return composeExportProcessBlocks(
    reasoning: reasoning,
    tools: tools,
    includeThinking: includeThinking,
    includeTools: includeTools,
    markdown: markdown,
    thinkingLabel: '思考內容',
    toolLabel: (name) =>
        const {'search_web': '網路搜尋', 'file_read': '讀取檔案'}[name] ?? name,
  );
}

void main() {
  group('composeExportProcessBlocks — switch matrix', () {
    test('both switches off emits nothing', () {
      final out = _compose(
        reasoning: const [(text: 'secret', toolStartIndex: 0)],
        tools: const [(name: 'search_web', content: 'result')],
        includeThinking: false,
        includeTools: false,
      );

      expect(out, isEmpty);
    });

    test('thinking content is emitted only when enabled', () {
      final out = _compose(
        reasoning: const [(text: 'secret', toolStartIndex: 0)],
        tools: const [(name: 'search_web', content: 'result')],
        includeThinking: true,
        includeTools: false,
      );

      expect(out, contains('**思考內容**'));
      expect(out, contains('secret'));
      expect(out, isNot(contains('[網路搜尋]')));
      expect(out, isNot(contains('result')));
    });

    test('tools keep their full result when thinking content is off', () {
      final out = _compose(
        reasoning: const [(text: 'secret', toolStartIndex: 0)],
        tools: const [(name: 'search_web', content: 'full tool result')],
        includeThinking: false,
        includeTools: true,
      );

      expect(out, contains('[網路搜尋]'));
      expect(out, contains('full tool result'));
      expect(out, isNot(contains('secret')));
    });
  });

  group('composeExportProcessBlocks — ordering and filters', () {
    test('thinking and tools keep the toolStartIndex order', () {
      final out = _compose(
        reasoning: const [
          (text: 'segment A', toolStartIndex: 0),
          (text: 'segment B', toolStartIndex: 1),
        ],
        tools: const [(name: 't0', content: 'r0'), (name: 't1', content: 'r1')],
      );

      final a = out.indexOf('segment A');
      final t0 = out.indexOf('[t0]');
      final b = out.indexOf('segment B');
      final t1 = out.indexOf('[t1]');
      expect(a, greaterThanOrEqualTo(0));
      expect(t0, greaterThan(a));
      expect(b, greaterThan(t0));
      expect(t1, greaterThan(b));
    });

    test('builtin_search is filtered out', () {
      final out = _compose(
        tools: const [(name: 'builtin_search', content: 'hidden')],
      );

      expect(out, isEmpty);
    });

    test('an empty thinking segment does not suppress its tools', () {
      final out = _compose(
        reasoning: const [(text: '   ', toolStartIndex: 0)],
        tools: const [(name: 't0', content: 'r0')],
      );

      expect(out, contains('[t0]'));
      expect(out, isNot(contains('**思考內容**')));
    });

    test('tools before the first thinking segment are preserved', () {
      final out = _compose(
        reasoning: const [(text: 'after tool', toolStartIndex: 1)],
        tools: const [(name: 't0', content: 'r0'), (name: 't1', content: 'r1')],
      );

      final t0 = out.indexOf('[t0]');
      final thought = out.indexOf('after tool');
      final t1 = out.indexOf('[t1]');
      expect(t0, greaterThanOrEqualTo(0));
      expect(thought, greaterThan(t0));
      expect(t1, greaterThan(thought));
    });
  });

  group('composeExportProcessBlocks — Markdown / TXT shape', () {
    test('Markdown fences tool results, TXT does not', () {
      final md = _compose(
        tools: const [(name: 'search_web', content: 'result')],
      );
      expect(md, contains('```text'));

      final txt = _compose(
        tools: const [(name: 'search_web', content: 'result')],
        markdown: false,
      );
      expect(txt, isNot(contains('```')));
      expect(txt, contains('[網路搜尋]'));
      expect(txt, contains('result'));
    });

    test('the fence grows past backticks inside a tool result', () {
      final out = _compose(
        tools: const [(name: 't', content: 'before\n```\nafter')],
      );

      expect(out, contains('````text'));
      expect(out, contains('\n````\n'));
    });

    test('four backticks require a five-backtick fence', () {
      final out = _compose(tools: const [(name: 't', content: '````')]);

      expect(out, contains('`````text'));
    });

    test('an empty tool result emits only the label', () {
      final out = _compose(tools: const [(name: 'noop', content: null)]);

      expect(out, contains('[noop]'));
      expect(out, isNot(contains('```')));
    });

    test('the full tool result is included', () {
      final content = List.filled(5000, 'line').join('\n');
      final out = _compose(tools: [(name: 'read', content: content)]);

      expect(out, contains(content));
    });
  });

  group('flat ChatMessage adapters', () {
    test('reasoningSegmentsJson accepts a list or a segments map', () {
      final list = deserializeExportReasoningSegmentsForTesting(
        jsonEncode([
          {'text': 'A', 'toolStartIndex': 2},
        ]),
      );
      expect(list.single.text, 'A');
      expect(list.single.toolStartIndex, 2);

      final map = deserializeExportReasoningSegmentsForTesting(
        jsonEncode({
          'segments': [
            {'text': 'B', 'toolStartIndex': 1},
          ],
        }),
      );
      expect(map.single.text, 'B');
      expect(map.single.toolStartIndex, 1);
    });

    test('inline think tags are split out of the body', () {
      final split = splitInlineThinkingForTesting(
        'before <thought>secret</thought> after',
      );

      expect(split.body, 'before  after');
      expect(split.reasoning.single.text, 'secret');
      expect(split.reasoning.single.toolStartIndex, 0);
    });

    test('a body without inline think is unchanged', () {
      final split = splitInlineThinkingForTesting('plain answer');

      expect(split.body, 'plain answer');
      expect(split.reasoning, isEmpty);
    });

    test('a body made only of inline think becomes empty', () {
      final split = splitInlineThinkingForTesting(
        '<thought>only reasoning</thought>',
      );

      expect(split.body, isEmpty);
      expect(split.reasoning.single.text, 'only reasoning');
    });
  });

  group('answer review block', () {
    final l10n = AppLocalizationsEn();

    ChatMessage assistantMessage() => ChatMessage(
      id: 'm1',
      role: 'assistant',
      content: 'answer body',
      conversationId: 'c1',
    );

    test('is exported even when the thinking/tool switches are off', () {
      final record = AnswerReviewRecord(
        report: const AnswerReviewReport(
          phase: AnswerReviewPhase.passed,
          verdict: 'pass',
          parsed: true,
        ),
      );

      final out = answerReviewMarkdownForTesting(
        l10n,
        _AnswerReviewChatService(record),
        assistantMessage(),
        // The switch-off path preloads nothing; the fallback must fetch.
        preloadedRecord: null,
      );

      expect(out, contains(l10n.chatAnswerReviewCardTitle));
    });

    test('is omitted when the message has no review record', () {
      final out = answerReviewMarkdownForTesting(
        l10n,
        _AnswerReviewChatService(null),
        assistantMessage(),
        preloadedRecord: null,
      );

      expect(out, isEmpty);
    });
  });
}
