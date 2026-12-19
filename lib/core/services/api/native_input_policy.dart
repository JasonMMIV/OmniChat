// Per-request policy for native audio/video/PDF input.
//
// Resolves the inputs the wire serializer needs — capability, transport
// protocol and host gate — from the same catalog + per-model override ladder
// the transport uses. Kept out of `native_input_parts.dart` so that library
// stays pure Dart.

import '../../providers/model_provider.dart';
import '../../providers/settings_provider.dart';
import 'native_input_parts.dart';
import 'responses_media_support.dart';

/// Which native inputs may travel on this request.
class NativeInputPolicy {
  const NativeInputPolicy({
    required this.protocol,
    required this.baseUrl,
    required this.nativePdf,
    required this.nativeAudio,
    this.nativeVideo = false,
    this.responsesMedia = ResponsesMediaSupport.none,
  });

  final NativeInputProtocol protocol;
  final String baseUrl;
  final bool nativePdf;
  final bool nativeAudio;
  final bool nativeVideo;

  /// Responses media level (audio / audio+video); `none` for other protocols.
  final ResponsesMediaSupport responsesMedia;

  bool get enabled => nativePdf || nativeAudio || nativeVideo;

  static const NativeInputPolicy disabled = NativeInputPolicy(
    protocol: NativeInputProtocol.openAiChat,
    baseUrl: '',
    nativePdf: false,
    nativeAudio: false,
    nativeVideo: false,
  );
}

/// Transport that will send this request. Mirrors `ChatApiService` dispatch.
NativeInputProtocol nativeInputProtocolFor(ProviderConfig cfg) {
  final kind = ProviderConfig.classify(cfg.id, explicitType: cfg.providerType);
  switch (kind) {
    case ProviderKind.google:
      return NativeInputProtocol.gemini;
    case ProviderKind.claude:
      return NativeInputProtocol.claude;
    case ProviderKind.openai:
    case ProviderKind.neuralwatt:
      return cfg.useResponseApi == true
          ? NativeInputProtocol.responses
          : NativeInputProtocol.openAiChat;
  }
}

bool _isOfficialClaude(ProviderConfig cfg) =>
    NativeInputParts.hostOf(cfg.baseUrl) == 'api.anthropic.com';

bool _isOfficialGoogle(ProviderConfig cfg) {
  if (cfg.vertexAI == true) return true;
  final host = NativeInputParts.hostOf(cfg.baseUrl);
  return host == 'generativelanguage.googleapis.com' ||
      host == 'aiplatform.googleapis.com';
}

bool _isOfficialOpenAi(ProviderConfig cfg) =>
    NativeInputParts.hostOf(cfg.baseUrl) == 'api.openai.com';

bool _isOpenRouter(ProviderConfig cfg) =>
    NativeInputParts.hostOf(cfg.baseUrl).contains('openrouter.ai');

bool _isDashScope(ProviderConfig cfg) =>
    NativeInputParts.hostOf(cfg.baseUrl).contains('dashscope');

/// Upstream model id after the per-model `apiModelId` override (same rule as
/// the transport's [_resolveUpstreamId]).
String _upstreamModelId(ProviderConfig cfg, String modelId) {
  final rawOverride = cfg.modelOverrides[modelId];
  final override = rawOverride is Map ? rawOverride : null;
  final mapped = (override?['apiModelId'] ?? override?['api_model_id'])
      ?.toString()
      .trim();
  return (mapped != null && mapped.isNotEmpty) ? mapped : modelId;
}

/// Default (auto) host gate for native PDF. Per-model `nativePdf` overrides it.
///
/// Official endpoints are enabled because they are the ones whose PDF
/// pass-through is verified; relays default to text extraction (§5-6).
bool nativePdfDefaultFor(ProviderConfig cfg) {
  switch (nativeInputProtocolFor(cfg)) {
    case NativeInputProtocol.claude:
      return _isOfficialClaude(cfg);
    case NativeInputProtocol.gemini:
      return _isOfficialGoogle(cfg);
    case NativeInputProtocol.responses:
      return _isOfficialOpenAi(cfg);
    case NativeInputProtocol.openAiChat:
      // OpenRouter is verified to accept `file` with file_data (§1.2).
      return _isOfficialOpenAi(cfg) || _isOpenRouter(cfg);
  }
}

