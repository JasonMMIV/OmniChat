import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/api/chat_stream_chunk.dart';
import 'package:OmniChat/core/services/chat/compression/compression_prompts.dart';
import 'package:OmniChat/core/services/chat/compression/compression_validator.dart';

const _codeSummary = '''
## Objective
Ship the compression plan.

## Requirements
Keep tool pairing intact.

## Work State
- Completed: schema v2.
- Active: UI wiring.

## Next Move
Run the test suite.
''';

const _generalSummary = '''
## Objective
Plan a trip.

## Decisions
Go in April.

## Next Steps
Book the hotel.
''';

CompressionValidationResult _validate(
  String content, {
  String? finishReason = 'stop',
  bool hasUsage = true,
  String templateId = kCompressionTemplateGeneral,
  List<ToolCallInfo>? toolCalls,
  int sourceTokens = 1000,
}) {
  return CompressionValidator.validate(
    content: content,
    toolCalls: toolCalls,
    finishReason: finishReason,
    hasUsage: hasUsage,
    templateId: templateId,
    sourceTokens: sourceTokens,
    summaryTokens: (content.length / 3).ceil(),
  );
}

void main() {
  test('accepts a well-formed general summary', () {
    final result = _validate(_generalSummary);
    expect(result.ok, isTrue);
    expect(result.content, contains('## Objective'));
  });

  test('accepts a code_agent summary with Work State', () {
    final result = _validate(
      _codeSummary,
      templateId: kCompressionTemplateCodeAgent,
    );
    expect(result.ok, isTrue);
  });

  test('rejects truncation', () {
    expect(
      _validate(_generalSummary, finishReason: 'length').failureKey,
      'truncated',
    );
    expect(_validate(_generalSummary, finishReason: 'MAX_TOKENS').ok, isFalse);
  });

  test('rejects content filter and tool use', () {
    expect(
      _validate(_generalSummary, finishReason: 'content_filter').ok,
      isFalse,
    );
    expect(_validate(_generalSummary, finishReason: 'tool_use').ok, isFalse);
    expect(
      _validate(
        _generalSummary,
        toolCalls: <ToolCallInfo>[
          ToolCallInfo(id: '1', name: 'file_read', arguments: const {}),
        ],
      ).ok,
      isFalse,
    );
  });

  test('rejects refusal, pause_turn and silent interrupt', () {
    expect(_validate(_generalSummary, finishReason: 'refusal').ok, isFalse);
    expect(_validate(_generalSummary, finishReason: 'pause_turn').ok, isFalse);
    expect(
      _validate(
        _generalSummary,
        finishReason: null,
        hasUsage: false,
      ).failureKey,
      'silent_interrupt',
    );
  });

  test('strips a single outer summary wrapper', () {
    final result = _validate('<summary>$_generalSummary</summary>');
    expect(result.ok, isTrue);
    expect(result.content, startsWith('## Objective'));
  });

  test('rejects protocol wrappers and placeholders', () {
    expect(
      _validate(
        '<conversation_checkpoint>$_generalSummary</conversation_checkpoint>',
      ).failureKey,
      'template_leak',
    );
    expect(
      _validate('$_generalSummary\n\n{target_tokens}').failureKey,
      'template_leak',
    );
  });

  test('rejects a heading-only summary', () {
    final result = _validate('## Objective\n');
    expect(result.ok, isFalse);
    expect(result.failureKey, 'section_missing');
  });

  test('warns when the summary is close to the source length', () {
    final result = _validate(_generalSummary, sourceTokens: 20);
    expect(result.ok, isTrue);
    expect(result.warningKey, 'summary_too_large');
  });
}
