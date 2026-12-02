import 'package:OmniChat/core/services/chat/compression/compression_prompts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('custom template placeholders are replaced once, not recursively', () {
    final prompt = buildCompressionPrompt(
      CompressionPromptInput(
        templateId: kCompressionTemplateGeneral,
        sourceMaterial: 'source {locale} {target_tokens}',
        locale: 'zh-TW',
        targetTokens: 1234,
        focus: 'focus {target_tokens} {source_material}',
        customTemplate: 'F={focus}\nT={target_tokens}\nS={source_material}\nS2={source_material}',
      ),
    );

    expect(prompt.templateId, kCompressionTemplateCustom);
    expect(
      prompt.instruction,
      contains('F=focus {target_tokens} {source_material}'),
    );
    expect(prompt.instruction, contains('T=1234'));
    expect(
      prompt.instruction,
      contains(
        'S=<source_material>\nsource {locale} {target_tokens}\n</source_material>',
      ),
    );
    expect(
      'source {locale} {target_tokens}'.allMatches(prompt.instruction).length,
      1,
    );
  });
}