/// Default (auto) host gate for native audio. Responses/Claude have no model
/// id context here, so they return false; the resolver uses
/// [ResponsesMediaSupport] for Astra Responses instead.
bool nativeAudioDefaultFor(ProviderConfig cfg) {
  switch (nativeInputProtocolFor(cfg)) {
    case NativeInputProtocol.responses:
    case NativeInputProtocol.claude:
      return false;
    case NativeInputProtocol.gemini:
      return _isOfficialGoogle(cfg);
    case NativeInputProtocol.openAiChat:
      return _isOfficialOpenAi(cfg) || _isDashScope(cfg);
  }
}

/// Default (auto) host gate for native video.
///
/// - Claude: never (no video wire block).
/// - Gemini: official Google / Vertex only.
/// - Responses: decided by [ResponsesMediaSupport] in the resolver.
/// - OpenAI-compatible chat: every non-official host (official
///   api.openai.com chat-completions rejects `video_url`).
bool nativeVideoDefaultFor(ProviderConfig cfg) {
  switch (nativeInputProtocolFor(cfg)) {
    case NativeInputProtocol.claude:
    case NativeInputProtocol.responses:
      return false;
    case NativeInputProtocol.gemini:
      return _isOfficialGoogle(cfg);
    case NativeInputProtocol.openAiChat:
      return !_isOfficialOpenAi(cfg);
  }
}

/// Model-aware auto default for the native audio toggle (model detail sheet).
///
/// Responses Astra defaults to the resolved [ResponsesMediaSupport] (audio
/// works with both the official API key and ChatGPT OAuth); other transports
/// fall back to [nativeAudioDefaultFor].
bool nativeAudioDefaultForConfig(ProviderConfig cfg, String modelId) {
  final modelCfg = cfg.forModelProtocol(modelId);
  if (nativeInputProtocolFor(modelCfg) == NativeInputProtocol.responses) {
    final support = ResponsesMediaSupport.resolve(
      modelCfg,
      _upstreamModelId(modelCfg, modelId),
    );
    return support != ResponsesMediaSupport.none;
  }
  return nativeAudioDefaultFor(modelCfg);
}

/// Model-aware auto default for the native video toggle (model detail sheet).
bool nativeVideoDefaultForConfig(ProviderConfig cfg, String modelId) {
  final modelCfg = cfg.forModelProtocol(modelId);
  if (nativeInputProtocolFor(modelCfg) == NativeInputProtocol.responses) {
    final support = ResponsesMediaSupport.resolve(
      modelCfg,
      _upstreamModelId(modelCfg, modelId),
    );
    return support == ResponsesMediaSupport.audioAndVideo;
  }
  return nativeVideoDefaultFor(modelCfg);
}

bool _protocolSupportsVideo(
  ProviderConfig cfg,
  NativeInputProtocol protocol,
  ResponsesMediaSupport support,
) {
  switch (protocol) {
    case NativeInputProtocol.claude:
      return false;
    case NativeInputProtocol.gemini:
      return true;
    case NativeInputProtocol.openAiChat:
      return !_isOfficialOpenAi(cfg);
    case NativeInputProtocol.responses:
      return support == ResponsesMediaSupport.audioAndVideo;
  }
}

