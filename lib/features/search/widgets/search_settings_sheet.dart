import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/settings_provider.dart';
import '../../../core/services/search/search_service.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/services/api/builtin_tools.dart';
import '../../../icons/lucide_adapter.dart';
import '../pages/search_services_page.dart';

import 'package:flutter_svg/flutter_svg.dart';

import '../../../l10n/app_localizations.dart';
import '../../../utils/brand_assets.dart';
import '../../../shared/widgets/ios_switch.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../core/services/haptics.dart';

Future<void> showSearchSettingsSheet(BuildContext context) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => const _SearchSettingsSheet(),
  );
}

class _SearchSettingsSheet extends StatelessWidget {
  const _SearchSettingsSheet();

  String _nameOf(BuildContext context, SearchServiceOptions s) {
    final svc = SearchService.getService(s);
    return svc.name;
  }

  String? _statusOf(BuildContext context, SearchServiceOptions s) {
    final l10n = AppLocalizations.of(context)!;
    if (s is BingLocalOptions) return null;
    // ignore: deprecated_member_use_from_same_package
    if (s is DuckDuckGoOptions) return l10n.searchServicesPageConfiguredStatus;
    if (s is TavilyOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is ExaOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is ZhipuOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is SearXNGOptions) {
      return s.url.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageUrlRequiredStatus;
    }
    if (s is LinkUpOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is BraveOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is GoogleOptions) {
      return s.apiKey.isNotEmpty && s.searchEngineId.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is MetasoOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is OllamaOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is JinaOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is PerplexityOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is BochaOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is DoubaoOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is StepFunOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageApiKeyRequiredStatus;
    }
    if (s is FirecrawlOptions) return l10n.searchServicesPageConfiguredStatus;
    if (s is ArxivOptions) return l10n.searchServicesPageConfiguredStatus;
    if (s is PubMedOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageNoKeyRequiredStatus;
    }
    if (s is SemanticScholarOptions) {
      return s.apiKey.isNotEmpty
          ? l10n.searchServicesPageConfiguredStatus
          : l10n.searchServicesPageNoKeyRequiredStatus;
    }
    return null;
  }

  Future<void> _setClaudeDynamicWebSearchEnabled({
    required SettingsProvider settings,
    required ProviderConfig providerCfg,
    required String providerKey,
    required String modelId,
    required bool enabled,
  }) async {
    final overrides = Map<String, dynamic>.from(providerCfg.modelOverrides);
    final rawMo = overrides[modelId];
    final baseMo = rawMo is Map ? rawMo : null;
    final mo = Map<String, dynamic>.from(
      baseMo?.map((k, val) => MapEntry(k.toString(), val)) ??
          const <String, dynamic>{},
    );
    final rawWs = mo['webSearch'];
    final ws = Map<String, dynamic>.from(
      rawWs is Map
          ? rawWs.map((k, val) => MapEntry(k.toString(), val))
          : const <String, dynamic>{},
    );
    if (enabled) {
      ws['toolVersion'] = 'web_search_20260209';
    } else {
      ws.remove('toolVersion');
      ws.remove('tool_version');
    }
    if (ws.isEmpty) {
      mo.remove('webSearch');
    } else {
      mo['webSearch'] = ws;
    }
    overrides[modelId] = mo;
    await settings.setProviderConfig(
      providerKey,
      providerCfg.copyWith(modelOverrides: overrides),
    );
  }

  Future<void> _setBuiltInToolEnabled({
    required SettingsProvider settings,
    required ProviderConfig providerCfg,
    required String providerKey,
    required String modelId,
    required String tool,
    required bool enabled,
  }) async {
    final overrides = Map<String, dynamic>.from(providerCfg.modelOverrides);
    final rawMo = overrides[modelId];
    final baseMo = rawMo is Map ? rawMo : null;
    final mo = Map<String, dynamic>.from(
      baseMo?.map((k, val) => MapEntry(k.toString(), val)) ??
          const <String, dynamic>{},
    );
    final builtIns = BuiltInToolNames.parseAndNormalize(mo['builtInTools']);
    if (enabled) {
      builtIns.add(tool);
    } else {
      builtIns.remove(tool);
    }
    if (builtIns.isEmpty) {
      mo.remove('builtInTools');
    } else {
      mo['builtInTools'] = BuiltInToolNames.orderedForStorage(builtIns);
    }
    overrides[modelId] = mo;
    await settings.setProviderConfig(
      providerKey,
      providerCfg.copyWith(modelOverrides: overrides),
    );
  }

