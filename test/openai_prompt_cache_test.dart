import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/openai_prompt_cache.dart';

ProviderConfig _config({OAuthProvider? oauthProvider}) => ProviderConfig(
  id: 'p1',
  enabled: true,
  name: 'provider',
  apiKey: 'key',
  baseUrl: 'https://api.openai.com/v1',
  oauthProvider: oauthProvider,
);

void main() {
  test('injects for official OpenAI chat completions and responses', () {
    expect(
      shouldInjectOpenAiPromptCacheKey(
        _config(),
        Uri.parse('https://api.openai.com/v1/chat/completions'),
      ),
      isTrue,
    );
    expect(
      shouldInjectOpenAiPromptCacheKey(
        _config(),
        Uri.parse('https://api.openai.com/v1/responses'),
      ),
      isTrue,
    );
  });

  test('injects for Azure OpenAI hosts only', () {
    expect(
      shouldInjectOpenAiPromptCacheKey(
        _config(),
        Uri.parse(
          'https://example.openai.azure.com/openai/deployments/gpt/chat/completions',
        ),
      ),
      isTrue,
    );
    expect(
      shouldInjectOpenAiPromptCacheKey(
        _config(),
        Uri.parse('https://openai.azure.com/v1/chat/completions'),
      ),
      isTrue,
    );
  });

  test('skips unknown compatible gateways and non-OpenAI hosts', () {
    expect(
      shouldInjectOpenAiPromptCacheKey(
        _config(),
        Uri.parse('https://api.example.com/v1/chat/completions'),
      ),
      isFalse,
    );
    expect(
      shouldInjectOpenAiPromptCacheKey(
        _config(),
        Uri.parse('https://openrouter.ai/api/v1/chat/completions'),
      ),
      isFalse,
    );
  });

  test('skips OAuth providers (Codex already uses its own cache key)', () {
    expect(
      shouldInjectOpenAiPromptCacheKey(
        _config(oauthProvider: OAuthProvider.chatgpt),
        Uri.parse('https://api.openai.com/v1/chat/completions'),
      ),
      isFalse,
    );
  });
}
