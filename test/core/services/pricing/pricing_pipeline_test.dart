import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/message_usage.dart';
import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/pricing/cost_estimator.dart';
import 'package:OmniChat/core/services/pricing/model_price_override.dart';
import 'package:OmniChat/core/services/pricing/pricing_service.dart';
import 'package:OmniChat/core/services/pricing/pricing_types.dart';
import 'package:OmniChat/core/services/pricing/provider_identity.dart';
import 'package:OmniChat/core/services/pricing/provider_usage_parser.dart';

ProviderConfig _config(
  String baseUrl, {
  OAuthProvider? oauthProvider,
  bool? vertexAI,
  Map<String, dynamic> modelOverrides = const <String, dynamic>{},
}) {
  return ProviderConfig(
    id: 'p',
    enabled: true,
    name: 'P',
    apiKey: 'k',
    baseUrl: baseUrl,
    oauthProvider: oauthProvider,
    vertexAI: vertexAI,
    modelOverrides: modelOverrides,
  );
}

void main() {
  setUp(() {
    PricingService.instance.debugReset();
  });

  tearDown(() {
    PricingService.instance.debugReset();
  });

  group('PricingProviderIdentity', () {
    test('excludes OAuth before host matching', () {
      final identity = PricingProviderIdentity.resolve(
        _config(
          'https://api.anthropic.com/v1',
          oauthProvider: OAuthProvider.claude,
        ),
      );
      expect(identity.kind, PricingProviderKind.oauthExcluded);
      expect(identity.excludedReason, CostUnavailableReason.oauthSubscription);
      expect(identity.modelsDevProviderId, isNull);
    });

    test('excludes Vertex AI even on the Gemini host', () {
      final identity = PricingProviderIdentity.resolve(
        _config(
          'https://generativelanguage.googleapis.com/v1beta',
          vertexAI: true,
        ),
      );
      expect(identity.kind, PricingProviderKind.vertexExcluded);
      expect(identity.excludedReason, CostUnavailableReason.vertexAI);
    });

    test('rejects lookalike hosts and non-https URLs', () {
      expect(
        PricingProviderIdentity.resolve(
          _config('https://api.openai.com.evil/v1'),
        ).kind,
        PricingProviderKind.other,
      );
      expect(
        PricingProviderIdentity.resolve(
          _config('https://api.openai.com@evil.example/v1'),
        ).kind,
        PricingProviderKind.other,
      );
      expect(
        PricingProviderIdentity.resolve(_config('http://api.openai.com/v1'))
            .kind,
        PricingProviderKind.other,
      );
    });

    test('classifies exact official hosts', () {
      expect(
        PricingProviderIdentity.resolve(_config('https://api.x.ai/v1'))
            .modelsDevProviderId,
        'xai',
      );
      expect(
        PricingProviderIdentity.resolve(
          _config('https://api.tokenrouter.com/v1'),
        ).kind,
        PricingProviderKind.tokenRouter,
      );
      expect(
        PricingProviderIdentity.resolve(_config('https://api.anthropic.com/v1'))
            .modelsDevProviderId,
        'anthropic',
      );
    });
  });

  group('ProviderUsageParser', () {
    test('OpenRouter actual cost wins with normalized buckets', () {
      final parsed = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 1000,
          'completion_tokens': 200,
          'total_tokens': 1200,
          'prompt_tokens_details': <String, dynamic>{'cached_tokens': 300},
          'cost': 0.0041,
        },
        wire: UsageWire.openaiChat,
        config: _config('https://openrouter.ai/api/v1'),
        logicalModelId: 'gpt-mini',
        upstreamModelId: 'openai/gpt-4o-mini',
      );
      expect(parsed, isNotNull);
      expect(parsed!.promptTokens, 1000);
      expect(parsed.cachedTokens, 300);
      final usage = parsed.messageUsage!;
      expect(usage.costKind, CostKind.actual);
      expect(usage.costSource, CostSource.openrouterUsage);
      expect(usage.costUsd, 0.0041);
      expect(usage.inputTokens, 700);
      expect(usage.cacheReadTokens, 300);
      expect(usage.outputTokens, 200);
      expect(usage.priceModelId, 'openai/gpt-4o-mini');
    });

    test('OpenRouter BYOK keeps only the service fee', () {
      final parsed = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 100,
          'completion_tokens': 10,
          'cost': 0.001,
          'is_byok': true,
          'cost_details': <String, dynamic>{'upstream_inference_cost': 0.5},
        },
        wire: UsageWire.openaiChat,
        config: _config('https://openrouter.ai/api/v1'),
        logicalModelId: 'gpt',
        upstreamModelId: 'openai/gpt-4o-mini',
      );
      final usage = parsed!.messageUsage!;
      expect(usage.costKind, CostKind.byokFee);
      expect(usage.costUsd, 0.001);
      expect(usage.costSource, CostSource.openrouterUsage);
      expect(
        usage.costUnavailableReason,
        CostUnavailableReason.byokUpstreamSeparate,
      );
    });

    test('non-OpenRouter usage.cost is never trusted as USD', () {
      final parsed = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 100,
          'completion_tokens': 10,
          'cost': 0.5,
        },
        wire: UsageWire.openaiChat,
        config: _config('https://relay.example.com/v1'),
        logicalModelId: 'm',
        upstreamModelId: 'm',
      );
      final usage = parsed!.messageUsage!;
      expect(usage.costKind, CostKind.unknown);
      expect(usage.costUsd, isNull);
      expect(usage.costUnavailableReason, CostUnavailableReason.untrustedHost);
    });

    test('Anthropic message_start + message_delta merge cache buckets', () {
      final merged = ProviderUsageParser.mergeRawUsageSnapshots(
        <String, dynamic>{
          'input_tokens': 100,
          'cache_read_input_tokens': 50,
          'cache_creation_input_tokens': 20,
          'cache_creation': <String, dynamic>{
            'ephemeral_5m_input_tokens': 10,
            'ephemeral_1h_input_tokens': 10,
          },
          'output_tokens': 1,
        },
        <String, dynamic>{'output_tokens': 30},
      )!;
      final parsed = ProviderUsageParser.parseTokenUsage(
        rawUsage: merged,
        wire: UsageWire.anthropicMessages,
        config: _config('https://api.anthropic.com/v1'),
        logicalModelId: 'claude',
        upstreamModelId: 'claude-fable-5',
      );
      expect(parsed!.promptTokens, 170);
      expect(parsed.cachedTokens, 50);
      expect(parsed.completionTokens, 30);
      final usage = parsed.messageUsage!;
      expect(usage.inputTokens, 100);
      expect(usage.cacheReadTokens, 50);
      expect(usage.cacheWrite5mTokens, 10);
      expect(usage.cacheWrite1hTokens, 10);
      expect(usage.cacheWriteTokens, 0);
    });

    test('OpenAI Responses parses cache write and reasoning details', () {
      final parsed = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'input_tokens': 1000,
          'output_tokens': 200,
          'input_tokens_details': <String, dynamic>{
            'cached_tokens': 100,
            'cache_write_tokens': 50,
          },
          'output_tokens_details': <String, dynamic>{'reasoning_tokens': 30},
        },
        wire: UsageWire.openaiResponses,
        config: _config('https://relay.example.com/v1'),
        logicalModelId: 'm',
        upstreamModelId: 'm',
      );
      final usage = parsed!.messageUsage!;
      expect(usage.inputTokens, 850);
      expect(usage.cacheReadTokens, 100);
      expect(usage.cacheWriteTokens, 50);
      expect(usage.reasoningTokens, 30);
      expect(parsed.promptTokens, 1000);
    });

    test('Gemini parses cached prompt and thoughts tokens', () {
      final parsed = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'promptTokenCount': 100,
          'candidatesTokenCount': 20,
          'cachedContentTokenCount': 40,
          'thoughtsTokenCount': 5,
          'toolUsePromptTokenCount': 10,
          'totalTokenCount': 135,
        },
        wire: UsageWire.gemini,
        config: _config('https://generativelanguage.googleapis.com/v1beta'),
        logicalModelId: 'gemini',
        upstreamModelId: 'gemini-x',
      );
      expect(parsed!.promptTokens, 110);
      expect(parsed.cachedTokens, 40);
      expect(parsed.completionTokens, 25);
      expect(parsed.totalTokens, 135);
      expect(parsed.messageUsage!.inputTokens, 70);
      expect(parsed.messageUsage!.reasoningTokens, 5);
    });
  });

  group('CostResolver / CostEstimator', () {
    test('OpenRouter actual cost cannot be overridden', () {
      final parsed = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 1000,
          'completion_tokens': 100,
          'cost': 0.5,
        },
        wire: UsageWire.openaiChat,
        config: _config(
          'https://openrouter.ai/api/v1',
          modelOverrides: const <String, dynamic>{
            'm': <String, dynamic>{
              'pricing': <String, dynamic>{'input': 100, 'output': 100},
            },
          },
        ),
        logicalModelId: 'm',
        upstreamModelId: 'openai/gpt-4o-mini',
      );
      expect(parsed!.messageUsage!.costKind, CostKind.actual);
      expect(parsed.messageUsage!.costUsd, 0.5);
    });

    test('OpenRouter models catalog is used only when cost is absent', () {
      expect(
        PricingService.instance.debugSeedOpenRouterPayload(<String, dynamic>{
          'data': <dynamic>[
            <String, dynamic>{
              'id': 'openai/gpt-4o-mini',
              'pricing': <String, dynamic>{
                'prompt': '0.00000015',
                'completion': '0.0000006',
              },
            },
          ],
        }),
        isTrue,
      );
      final parsed = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 1000,
          'completion_tokens': 200,
        },
        wire: UsageWire.openaiChat,
        config: _config('https://openrouter.ai/api/v1'),
        logicalModelId: 'm',
        upstreamModelId: 'openai/gpt-4o-mini',
      );
      final usage = parsed!.messageUsage!;
      expect(usage.costKind, CostKind.providerEstimate);
      expect(usage.costSource, CostSource.openrouterModels);
      expect(usage.costUsd, closeTo(0.00027, 1e-12));
    });

    test('TokenRouter conversion and cache-write completeness matrix', () {
      expect(
        PricingService.instance.debugSeedTokenRouterPayload(<String, dynamic>{
          'group_ratio': <String, dynamic>{'default': 1},
          'data': <dynamic>[
            <String, dynamic>{
              'model_name': 'openai/gpt-6.1-sol',
              'model_ratio': 1,
              'completion_ratio': 5,
              'cache_ratio': 0.05,
              'create_cache_ratio': 1.25,
              'quota_type': 0,
              'model_price': 0,
            },
            <String, dynamic>{
              'model_name': 'no-cache-write',
              'model_ratio': 1,
              'completion_ratio': 5,
              'cache_ratio': 0.05,
              'create_cache_ratio': 0,
              'quota_type': 0,
              'model_price': 0,
            },
          ],
        }),
        isTrue,
      );
      final config = _config('https://api.tokenrouter.com/v1');

      final missingCacheWrite = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 1000,
          'prompt_tokens_details': <String, dynamic>{'cached_tokens': 100},
          'completion_tokens': 200,
        },
        wire: UsageWire.openaiChat,
        config: config,
        logicalModelId: 'm',
        upstreamModelId: 'openai/gpt-6.1-sol',
      )!.messageUsage!;
      expect(missingCacheWrite.costKind, CostKind.unknown);
      expect(
        missingCacheWrite.costUnavailableReason,
        CostUnavailableReason.incompleteUsage,
      );

      final complete = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 1000,
          'prompt_tokens_details': <String, dynamic>{
            'cached_tokens': 100,
            'cache_write_tokens': 50,
          },
          'completion_tokens': 200,
        },
        wire: UsageWire.openaiChat,
        config: config,
        logicalModelId: 'm',
        upstreamModelId: 'openai/gpt-6.1-sol',
      )!.messageUsage!;
      expect(complete.costKind, CostKind.providerEstimate);
      expect(complete.costSource, CostSource.tokenrouterPricing);
      expect(complete.costUsd, closeTo(0.003835, 1e-12));
      expect(complete.priceModelId, 'openai/gpt-6.1-sol');

      final noCacheWriteRate = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 1000,
          'prompt_tokens_details': <String, dynamic>{'cached_tokens': 100},
          'completion_tokens': 200,
        },
        wire: UsageWire.openaiChat,
        config: config,
        logicalModelId: 'm',
        upstreamModelId: 'no-cache-write',
      )!.messageUsage!;
      expect(noCacheWriteRate.costKind, CostKind.providerEstimate);
      expect(
        noCacheWriteRate.costUsd,
        closeTo((900 * 2 + 100 * 0.1 + 200 * 10) / 1000000, 1e-12),
      );

      final missingCacheReadDetails = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 1000,
          'completion_tokens': 200,
        },
        wire: UsageWire.openaiChat,
        config: config,
        logicalModelId: 'm',
        upstreamModelId: 'no-cache-write',
      )!.messageUsage!;
      expect(missingCacheReadDetails.costKind, CostKind.unknown);
      expect(
        missingCacheReadDetails.costUnavailableReason,
        CostUnavailableReason.incompleteUsage,
      );

      final inconsistent = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 100,
          'prompt_tokens_details': <String, dynamic>{'cached_tokens': 200},
          'completion_tokens': 10,
        },
        wire: UsageWire.openaiChat,
        config: config,
        logicalModelId: 'm',
        upstreamModelId: 'no-cache-write',
      )!.messageUsage!;
      expect(inconsistent.costKind, CostKind.unknown);
      expect(
        inconsistent.costUnavailableReason,
        CostUnavailableReason.incompleteUsage,
      );
    });

    test('custom override works on unknown hosts and partial fields', () {
      final parsed = ProviderUsageParser.parseTokenUsage(
        rawUsage: <String, dynamic>{
          'prompt_tokens': 1000,
          'prompt_tokens_details': <String, dynamic>{
            'cached_tokens': 100,
            'cache_write_tokens': 50,
          },
          'completion_tokens': 100,
        },
        wire: UsageWire.openaiChat,
        config: _config(
          'https://relay.example.com/v1',
          modelOverrides: const <String, dynamic>{
            'logical': <String, dynamic>{
              'pricing': <String, dynamic>{
                'input': 1,
                'output': 2,
                'cacheRead': 0.5,
                'cacheWrite': 0.25,
              },
            },
          },
        ),
        logicalModelId: 'logical',
        upstreamModelId: 'vendor/model',
      );
      final usage = parsed!.messageUsage!;
      expect(usage.costKind, CostKind.customEstimate);
      expect(usage.costSource, CostSource.customOverride);
      expect(usage.costUsd, closeTo(0.0011125, 1e-12));
    });

    test(
      'TokenRouter estimate can combine partial override with auto rates',
      () {
        expect(
          PricingService.instance.debugSeedTokenRouterPayload(<String, dynamic>{
            'data': <dynamic>[
              <String, dynamic>{
                'model_name': 'partial-model',
                'model_ratio': 1,
                'completion_ratio': 5,
                'cache_ratio': 0.05,
                'create_cache_ratio': 0,
                'quota_type': 0,
                'model_price': 0,
              },
            ],
          }),
          isTrue,
        );
        final usage = ProviderUsageParser.parseTokenUsage(
          rawUsage: <String, dynamic>{
            'prompt_tokens': 1000,
            'prompt_tokens_details': <String, dynamic>{'cached_tokens': 100},
            'completion_tokens': 200,
          },
          wire: UsageWire.openaiChat,
          config: _config(
            'https://api.tokenrouter.com/v1',
            modelOverrides: const <String, dynamic>{
              'logical': <String, dynamic>{
                'pricing': <String, dynamic>{'input': 1},
              },
            },
          ),
          logicalModelId: 'logical',
          upstreamModelId: 'partial-model',
        )!.messageUsage!;
        expect(usage.costKind, CostKind.customEstimate);
        expect(usage.costSource, CostSource.customOverride);
        expect(
          usage.costUsd,
          closeTo((900 * 1 + 100 * 0.1 + 200 * 10) / 1e6, 1e-12),
        );
      },
    );

    test('tiered auto pricing and per-bucket fixed override', () {
      final identity = PricingProviderIdentity.resolve(
        _config('https://api.openai.com/v1'),
      );
      final lookup = AutoPriceLookup(
        identity: identity,
        quote: const PriceQuote(
          source: CostSource.modelsDev,
          modelId: 'gpt',
          base: PriceRates(input: 2, output: 10, cacheRead: 0.1),
          tiers: <PriceTier>[
            PriceTier(
              size: 200000,
              rates: PriceRates(input: 4, output: 15, cacheRead: 0.2),
            ),
          ],
        ),
      );
      const lowBuckets = UsageBuckets(
        uncachedInput: 150000,
        output: 100,
        inputReported: true,
        outputReported: true,
        cacheReadReported: true,
      );
      final low = CostEstimator.estimateRound(
        buckets: lowBuckets,
        override: null,
        autoLookup: lookup,
        priceModelId: 'gpt',
      );
      expect(low.costKind, CostKind.referenceEstimate);
      expect(low.costUsd, closeTo((150000 * 2 + 100 * 10) / 1e6, 1e-12));

      const highBuckets = UsageBuckets(
        uncachedInput: 250000,
        output: 100,
        inputReported: true,
        outputReported: true,
        cacheReadReported: true,
      );
      final highOverride = CostEstimator.estimateRound(
        buckets: highBuckets,
        override: const ModelPricingOverride(input: 1),
        autoLookup: lookup,
        priceModelId: 'gpt',
      );
      expect(highOverride.costKind, CostKind.customEstimate);
      expect(highOverride.costSource, CostSource.customOverride);
      expect(
        highOverride.costUsd,
        closeTo((250000 * 1 + 100 * 15) / 1e6, 1e-12),
      );
    });
  });
}