  Future<void> _editNativeWebFetchSettings({
    required BuildContext context,
    required ProviderConfig providerCfg,
    required String providerKey,
    required String modelId,
  }) async {
    final settings = context.read<SettingsProvider>();
    final rawOv = providerCfg.modelOverrides[modelId];
    final ov = rawOv is Map ? rawOv : null;
    final rawWf = ov?['webFetch'];
    final wf = rawWf is Map
        ? Map<String, dynamic>.from(
            rawWf.map((k, val) => MapEntry(k.toString(), val)),
          )
        : <String, dynamic>{};

    final maxTokensCtrl = TextEditingController(
      text: (wf['maxContentTokens'] ?? wf['max_content_tokens'] ?? 30000)
          .toString(),
    );
    final maxUsesCtrl = TextEditingController(
      text: (wf['maxUses'] ?? wf['max_uses'] ?? '').toString(),
    );
    final allowedCtrl = TextEditingController(
      text:
          ((wf['allowedDomains'] ?? wf['allowed_domains']) as List? ??
                  const <dynamic>[])
              .map((e) => e.toString())
              .join(', '),
    );
    final blockedCtrl = TextEditingController(
      text:
          ((wf['blockedDomains'] ?? wf['blocked_domains']) as List? ??
                  const <dynamic>[])
              .map((e) => e.toString())
              .join(', '),
    );
    final engineCtrl = TextEditingController(
      text: (wf['engine'] ?? '').toString(),
    );
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;

    Widget field(
      TextEditingController controller,
      String label, {
      String? hint,
      TextInputType? keyboardType,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 18,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.searchSettingsSheetBuiltinFetchAdvanced,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                field(
                  maxTokensCtrl,
                  l10n.searchSettingsSheetWebFetchMaxContentTokens,
                  hint: '1024–200000',
                  keyboardType: TextInputType.number,
                ),
                field(
                  maxUsesCtrl,
                  l10n.searchSettingsSheetWebFetchMaxUses,
                  hint: '1–20',
                  keyboardType: TextInputType.number,
                ),
                field(
                  allowedCtrl,
                  l10n.searchSettingsSheetWebFetchAllowedDomains,
                  hint: 'docs.example.com, example.org',
                ),
                field(
                  blockedCtrl,
                  l10n.searchSettingsSheetWebFetchBlockedDomains,
                  hint: 'private.example.com',
                ),
                if (BuiltInToolsHelper.isOpenRouterProvider(providerCfg))
                  field(
                    engineCtrl,
                    l10n.searchSettingsSheetWebFetchEngine,
                    hint: 'exa',
                  ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(l10n.searchSettingsSheetBuiltinFetchSave),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved != true) {
      maxTokensCtrl.dispose();
      maxUsesCtrl.dispose();
      allowedCtrl.dispose();
      blockedCtrl.dispose();
      engineCtrl.dispose();
      return;
    }

    List<String> splitDomains(String value) => value
        .split(RegExp(r'[\n,]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();

    final next = Map<String, dynamic>.from(wf);
    final maxTokens = int.tryParse(maxTokensCtrl.text.trim());
    if (maxTokens != null && maxTokens > 0) {
      next['maxContentTokens'] = maxTokens.clamp(1024, 200000);
    } else {
      next.remove('maxContentTokens');
      next.remove('max_content_tokens');
    }
    final maxUses = int.tryParse(maxUsesCtrl.text.trim());
    if (maxUses != null && maxUses > 0) {
      next['maxUses'] = maxUses.clamp(1, 20);
    } else {
      next.remove('maxUses');
      next.remove('max_uses');
    }
    final allowed = splitDomains(allowedCtrl.text);
    if (allowed.isEmpty) {
      next.remove('allowedDomains');
      next.remove('allowed_domains');
    } else {
      next['allowedDomains'] = allowed;
    }
    final blocked = splitDomains(blockedCtrl.text);
    if (blocked.isEmpty) {
      next.remove('blockedDomains');
      next.remove('blocked_domains');
    } else {
      next['blockedDomains'] = blocked;
    }
    final engine = engineCtrl.text.trim();
    if (engine.isEmpty) {
      next.remove('engine');
    } else {
      next['engine'] = engine;
    }
    maxTokensCtrl.dispose();
    maxUsesCtrl.dispose();
    allowedCtrl.dispose();
    blockedCtrl.dispose();
    engineCtrl.dispose();

    final overrides = Map<String, dynamic>.from(providerCfg.modelOverrides);
    final rawMo = overrides[modelId];
    final baseMo = rawMo is Map ? rawMo : null;
    final mo = Map<String, dynamic>.from(
      baseMo?.map((k, val) => MapEntry(k.toString(), val)) ??
          const <String, dynamic>{},
    );
    if (next.isEmpty) {
      mo.remove('webFetch');
    } else {
      mo['webFetch'] = next;
    }
    overrides[modelId] = mo;
    await settings.setProviderConfig(
      providerKey,
      providerCfg.copyWith(modelOverrides: overrides),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final settings = context.watch<SettingsProvider>();
    final ap = context.watch<AssistantProvider>();
    final a = ap.currentAssistant;
    final services = settings.searchServices;
    final selectedIds = settings.searchSelectedProviders;
    final enabled = settings.searchEnabled;

    // Determine if current selected model supports built-in search
    final providerKey = a?.chatModelProvider ?? settings.currentModelProvider;
    final modelId = a?.chatModelId ?? settings.currentModelId;
    final cfg = (providerKey != null)
        ? settings.getProviderConfig(providerKey)
        : null;
    final isGeminiProvider =
        cfg != null && cfg.providerType == ProviderKind.google;
    final isClaude = cfg != null && cfg.providerType == ProviderKind.claude;
    final isOpenAIResponses =
        cfg != null &&
        cfg.providerType == ProviderKind.openai &&
        (cfg.useResponseApi == true);
    final isOpenRouter =
        cfg != null &&
        cfg.providerType == ProviderKind.openai &&
        BuiltInToolsHelper.isOpenRouterProvider(cfg);
    final isGrok =
        cfg != null &&
        cfg.providerType == ProviderKind.openai &&
        (modelId ?? '').toLowerCase().contains('grok');
    final supportsNativeWebFetch = BuiltInToolsHelper.supportsNativeWebFetch(
      cfg: cfg,
      modelId: modelId,
    );
    final hasNativeWebFetch = BuiltInToolsHelper.isNativeWebFetchEnabled(
      cfg: cfg,
      modelId: modelId,
    );
    // Google's url_context switch lives in the model detail sheet; do not
    // duplicate it here. This sheet toggles Claude / OpenRouter server fetch.
    final showNativeWebFetchToggle =
        cfg != null &&
        cfg.providerType != ProviderKind.google &&
        supportsNativeWebFetch;

    // Read current built-in search/url_context toggle from modelOverrides
    bool hasBuiltInSearch = false;
    bool hasUrlContext = false;
    if ((isGeminiProvider || isClaude || isOpenAIResponses || isGrok) &&
        providerKey != null &&
        (modelId ?? '').isNotEmpty) {
      final mid = modelId!;
      final rawOv = cfg!.modelOverrides[mid];
      final ov = rawOv is Map ? rawOv : null;
      final builtInSet = BuiltInToolNames.parseAndNormalize(
        ov?['builtInTools'],
      );
      hasBuiltInSearch = builtInSet.contains(BuiltInToolNames.search);
      hasUrlContext = builtInSet.contains(BuiltInToolNames.urlContext);
    }
    // When url_context is active, treat as built-in search mode (hide external search options)
    final builtInMode = hasBuiltInSearch || hasUrlContext;
    final supportsClaudeDynamicWebSearch =
        BuiltInToolsHelper.supportsClaudeDynamicWebSearchForModel(
          cfg: cfg,
          modelId: modelId,
        );
    final hasClaudeDynamicWebSearch =
        BuiltInToolsHelper.isClaudeDynamicWebSearchEnabled(
          cfg: cfg,
          modelId: modelId,
        );
    // Claude supported models per Anthropic docs
    final claudeSupportedModels = <String>{
      'claude-fable-5',
      'claude-opus-4-8',
      'claude-opus-4-7',
      'claude-opus-4-6',
      'claude-sonnet-4-6',
      'claude-sonnet-4-5-20250929',
      'claude-sonnet-4-20250514',
      'claude-3-7-sonnet-20250219',
      'claude-haiku-4-5-20251001',
      'claude-3-5-haiku-latest',
      'claude-opus-4-1-20250805',
      'claude-opus-4-20250514',
    };
    final isClaudeSupportedModel =
        isClaude &&
        (modelId != null) &&
        (claudeSupportedModels.contains(modelId.toLowerCase()) ||
            BuiltInToolsHelper.isDeepSeekProvider(cfg));
    // OpenAI Responses supported models for web_search tool
    bool _isOpenAIResponsesSupportedModel(String id) {
      final m = id.toLowerCase();
      return m.startsWith('gpt-4o') ||
          m.startsWith('gpt-4.1') ||
          m.startsWith('o4-mini') ||
          m == 'o3' ||
          m.startsWith('o3-') ||
          m.startsWith('gpt-5');
    }

    final isOpenAIResponsesSupportedModel =
        isOpenAIResponses &&
        (modelId != null) &&
        _isOpenAIResponsesSupportedModel(modelId!);

    final maxHeight = MediaQuery.of(context).size.height * 0.8;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.onSurface.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    l10n.searchSettingsSheetTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Built-in search toggle (Gemini, Claude supported, or OpenAI Responses supported)
                if ((isGeminiProvider ||
                        isClaudeSupportedModel ||
                        isOpenAIResponsesSupportedModel ||
                        isOpenRouter ||
                        isGrok ||
                        supportsNativeWebFetch) &&
                    (providerKey != null) &&
                    (modelId ?? '').isNotEmpty) ...[
                  IosCardPress(
                    borderRadius: BorderRadius.circular(14),
                    baseColor: cs.surface,
                    duration: const Duration(milliseconds: 260),
                    onTap: () async {
                      if (providerKey == null || (modelId ?? '').isEmpty) {
                        return;
                      }
                      Haptics.light();
                      final bool v = !hasBuiltInSearch;
                      final mid = modelId!;
                      final overrides = Map<String, dynamic>.from(
                        cfg!.modelOverrides,
                      );
                      final rawMo = overrides[mid];
                      final baseMo = rawMo is Map ? rawMo : null;
                      final mo = Map<String, dynamic>.from(
                        baseMo?.map((k, val) => MapEntry(k.toString(), val)) ??
                            const <String, dynamic>{},
                      );
                      final builtIns = BuiltInToolNames.parseAndNormalize(
                        mo['builtInTools'],
                      );
                      if (v) {
                        builtIns.add(BuiltInToolNames.search);
                      } else {
                        builtIns.remove(BuiltInToolNames.search);
                      }
                      if (builtIns.isEmpty) {
                        mo.remove('builtInTools');
                      } else {
                        mo['builtInTools'] = BuiltInToolNames.orderedForStorage(
                          builtIns,
                        );
                      }
                      overrides[mid] = mo;
                      await context.read<SettingsProvider>().setProviderConfig(
                        providerKey,
                        cfg.copyWith(modelOverrides: overrides),
                      );
                      if (v) {
                        await context.read<SettingsProvider>().setSearchEnabled(
                          false,
                        );
                      }
                    },
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Icon(Lucide.Search, size: 20, color: cs.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.searchSettingsSheetBuiltinSearchTitle,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        IosSwitch(
                          value: hasBuiltInSearch,
                          onChanged: (v) async {
                            if (providerKey == null ||
                                (modelId ?? '').isEmpty) {
                              return;
                            }
                            Haptics.light();
                            final mid = modelId!;
                            final overrides = Map<String, dynamic>.from(
                              cfg!.modelOverrides,
                            );
                            final rawMo = overrides[mid];
                            final baseMo = rawMo is Map ? rawMo : null;
                            final mo = Map<String, dynamic>.from(
                              baseMo?.map(
                                    (k, val) => MapEntry(k.toString(), val),
                                  ) ??
                                  const <String, dynamic>{},
                            );
                            final builtIns = BuiltInToolNames.parseAndNormalize(
                              mo['builtInTools'],
                            );
                            if (v) {
                              builtIns.add(BuiltInToolNames.search);
                            } else {
                              builtIns.remove(BuiltInToolNames.search);
                            }
                            if (builtIns.isEmpty) {
                              mo.remove('builtInTools');
                            } else {
                              mo['builtInTools'] =
                                  BuiltInToolNames.orderedForStorage(builtIns);
                            }
                            overrides[mid] = mo;
                            await context
                                .read<SettingsProvider>()
                                .setProviderConfig(
                                  providerKey,
                                  cfg.copyWith(modelOverrides: overrides),
                                );
                            if (v) {
                              await context
                                  .read<SettingsProvider>()
                                  .setSearchEnabled(false);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (supportsClaudeDynamicWebSearch)
                    Builder(
                      builder: (context) {
                        final providerCfg = cfg!;
                        final mid = modelId!;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: IosCardPress(
                            borderRadius: BorderRadius.circular(14),
                            baseColor: cs.surface,
                            duration: const Duration(milliseconds: 260),
                            onTap: () async {
                              Haptics.light();
                              await _setClaudeDynamicWebSearchEnabled(
                                settings: context.read<SettingsProvider>(),
                                providerCfg: providerCfg,
                                providerKey: providerKey,
                                modelId: mid,
                                enabled: !hasClaudeDynamicWebSearch,
                              );
                            },
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Lucide.Search,
                                  size: 20,
                                  color: cs.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        l10n.searchSettingsSheetClaudeDynamicSearchTitle,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        l10n.searchSettingsSheetClaudeDynamicSearchDescription,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: cs.onSurface.withValues(
                                            alpha: 0.7,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IosSwitch(
                                  value: hasClaudeDynamicWebSearch,
                                  onChanged: (v) async {
                                    Haptics.light();
                                    await _setClaudeDynamicWebSearchEnabled(
                                      settings: context
                                          .read<SettingsProvider>(),
                                      providerCfg: providerCfg,
                                      providerKey: providerKey,
                                      modelId: mid,
                                      enabled: v,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  if (showNativeWebFetchToggle &&
                      providerKey != null &&
                      (modelId ?? '').isNotEmpty) ...[
                    IosCardPress(
                      borderRadius: BorderRadius.circular(14),
                      baseColor: cs.surface,
                      duration: const Duration(milliseconds: 260),
                      onTap: () async {
                        Haptics.light();
                        await _setBuiltInToolEnabled(
                          settings: context.read<SettingsProvider>(),
                          providerCfg: cfg!,
                          providerKey: providerKey,
                          modelId: modelId!,
                          tool: BuiltInToolNames.webFetch,
                          enabled: !hasNativeWebFetch,
                        );
                      },
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Icon(Lucide.FileText, size: 20, color: cs.primary),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  l10n.searchSettingsSheetBuiltinFetchTitle,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  l10n.searchSettingsSheetBuiltinFetchDescription,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: cs.onSurface.withValues(alpha: 0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          IosSwitch(
                            value: hasNativeWebFetch,
                            onChanged: (v) async {
                              Haptics.light();
                              await _setBuiltInToolEnabled(
                                settings: context.read<SettingsProvider>(),
                                providerCfg: cfg!,
                                providerKey: providerKey,
                                modelId: modelId!,
                                tool: BuiltInToolNames.webFetch,
                                enabled: v,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                    if (hasNativeWebFetch) ...[
                      const SizedBox(height: 8),
                      IosCardPress(
                        borderRadius: BorderRadius.circular(14),
                        baseColor: cs.surface,
                        duration: const Duration(milliseconds: 260),
                        onTap: () => _editNativeWebFetchSettings(
                          context: context,
                          providerCfg: cfg!,
                          providerKey: providerKey,
                          modelId: modelId!,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Icon(Lucide.Settings2, size: 18, color: cs.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                l10n.searchSettingsSheetBuiltinFetchAdvanced,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(
                              Lucide.ChevronRight,
                              size: 18,
                              color: cs.onSurface.withValues(alpha: 0.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        l10n.searchSettingsSheetBuiltinFetchCostNote,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: cs.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ],
                ],

                // Toggle card
                if (!builtInMode) ...[
                  IosCardPress(
                    borderRadius: BorderRadius.circular(14),
                    baseColor: cs.surface,
                    duration: const Duration(milliseconds: 260),
                    onTap: () {
                      Haptics.light();
                      context.read<SettingsProvider>().setSearchEnabled(
                        !enabled,
                      );
                    },
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Icon(Lucide.Globe, size: 20, color: cs.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.searchSettingsSheetWebSearchTitle,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip:
                              l10n.searchSettingsSheetOpenSearchServicesTooltip,
                          icon: Icon(Lucide.Settings, size: 20),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SearchServicesPage(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 4),
                        IosSwitch(
                          value: enabled,
                          onChanged: (v) => context
                              .read<SettingsProvider>()
                              .setSearchEnabled(v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                // Services list (iOS-style rows like learning mode)
                if (!builtInMode && services.isNotEmpty) ...[
                  ...List.generate(services.length, (i) {
                    final s = services[i];
                    final order = selectedIds.indexOf(s.id);
                    final bool isSelected = order >= 0;
                    final bool showOrderBadge =
                        selectedIds.length > 1 && isSelected;
                    final Color onColor = isSelected
                        ? cs.primary
                        : cs.onSurface;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: SizedBox(
                        height: 48,
                        child: IosCardPress(
                          borderRadius: BorderRadius.circular(14),
                          baseColor: cs.surface,
                          duration: const Duration(milliseconds: 260),
                          onTap: () async {
                            Haptics.light();
                            final navigator = Navigator.of(context);
                            final sp = context.read<SettingsProvider>();
                            // Tap = make this the primary provider (moved to
                            // the top of the list) + select it + enable search.
                            await sp.promoteSearchProvider(s.id);
                            await sp.setSearchEnabled(true);
                            navigator.maybePop();
                          },
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              // Brand icon
                              _BrandBadge.forService(s, size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _nameOf(context, s),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: onColor,
                                  ),
                                ),
                              ),
                              // Order badges (1,2,3…) communicate provider
                              // priority — the first selected provider is
                              // the primary one.
                              if (showOrderBadge)
                                Container(
                                  width: 18,
                                  height: 18,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: cs.primary.withOpacity(0.14),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '${order + 1}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: cs.primary,
                                    ),
                                  ),
                                )
                              else if (isSelected)
                                Icon(Lucide.Check, size: 18, color: cs.primary)
                              else
                                const SizedBox(width: 18),
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                ] else if (!builtInMode) ...[
                  Text(
                    l10n.searchSettingsSheetNoServicesMessage,
                    style: TextStyle(color: cs.onSurface.withOpacity(0.7)),
                  ),
                ],
                // Web fetch kill switch (source / POST / private hosts live
                // on the Search Services page next to the provider list).
                if (!builtInMode) ...[
                  const SizedBox(height: 14),
                  IosCardPress(
                    borderRadius: BorderRadius.circular(14),
                    baseColor: cs.surface,
                    duration: const Duration(milliseconds: 260),
                    onTap: () {
                      Haptics.light();
                      context.read<SettingsProvider>().setWebFetchEnabled(
                        !settings.webFetchEnabled,
                      );
                    },
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: [
                        Icon(Lucide.FileText, size: 20, color: cs.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                l10n.searchWebFetchEnabledTitle,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.searchWebFetchEnabledDescription,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: cs.onSurface.withOpacity(0.65),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        IosSwitch(
                          value: settings.webFetchEnabled,
                          onChanged: (v) => context
                              .read<SettingsProvider>()
                              .setWebFetchEnabled(v),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ServiceTileLarge extends StatelessWidget {
  const _ServiceTileLarge({
    this.leading,
    required this.label,
    required this.selected,
    this.status,
    required this.onTap,
  });
  final Widget? leading;
  final String label;
  final bool selected;
  final _TileStatus? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = selected
        ? cs.primary.withOpacity(isDark ? 0.18 : 0.12)
        : (isDark ? Colors.white12 : const Color(0xFFF7F7F9));
    final fg = selected ? cs.primary : cs.onSurface.withOpacity(0.85);
    final border = selected ? Border.all(color: cs.primary, width: 1.2) : null;
    final statusBg = status?.bg ?? cs.onSurface.withOpacity(0.06);
    final statusFg = status?.fg ?? cs.onSurface.withOpacity(0.7);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: border,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: fg.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: leading ?? Icon(Lucide.Search, size: 18, color: fg),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    if ((status?.text ?? '').isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: statusBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          status!.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 10.5, color: statusFg),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TileStatus {
  final String text;
  final Color bg;
  final Color fg;
  const _TileStatus({required this.text, required this.bg, required this.fg});
}

// Brand badge for known services using assets/icons; falls back to letter if unknown
class _BrandBadge extends StatelessWidget {
  const _BrandBadge({required this.name, this.size = 20});
  final String name;
  final double size;

  static Widget forService(SearchServiceOptions s, {double size = 24}) {
    final n = _nameForService(s);
    return _BrandBadge(name: n, size: size);
  }

  static String _nameForService(SearchServiceOptions s) {
    if (s is BingLocalOptions) return 'bing';
    // ignore: deprecated_member_use_from_same_package
    if (s is DuckDuckGoOptions) return 'duckduckgo';
    if (s is TavilyOptions) return 'tavily';
    if (s is ExaOptions) return 'exa';
    if (s is ZhipuOptions) return 'zhipu';
    if (s is SearXNGOptions) return 'searxng';
    if (s is LinkUpOptions) return 'linkup';
    if (s is BraveOptions) return 'brave';
    if (s is GoogleOptions) return 'google';
    if (s is MetasoOptions) return 'metaso';
    if (s is OllamaOptions) return 'ollama';
    if (s is JinaOptions) return 'jina';
    if (s is PerplexityOptions) return 'perplexity';
    if (s is BochaOptions) return 'bocha';
    if (s is SerperOptions) return 'serper';
    if (s is GrokOptions) return 'grok';
    if (s is ArxivOptions) return 'arxiv';
    if (s is PubMedOptions) return 'pubmed';
    if (s is SemanticScholarOptions) return 'semanticscholar';
    return 'search';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // Use BrandAssets to get the icon path
    final asset = BrandAssets.assetForName(name);
    final bg = isDark ? Colors.white10 : cs.primary.withOpacity(0.1);
    if (asset != null) {
      if (asset!.endsWith('.svg')) {
        final isColorful = asset!.contains('color');
        final ColorFilter? tint = (isDark && !isColorful)
            ? const ColorFilter.mode(Colors.white, BlendMode.srcIn)
            : null;
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: SvgPicture.asset(
            asset!,
            width: size * 0.62,
            height: size * 0.62,
            colorFilter: tint,
          ),
        );
      } else {
        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Image.asset(
            asset!,
            width: size * 0.62,
            height: size * 0.62,
            fit: BoxFit.contain,
          ),
        );
      }
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(
        name.isNotEmpty ? name.characters.first.toUpperCase() : '?',
        style: TextStyle(
          color: cs.primary,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.42,
        ),
      ),
    );
  }
}
