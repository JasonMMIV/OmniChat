import '../../providers/settings_provider.dart';

/// Built-in tool name constants for API integrations.
/// Use these constants instead of raw strings to ensure consistency.
abstract class BuiltInToolNames {
  // Common
  static const search = 'search';
  static const webFetch = 'web_fetch';

  // Google/Gemini specific
  static const urlContext = 'url_context';
  static const codeExecution = 'code_execution';
  static const youtube = 'youtube';

  // OpenAI specific
  static const codeInterpreter = 'code_interpreter';
  static const imageGeneration = 'image_generation';

  /// Normalize a tool name to snake_case format.
  /// Handles legacy camelCase formats for backward compatibility.
  static String normalize(String name) {
    final lower = name.trim().toLowerCase();
    switch (lower) {
      case 'urlcontext':
        return urlContext;
      case 'webfetch':
        return webFetch;
      case 'codeexecution':
        return codeExecution;
      case 'codeinterpreter':
        return codeInterpreter;
      case 'imagegeneration':
        return imageGeneration;
      default:
        return lower;
    }
  }

  /// Parse tool names from persisted settings and normalize them.
  ///
  /// Accepts legacy/unknown types defensively (e.g. null, non-iterables).
  /// Returns a mutable Set even when empty to avoid read-only mutation crashes.
  static Set<String> parseAndNormalize(Object? raw) {
    if (raw == null) return <String>{};
    if (raw is! Iterable) return <String>{};
    final out = <String>{};
    for (final e in raw) {
      final v = normalize(e.toString());
      if (v.isNotEmpty) out.add(v);
    }
    return out;
  }

  /// Resolve the upstream/vendor model id for a given logical model key
  /// (mirrors ChatApiService._apiModelId).
  static String effectiveModelId({
    required ProviderConfig? cfg,
    required String modelId,
  }) {
    try {
      final ov = cfg?.modelOverrides[modelId];
      if (ov is Map<String, dynamic>) {
        final raw = (ov['apiModelId'] ?? ov['api_model_id'])?.toString().trim();
        if (raw != null && raw.isNotEmpty) return raw;
      }
    } catch (_) {}
    return modelId;
  }

  /// Stable ordering for persisting tool lists (keeps UI diffs minimal).
  static List<String> orderedForStorage(Iterable<String> tools) {
    final remaining = Set<String>.from(tools);
    const preferredOrder = <String>[
      BuiltInToolNames.search,
      BuiltInToolNames.webFetch,
      BuiltInToolNames.urlContext,
      BuiltInToolNames.codeExecution,
      BuiltInToolNames.youtube,
      BuiltInToolNames.codeInterpreter,
      BuiltInToolNames.imageGeneration,
    ];
    final out = <String>[
      for (final k in preferredOrder)
        if (remaining.remove(k)) k,
      ...remaining,
    ];
    return out;
  }
}

/// Utility class for checking provider-specific built-in tool support.
abstract class BuiltInToolsHelper {
  /// Check if a provider supports built-in tools configuration.
  static bool supportsBuiltInTools(ProviderKind kind) {
    return kind == ProviderKind.google ||
        kind == ProviderKind.openai ||
        kind == ProviderKind.neuralwatt;
  }

  /// Check if the provider/model combination supports search tool.
  static bool supportsSearch({
    required ProviderKind kind,
    required bool useResponseApi,
    String? modelId,
    ProviderConfig? cfg,
  }) {
    switch (kind) {
      case ProviderKind.google:
        return true;
      case ProviderKind.claude:
        return true;
      case ProviderKind.neuralwatt:
      case ProviderKind.openai:
        // OpenAI requires Responses API, or Grok models
        if (isOpenRouterProvider(cfg)) return cfg?.useResponseApi != true;
        if (useResponseApi) return true;
        if (modelId != null && modelId.toLowerCase().contains('grok')) {
          return true;
        }
        return false;
    }
  }

  /// Whether the provider/baseUrl is the official Anthropic API. Server-side
  /// tools are only available there; Claude-compatible relays (DeepSeek,
  /// gateways, custom proxies) must not receive them.
  static bool isOfficialAnthropicEndpoint(ProviderConfig? cfg) {
    if (cfg == null) return false;
    final raw = cfg.baseUrl.trim();
    if (raw.isEmpty) return true;
    final host = Uri.tryParse(raw)?.host.toLowerCase() ?? '';
    return host == 'api.anthropic.com';
  }

