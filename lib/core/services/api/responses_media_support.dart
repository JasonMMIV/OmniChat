// GPT-6.3 Astra Responses audio/video capability matrix.
//
// Pure Dart (ProviderConfig + OAuthProvider only) so both `ModelRegistry`
// (transport projection) and `NativeInputPolicy` (gate) can share the exact
// same rules without importing the API service layer.
//
// Ported from Chevey339/kelivo@47e09051c
// (`lib/core/services/model_spec/model_spec_resolver.dart`
// `ResponsesMediaSupport`), modified for OmniChat on 2026-12-19.
// See THIRD_PARTY_NOTICES.md.

import '../../models/provider_oauth.dart';
import '../../providers/settings_provider.dart';

/// Native audio/video support level on the Responses transport.
enum ResponsesMediaSupport {
  /// No native audio or video (placeholder/gate path).
  none,

  /// Native audio only (ChatGPT OAuth — no Files API for hosted video).
  audio,

  /// Native audio + hosted `video_read` video (official OpenAI API key).
  audioAndVideo;

  static final RegExp _astra = RegExp(
    r'^gpt-6\.3-astra(?:-\d{4}-\d{2}-\d{2})?$',
  );

  /// Whether [upstreamId] is the GPT-6.3 Astra family (optionally dated).
  static bool isAstra(String upstreamId) => _astra.hasMatch(upstreamId.trim());

  /// Resolve the media support for [config] talking to [upstreamId].
  ///
  /// - Responses must be enabled and the upstream id must be Astra.
  /// - ChatGPT OAuth gets audio only (no `video_read` / Files API).
  /// - Non-OAuth official OpenAI (`https://api.openai.com/v1` exact URL)
  ///   gets audio + hosted video.
  /// - Every other host/relay gets none.
  static ResponsesMediaSupport resolve(
    ProviderConfig config,
    String upstreamId,
  ) {
    if (config.useResponseApi != true || !isAstra(upstreamId)) {
      return ResponsesMediaSupport.none;
    }
    if (config.oauthProvider == OAuthProvider.chatgpt) {
      return ResponsesMediaSupport.audio;
    }
    final uri = Uri.tryParse(config.baseUrl.trim());
    if (!config.isOAuth &&
        uri != null &&
        uri.scheme == 'https' &&
        uri.host.toLowerCase() == 'api.openai.com' &&
        uri.port == 443 &&
        uri.userInfo.isEmpty &&
        !uri.hasQuery &&
        !uri.hasFragment &&
        (uri.path == '/v1' || uri.path == '/v1/')) {
      return ResponsesMediaSupport.audioAndVideo;
    }
    return ResponsesMediaSupport.none;
  }
}
