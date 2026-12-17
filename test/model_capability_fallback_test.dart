import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/providers/model_provider.dart';
import 'package:OmniChat/core/services/model_catalog/model_catalog.dart';

ModelInfo _infer(String id) =>
    ModelRegistry.infer(ModelInfo(id: id, displayName: id));

void main() {
  setUp(ModelCatalog.debugReset);
  tearDown(ModelCatalog.debugReset);

  group('catalog-miss family fallbacks', () {
    test('gpt-6.3-astra gets vision, pdf, tool and reasoning', () {
      final info = _infer('gpt-6.3-astra');
      expect(info.input, contains(Modality.image));
      expect(info.input, contains(Modality.pdf));
      expect(
        info.abilities,
        containsAll([ModelAbility.tool, ModelAbility.reasoning]),
      );
    });

    test('gpt-6.2-sol and dated snapshots behave the same', () {
      for (final id in const [
        'gpt-6.2-sol',
        'openai/gpt-6.2-sol',
        'gpt-6.2-sol-2026-12-01',
      ]) {
        final info = _infer(id);
        expect(info.input, contains(Modality.image), reason: id);
        expect(info.input, contains(Modality.pdf), reason: id);
        expect(
          info.abilities,
          containsAll([ModelAbility.tool, ModelAbility.reasoning]),
          reason: id,
        );
      }
    });

    test('muse-ember gets vision, tool and reasoning', () {
      for (final id in const ['muse-ember-1.0', 'meta/muse-ember-1.1']) {
        final info = _infer(id);
        expect(info.input, contains(Modality.image), reason: id);
        expect(
          info.abilities,
          containsAll([ModelAbility.tool, ModelAbility.reasoning]),
          reason: id,
        );
      }
    });

    test('qwen4 and gemma-4 get tool and reasoning, not vision', () {
      for (final id in const ['qwen4-max', 'qwen-4-flash', 'gemma-4-27b']) {
        final info = _infer(id);
        expect(
          info.abilities,
          containsAll([ModelAbility.tool, ModelAbility.reasoning]),
          reason: id,
        );
        expect(info.input, isNot(contains(Modality.image)), reason: id);
      }
    });

    test('non-chat gpt-6 variants are not treated as chat models', () {
      for (final id in const [
        'gpt-6-audio',
        'gpt-6.2-tts',
        'gpt-6.2-image',
        'gpt-6-chat-latest',
      ]) {
        final info = _infer(id);
        expect(info.abilities, isEmpty, reason: id);
        expect(info.input, isNot(contains(Modality.pdf)), reason: id);
        expect(info.input, isNot(contains(Modality.image)), reason: id);
      }
    });
  });

  test('catalog hit is not overridden by regex fallback', () {
    ModelCatalog.loadFromJsonString('''
    {
      "openai": {
        "models": {
          "gpt-6.3-astra": {
            "limit": {"context": 1000000, "output": 128000},
            "modalities": {"input": ["text"], "output": ["text"]},
            "tool_call": false,
            "reasoning": false
          }
        }
      }
    }
    ''');
    final info = _infer('gpt-6.3-astra');
    expect(info.input, [Modality.text]);
    expect(info.abilities, isEmpty);
    expect(info.contextWindow, 1000000);
    expect(info.maxOutput, 128000);
  });
}
