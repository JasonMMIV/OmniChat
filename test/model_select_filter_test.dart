// Capability filtering for the model selector: the image-generation card must
// only offer models that can actually run `generate_image` (and image-to-image
// only offers models whose input and output both include image).
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/features/model/widgets/model_select_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('allowedModelKeysForFilter keeps only usable image models', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    await settings.setProviderConfig(
      'ImgProv',
      ProviderConfig(
        id: 'ImgProv',
        enabled: true,
        name: 'ImgProv',
        apiKey: 'k',
        baseUrl: 'https://example.com/v1',
        providerType: ProviderKind.openai,
        models: const ['gpt-image-1', 'gpt-image-2', 'gpt-4o'],
        modelOverrides: const {
          'gpt-image-1': {'useImagesApi': true},
          'gpt-image-2': {'useImagesApi': false},
        },
      ),
    );
    // Disabled providers never contribute.
    await settings.setProviderConfig(
      'OffProv',
      ProviderConfig(
        id: 'OffProv',
        enabled: false,
        name: 'OffProv',
        apiKey: 'k',
        baseUrl: 'https://example.com/v1',
        providerType: ProviderKind.openai,
        models: const ['gpt-image-1'],
      ),
    );

    final gen = allowedModelKeysForFilter(
      settings,
      ModelSelectFilter.imageGeneration,
    );
    expect(gen, contains('ImgProv::gpt-image-1'));
    expect(gen, isNot(contains('ImgProv::gpt-image-2')));
    expect(gen, isNot(contains('ImgProv::gpt-4o')));
    expect(gen, isNot(contains('OffProv::gpt-image-1')));

    final edit = allowedModelKeysForFilter(
      settings,
      ModelSelectFilter.imageEdit,
    );
    // Every edit-capable model can also generate, never the reverse.
    expect(gen.containsAll(edit), isTrue);
    expect(edit, isNot(contains('ImgProv::gpt-4o')));
    expect(edit, isNot(contains('ImgProv::gpt-image-2')));
  });

  testWidgets('verified Gemini image families are selectable', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    await settings.setProviderConfig(
      'GeminiProv',
      ProviderConfig(
        id: 'GeminiProv',
        enabled: true,
        name: 'GeminiProv',
        apiKey: 'k',
        baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
        providerType: ProviderKind.google,
        models: const [
          'gemini-nano-banana-3',
          'gemini-3.1-flash-lite-image',
          'gemini-3.1-flash',
        ],
      ),
    );

    final gen = allowedModelKeysForFilter(
      settings,
      ModelSelectFilter.imageGeneration,
    );
    expect(gen, contains('GeminiProv::gemini-nano-banana-3'));
    expect(gen, contains('GeminiProv::gemini-3.1-flash-lite-image'));
    expect(gen, isNot(contains('GeminiProv::gemini-3.1-flash')));

    final edit = allowedModelKeysForFilter(
      settings,
      ModelSelectFilter.imageEdit,
    );
    expect(edit, contains('GeminiProv::gemini-nano-banana-3'));
  });

  testWidgets('native sync providers expose their image models', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = SettingsProvider();
    addTearDown(settings.dispose);
    await tester.pumpAndSettle(const Duration(milliseconds: 50));

    await settings.setProviderConfig(
      'xAI',
      ProviderConfig(
        id: 'xAI',
        enabled: true,
        name: 'xAI',
        apiKey: 'k',
        baseUrl: 'https://api.x.ai/v1',
        providerType: ProviderKind.openai,
        models: const ['grok-imagine-image', 'grok-imagine-video-1', 'grok-4'],
      ),
    );
    await settings.setProviderConfig(
      'Ark',
      ProviderConfig(
        id: 'Ark',
        enabled: true,
        name: 'Ark',
        apiKey: 'k',
        baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
        providerType: ProviderKind.openai,
        models: const ['doubao-seedream-4-0'],
      ),
    );
    await settings.setProviderConfig(
      'OpenRouter',
      ProviderConfig(
        id: 'OpenRouter',
        enabled: true,
        name: 'OpenRouter',
        apiKey: 'k',
        baseUrl: 'https://openrouter.ai/api/v1',
        providerType: ProviderKind.openai,
        models: const ['bytedance-seed/seedream-3', 'x-ai/grok-imagine-image'],
      ),
    );

    final gen = allowedModelKeysForFilter(
      settings,
      ModelSelectFilter.imageGeneration,
    );
    expect(gen, contains('xAI::grok-imagine-image'));
    expect(gen, contains('Ark::doubao-seedream-4-0'));
    expect(gen, contains('OpenRouter::bytedance-seed/seedream-3'));
    expect(gen, contains('OpenRouter::x-ai/grok-imagine-image'));
    // A video model must never show up in the image picker.
    expect(gen, isNot(contains('xAI::grok-imagine-video-1')));
    expect(gen, isNot(contains('xAI::grok-4')));
  });
}