/// Whether a per-model `nativeVideo` override could ever enable video on this
/// provider/transport. Hard protocol/host gates still apply (Claude, official
/// api.openai.com chat, Responses outside Astra key/OAuth); soft default-off
/// heuristics (Gemini relay, other chat relays) are ignored because an
/// explicit override can force them. Used by the model detail sheet to hide
/// the toggle where no override can take effect.
bool nativeVideoPossibleForConfig(ProviderConfig cfg, String modelId) {
  final modelCfg = cfg.forModelProtocol(modelId);
  final protocol = nativeInputProtocolFor(modelCfg);
  final support = protocol == NativeInputProtocol.responses
      ? ResponsesMediaSupport.resolve(
          modelCfg,
          _upstreamModelId(modelCfg, modelId),
        )
      : ResponsesMediaSupport.none;
  return _protocolSupportsVideo(modelCfg, protocol, support);
}

/// AI Team fan-out must not reuse the selected model's native capability for
/// every proposer/aggregator (multimodal plan §7 F10).
bool nativeInputsEnabledForAiTeam({
  required bool aiTeamEnabled,
  required bool hasProposers,
}) => !(aiTeamEnabled && hasProposers);

/// Resolve the policy for a conversation's selected provider/model.
NativeInputPolicy resolveNativeInputPolicy(
  SettingsProvider settings,
  String providerKey,
  String modelId,
) => resolveNativeInputPolicyForConfig(
  settings.getProviderConfig(providerKey),
  modelId,
);

/// Config-only variant used by tests and by callers that already hold the
/// [ProviderConfig] (keeps the resolver free of provider/settings plumbing).
///
/// Priority: explicit per-model `nativePdf`/`nativeAudio`/`nativeVideo` →
/// host default (Responses Astra per [ResponsesMediaSupport]).
/// Capability is always required (catalog/modality override + transport
/// projection).
NativeInputPolicy resolveNativeInputPolicyForConfig(
  ProviderConfig providerConfig,
  String modelId,
) {
  final cfg = providerConfig.forModelProtocol(modelId);
  final protocol = nativeInputProtocolFor(cfg);
  final rawOverride = cfg.modelOverrides[modelId];
  final override = rawOverride is Map ? rawOverride : null;
  final upstream = _upstreamModelId(cfg, modelId);

  final info = ModelRegistry.applyOverride(
    ModelRegistry.inferForProvider(
      ModelInfo(id: upstream, displayName: upstream),
      cfg,
    ),
    override,
  );
  final supportsPdf = info.input.contains(Modality.pdf);
  final supportsAudio = info.input.contains(Modality.audio);
  final supportsVideo = info.input.contains(Modality.video);

  final support = protocol == NativeInputProtocol.responses
      ? ResponsesMediaSupport.resolve(cfg, upstream)
      : ResponsesMediaSupport.none;

  final forcedPdf = override?['nativePdf'] is bool
      ? override!['nativePdf'] as bool
      : null;
  final forcedAudio = override?['nativeAudio'] is bool
      ? override!['nativeAudio'] as bool
      : null;
  final forcedVideo = override?['nativeVideo'] is bool
      ? override!['nativeVideo'] as bool
      : null;

  final protocolHasAudio =
      protocol == NativeInputProtocol.openAiChat ||
      protocol == NativeInputProtocol.gemini ||
      (protocol == NativeInputProtocol.responses &&
          support != ResponsesMediaSupport.none);
  final protocolHasVideo = _protocolSupportsVideo(cfg, protocol, support);

  final defaultAudio = protocol == NativeInputProtocol.responses
      ? support != ResponsesMediaSupport.none
      : nativeAudioDefaultFor(cfg);
  final defaultVideo = protocol == NativeInputProtocol.responses
      ? support == ResponsesMediaSupport.audioAndVideo
      : nativeVideoDefaultFor(cfg);

  return NativeInputPolicy(
    protocol: protocol,
    baseUrl: cfg.baseUrl,
    nativePdf: supportsPdf && (forcedPdf ?? nativePdfDefaultFor(cfg)),
    nativeAudio:
        supportsAudio && protocolHasAudio && (forcedAudio ?? defaultAudio),
    nativeVideo:
        supportsVideo && protocolHasVideo && (forcedVideo ?? defaultVideo),
    responsesMedia: support,
  );
}