  /// Whether the provider/baseUrl is an OpenRouter endpoint.
  static bool isOpenRouterProvider(ProviderConfig? cfg) {
    if (cfg == null) return false;
    final host = Uri.tryParse(cfg.baseUrl)?.host.toLowerCase() ?? '';
    final providerId = cfg.id.toLowerCase();
    return host.contains('openrouter.ai') || providerId.contains('openrouter');
  }

  /// Whether the provider/baseUrl is a DeepSeek endpoint (including
  /// DeepSeek-Anthropic Claude-compatible providers).
  static bool isDeepSeekProvider(ProviderConfig? cfg) {
    if (cfg == null) return false;
    final host = Uri.tryParse(cfg.baseUrl)?.host.toLowerCase() ?? '';
    final providerId = cfg.id.toLowerCase();
    final providerName = cfg.name.toLowerCase();
    return host.contains('deepseek.com') ||
        providerId.contains('deepseek') ||
        providerName.contains('deepseek');
  }

  /// Whether the provider/model combination supports built-in web search,
  /// based on the provider kind plus provider-level (OpenRouter/DeepSeek)
  /// and model-level (Grok / Responses API) heuristics.
  static bool supportsBuiltInSearchForModel({
    required ProviderConfig? cfg,
    required String? modelId,
  }) {
    if (cfg == null || (modelId ?? '').trim().isEmpty) return false;
    final kind = ProviderConfig.classify(
      cfg.id,
      explicitType: cfg.providerType,
    );
    final upstreamModelId = BuiltInToolNames.effectiveModelId(
      cfg: cfg,
      modelId: modelId!,
    );
    switch (kind) {
      case ProviderKind.google:
        return true;
      case ProviderKind.claude:
        if (isDeepSeekProvider(cfg)) return true;
        return true;
      case ProviderKind.neuralwatt:
      case ProviderKind.openai:
        if (isOpenRouterProvider(cfg)) {
          return cfg.useResponseApi != true;
        }
        if (upstreamModelId.toLowerCase().contains('grok')) return true;
        if (cfg.useResponseApi == true) {
          return _isOpenAIResponsesBuiltInSearchSupportedModel(upstreamModelId);
        }
        return false;
    }
  }

  /// Whether the provider/model supports a provider-side web fetch tool.
  ///
  /// This reports capability only; the user still has to opt in through the
  /// model's `builtInTools` list.
  static bool supportsNativeWebFetch({
    required ProviderConfig? cfg,
    required String? modelId,
  }) {
    if (cfg == null || (modelId ?? '').trim().isEmpty) return false;
    final kind = ProviderConfig.classify(
      cfg.id,
      explicitType: cfg.providerType,
    );
    switch (kind) {
      case ProviderKind.google:
        return true;
      case ProviderKind.claude:
        return isOfficialAnthropicEndpoint(cfg);
      case ProviderKind.neuralwatt:
      case ProviderKind.openai:
        return isOpenRouterProvider(cfg) && cfg.useResponseApi != true;
    }
  }

  /// Whether the model's built-in web fetch is both supported and enabled.
  static bool isNativeWebFetchEnabled({
    required ProviderConfig? cfg,
    required String? modelId,
  }) {
    if (!supportsNativeWebFetch(cfg: cfg, modelId: modelId)) return false;
    final builtIns = _builtInToolsFor(cfg!, modelId!);
    final kind = ProviderConfig.classify(
      cfg.id,
      explicitType: cfg.providerType,
    );
    switch (kind) {
      case ProviderKind.google:
        return builtIns.contains(BuiltInToolNames.urlContext);
      case ProviderKind.claude:
        return builtIns.contains(BuiltInToolNames.webFetch);
      case ProviderKind.neuralwatt:
      case ProviderKind.openai:
        return isOpenRouterProvider(cfg) &&
            cfg.useResponseApi != true &&
            builtIns.contains(BuiltInToolNames.webFetch);
    }
  }

