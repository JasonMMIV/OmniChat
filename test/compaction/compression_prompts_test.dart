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

  test('built-in template text and id round-trip for the editor', () {
    final general = builtInCompressionTemplateText(kCompressionTemplateGeneral);
    final code = builtInCompressionTemplateText(kCompressionTemplateCodeAgent);

    expect(general, contains('## Next Steps'));
    expect(code, contains('## Tool Results & Artifacts'));
    expect(
      builtInCompressionTemplateIdForText(general),
      kCompressionTemplateGeneral,
    );
    expect(
      builtInCompressionTemplateIdForText('  ${general.trim()}  '),
      kCompressionTemplateGeneral,
    );
    expect(
      builtInCompressionTemplateIdForText(code),
      kCompressionTemplateCodeAgent,
    );
    expect(builtInCompressionTemplateIdForText('custom body'), isNull);
    expect(builtInCompressionTemplateIdForText(''), isNull);
    expect(builtInCompressionTemplateText('unknown'), general);
  });

  test('built-in bodies are used when no custom template is set', () {
    final general = buildCompressionPrompt(
      const CompressionPromptInput(
        templateId: kCompressionTemplateGeneral,
        sourceMaterial: 'source',
        locale: 'en',
        targetTokens: 1000,
      ),
    );
    final code = buildCompressionPrompt(
      const CompressionPromptInput(
        templateId: kCompressionTemplateCodeAgent,
        sourceMaterial: 'source',
        locale: 'en',
        targetTokens: 1000,
      ),
    );

    expect(general.templateId, kCompressionTemplateGeneral);
    expect(general.instruction, contains('## Next Steps'));
    expect(code.templateId, kCompressionTemplateCodeAgent);
    expect(code.instruction, contains('## Tool Results & Artifacts'));
  });
}
