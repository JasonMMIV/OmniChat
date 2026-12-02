import '../../providers/settings_provider.dart' show ProviderConfig;

/// Whether a request may carry `prompt_cache_key`.
///
/// Strict third-party OpenAI-compatible gateways often reject unknown body
/// keys with HTTP 400, so injection is limited to endpoints whose API
/// documented the field: the official OpenAI API and Azure OpenAI. Codex
/// (ChatGPT OAuth) already sets the equivalent header in
/// `codex_request.dart`; it must not receive the body key a second time.
bool shouldInjectOpenAiPromptCacheKey(ProviderConfig config, Uri url) {
  if (config.oauthProvider != null) return false;
  final host = url.host.toLowerCase();
  if (host == 'api.openai.com') return true;
  if (host == 'openai.azure.com' || host.endsWith('.openai.azure.com')) {
    return true;
  }
  return false;
}