  /// Whether a provider-side search tool is enabled for this model.
  ///
  /// Gemini is special: any Gemini built-in disables function declarations,
  /// so `url_context` / `code_execution` also suppress the client search tool.
  static bool isNativeWebSearchEnabled({
    required ProviderConfig? cfg,
    required String? modelId,
  }) {
    if (cfg == null || (modelId ?? '').trim().isEmpty) return false;
    final builtIns = _builtInToolsFor(cfg, modelId!);
    final kind = ProviderConfig.classify(
      cfg.id,
      explicitType: cfg.providerType,
    );
    switch (kind) {
      case ProviderKind.google:
        return builtIns.contains(BuiltInToolNames.search) ||
            builtIns.contains(BuiltInToolNames.urlContext) ||
            builtIns.contains(BuiltInToolNames.codeExecution) ||
            builtIns.contains(BuiltInToolNames.youtube);
      case ProviderKind.claude:
        return builtIns.contains(BuiltInToolNames.search);
      case ProviderKind.neuralwatt:
      case ProviderKind.openai:
        return isOpenRouterProvider(cfg) &&
            cfg.useResponseApi != true &&
            builtIns.contains(BuiltInToolNames.search);
    }
  }

  static Set<String> _builtInToolsFor(ProviderConfig cfg, String modelId) {
    try {
      final ov = cfg.modelOverrides[modelId];
      if (ov is Map) {
        return BuiltInToolNames.parseAndNormalize(ov['builtInTools']);
      }
    } catch (_) {}
    return const <String>{};
  }

  static bool _isOpenAIResponsesBuiltInSearchSupportedModel(String? modelId) {
    final m = _normalizedModelId(modelId);
    return m.startsWith('gpt-4o') ||
        m.startsWith('gpt-4.1') ||
        m.startsWith('o4-mini') ||
        m == 'o3' ||
        m.startsWith('o3-') ||
        m.startsWith('gpt-5');
  }

  static String _normalizedModelId(String? modelId) =>
      (modelId ?? '').trim().toLowerCase();

  /// Whether the official Claude model supports the new dynamic web search
  /// tool version (`web_search_20260209` with dynamic filtering).
  static bool isClaudeDynamicWebSearchSupportedModel(String? modelId) {
    final normalized = _normalizedModelId(modelId);
    return normalized.contains('mythos') ||
        normalized == 'claude-fable-5' ||
        normalized == 'claude-opus-4-8' ||
        normalized == 'claude-opus-4-7' ||
        normalized == 'claude-opus-4-6' ||
        normalized == 'claude-sonnet-4-6';
  }

  /// Whether the provider/model combination supports Claude dynamic web search.
  static bool supportsClaudeDynamicWebSearchForModel({
    required ProviderConfig? cfg,
    required String? modelId,
  }) {
    if (cfg == null || (modelId ?? '').trim().isEmpty) return false;
    final kind = ProviderConfig.classify(
      cfg.id,
      explicitType: cfg.providerType,
    );
    if (kind != ProviderKind.claude) return false;
    final upstreamModelId = BuiltInToolNames.effectiveModelId(
      cfg: cfg,
      modelId: modelId!,
    );
    return !isDeepSeekProvider(cfg) &&
        isClaudeDynamicWebSearchSupportedModel(upstreamModelId);
  }

  /// Whether Claude dynamic web search is enabled for the model, i.e. the
  /// per-model override sets `webSearch.toolVersion = web_search_20260209`.
  static bool isClaudeDynamicWebSearchEnabled({
    required ProviderConfig? cfg,
    required String? modelId,
  }) {
    if (!supportsClaudeDynamicWebSearchForModel(cfg: cfg, modelId: modelId)) {
      return false;
    }
    if (cfg == null || modelId == null || modelId.trim().isEmpty) {
      return false;
    }
    final rawOv = cfg.modelOverrides[modelId];
    final ov = rawOv is Map ? rawOv : null;
    final rawWs = ov?['webSearch'];
    if (rawWs is! Map) return false;
    final ws = rawWs.cast<String, dynamic>();
    return ws['toolVersion'] == 'web_search_20260209' ||
        ws['tool_version'] == 'web_search_20260209';
  }

  /// The Claude built-in search server tool type to use: the new dynamic
  /// version (`web_search_20260209`) when enabled, otherwise the legacy
  /// `web_search_20250305`.
  static String claudeBuiltInSearchToolType({
    required ProviderConfig? cfg,
    required String? modelId,
  }) {
    return isClaudeDynamicWebSearchEnabled(cfg: cfg, modelId: modelId)
        ? 'web_search_20260209'
        : 'web_search_20250305';
  }

  /// Anthropic beta header value for a pinned web-fetch tool version, or
  /// null for the stable `web_fetch` alias.
  static String? claudeWebFetchBetaHeader(String toolType) {
    switch (toolType) {
      case 'web_fetch_20250910':
        return 'web-fetch-2025-09-10';
      case 'web_fetch_20251119':
        return 'web-fetch-2025-11-19';
      case 'web_fetch_20260209':
        return 'web-fetch-2026-02-09';
      case 'web_fetch_20260309':
        return 'web-fetch-2026-03-09';
      case 'web_fetch_20260318':
        return 'web-fetch-2026-03-18';
      default:
        return null;
    }
  }

  /// The Claude web fetch server tool type. `web_fetch` is the stable alias;
  /// pinned beta versions require the matching anthropic-beta header.
  static String claudeBuiltInFetchToolType({
    required ProviderConfig? cfg,
    required String? modelId,
  }) {
    if (cfg == null || (modelId ?? '').trim().isEmpty) return 'web_fetch';
    final rawOv = cfg.modelOverrides[modelId!];
    final ov = rawOv is Map ? rawOv : null;
    final rawWf = ov?['webFetch'];
    if (rawWf is! Map) return 'web_fetch';
    final wf = rawWf.cast<String, dynamic>();
    final version = (wf['toolVersion'] ?? wf['tool_version'] ?? '')
        .toString()
        .trim();
    if (version.isEmpty) return 'web_fetch';
    const allowed = <String>{
      'web_fetch',
      'web_fetch_20250910',
      'web_fetch_20251119',
      'web_fetch_20260209',
      'web_fetch_20260309',
      'web_fetch_20260318',
    };
    return allowed.contains(version) ? version : 'web_fetch';
  }

  /// Get active built-in tools from model overrides.
  static BuiltInToolsState getActiveTools({
    required ProviderConfig? cfg,
    required String? modelId,
  }) {
    if (cfg == null || modelId == null) {
      return const BuiltInToolsState();
    }

    final kind = ProviderConfig.classify(
      cfg.id,
      explicitType: cfg.providerType,
    );
    final rawOv = cfg.modelOverrides[modelId];
    final ov = rawOv is Map ? rawOv : null;
    final builtInSet = BuiltInToolNames.parseAndNormalize(ov?['builtInTools']);

    bool searchActive = builtInSet.contains(BuiltInToolNames.search);
    bool webFetchActive = false;
    bool codeExecutionActive = false;
    bool urlContextActive = false;
    bool youtubeActive = false;
    bool codeInterpreterActive = false;
    bool imageGenerationActive = false;

    if (kind == ProviderKind.google) {
      codeExecutionActive = builtInSet.contains(BuiltInToolNames.codeExecution);
      urlContextActive = builtInSet.contains(BuiltInToolNames.urlContext);
      youtubeActive = builtInSet.contains(BuiltInToolNames.youtube);
      webFetchActive = urlContextActive;
    } else if (kind == ProviderKind.openai || kind == ProviderKind.neuralwatt) {
      codeInterpreterActive = builtInSet.contains(
        BuiltInToolNames.codeInterpreter,
      );
      imageGenerationActive = builtInSet.contains(
        BuiltInToolNames.imageGeneration,
      );
      webFetchActive =
          isOpenRouterProvider(cfg) &&
          cfg.useResponseApi != true &&
          builtInSet.contains(BuiltInToolNames.webFetch);
    } else if (kind == ProviderKind.claude) {
      webFetchActive =
          isOfficialAnthropicEndpoint(cfg) &&
          builtInSet.contains(BuiltInToolNames.webFetch);
    }

    return BuiltInToolsState(
      searchActive: searchActive,
      webFetchActive: webFetchActive,
      codeExecutionActive: codeExecutionActive,
      urlContextActive: urlContextActive,
      youtubeActive: youtubeActive,
      codeInterpreterActive: codeInterpreterActive,
      imageGenerationActive: imageGenerationActive,
    );
  }
}

/// State class representing active built-in tools.
class BuiltInToolsState {
  final bool searchActive;
  final bool webFetchActive;
  final bool codeExecutionActive;
  final bool urlContextActive;
  final bool youtubeActive;
  final bool codeInterpreterActive;
  final bool imageGenerationActive;

  const BuiltInToolsState({
    this.searchActive = false,
    this.webFetchActive = false,
    this.codeExecutionActive = false,
    this.urlContextActive = false,
    this.youtubeActive = false,
    this.codeInterpreterActive = false,
    this.imageGenerationActive = false,
  });

  /// Returns true if any Gemini-specific built-in tool is active.
  bool get anyGeminiToolActive =>
      codeExecutionActive || urlContextActive || youtubeActive;

  /// Returns true if any built-in tool that conflicts with MCP is active.
  bool get anyMcpConflictingToolActive =>
      searchActive || codeExecutionActive || urlContextActive;
}
