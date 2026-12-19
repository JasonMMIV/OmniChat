// Native-input policy matrix (multimodal plan §2.1/§2.2/§5-6/§7 F10).
//
// The resolver is exercised through its config-only entry point, so these are
// plain Dart tests with no provider/settings plumbing.

import 'package:OmniChat/core/models/provider_oauth.dart';
import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/api/native_input_parts.dart';
import 'package:OmniChat/core/services/api/native_input_policy.dart';
import 'package:OmniChat/core/services/api/responses_media_support.dart';
import 'package:flutter_test/flutter_test.dart';

ProviderConfig _config({
  required String id,
  required String baseUrl,
  ProviderKind type = ProviderKind.openai,
  bool useResponses = false,
  bool vertex = false,
  Map<String, dynamic>? override,
}) => ProviderConfig(
  id: id,
  enabled: true,
  name: id,
  apiKey: 'test-key',
  baseUrl: baseUrl,
  providerType: type,
  useResponseApi: useResponses,
  vertexAI: vertex,
  models: const ['m'],
  modelOverrides: <String, dynamic>{
    'm':
        override ??
        const <String, dynamic>{
          'input': ['text', 'audio', 'pdf'],
          'output': ['text'],
          'inputV': 2,
        },
  },
);

void main() {
  test('Claude official enables PDF but never audio', () {
    final policy = resolveNativeInputPolicyForConfig(
      _config(
        id: 'claude',
        baseUrl: 'https://api.anthropic.com/v1',
        type: ProviderKind.claude,
      ),
      'm',
    );
    expect(policy.protocol, NativeInputProtocol.claude);
    expect(policy.nativePdf, isTrue);
    expect(policy.nativeAudio, isFalse);
  });

  test('Claude relay defaults to text extraction', () {
    final policy = resolveNativeInputPolicyForConfig(
      _config(
        id: 'claude-relay',
        baseUrl: 'https://relay.example/v1',
        type: ProviderKind.claude,
      ),
      'm',
    );
    expect(policy.nativePdf, isFalse);
  });

  test('OpenAI official enables PDF and audio', () {
    final policy = resolveNativeInputPolicyForConfig(
      _config(id: 'openai', baseUrl: 'https://api.openai.com/v1'),
      'm',
    );
    expect(policy.protocol, NativeInputProtocol.openAiChat);
    expect(policy.nativePdf, isTrue);
    expect(policy.nativeAudio, isTrue);
  });

  test('aggregator defaults off; per-model override can force on', () {
    final base = resolveNativeInputPolicyForConfig(
      _config(id: 'agg', baseUrl: 'https://aggregator.example/v1'),
      'm',
    );
    expect(base.nativePdf, isFalse);
    expect(base.nativeAudio, isFalse);

    final forced = resolveNativeInputPolicyForConfig(
      _config(
        id: 'agg',
        baseUrl: 'https://aggregator.example/v1',
        override: const <String, dynamic>{
          'input': ['text', 'audio', 'pdf'],
          'inputV': 2,
          'nativePdf': true,
          'nativeAudio': true,
        },
      ),
      'm',
    );
    expect(forced.nativePdf, isTrue);
    expect(forced.nativeAudio, isTrue);
  });

  test('explicit false overrides the official host default', () {
    final policy = resolveNativeInputPolicyForConfig(
      _config(
        id: 'openai',
        baseUrl: 'https://api.openai.com/v1',
        override: const <String, dynamic>{
          'input': ['text', 'audio', 'pdf'],
          'inputV': 2,
          'nativePdf': false,
          'nativeAudio': false,
        },
      ),
      'm',
    );
    expect(policy.nativePdf, isFalse);
    expect(policy.nativeAudio, isFalse);
  });

  test('Responses never advertises native audio', () {
    final policy = resolveNativeInputPolicyForConfig(
      _config(
        id: 'openai',
        baseUrl: 'https://api.openai.com/v1',
        useResponses: true,
      ),
      'm',
    );
    expect(policy.protocol, NativeInputProtocol.responses);
    expect(policy.nativePdf, isTrue);
    expect(policy.nativeAudio, isFalse);
  });

  test('Gemini official and Vertex enable PDF and audio', () {
    final official = resolveNativeInputPolicyForConfig(
      _config(
        id: 'google',
        baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
        type: ProviderKind.google,
      ),
      'm',
    );
    expect(official.protocol, NativeInputProtocol.gemini);
    expect(official.nativePdf, isTrue);
    expect(official.nativeAudio, isTrue);

    final vertex = resolveNativeInputPolicyForConfig(
      _config(
        id: 'vertex',
        baseUrl: 'https://aiplatform.googleapis.com/v1',
        type: ProviderKind.google,
        vertex: true,
      ),
      'm',
    );
    expect(vertex.nativePdf, isTrue);
    expect(vertex.nativeAudio, isTrue);
  });

  test('capability is required even on an official host', () {
    final policy = resolveNativeInputPolicyForConfig(
      _config(
        id: 'openai',
        baseUrl: 'https://api.openai.com/v1',
        override: const <String, dynamic>{
          'input': ['text'],
          'inputV': 2,
        },
      ),
      'm',
    );
    expect(policy.nativePdf, isFalse);
    expect(policy.nativeAudio, isFalse);
  });

  test('AI Team disables native inputs only when it actually fans out', () {
    expect(
      nativeInputsEnabledForAiTeam(aiTeamEnabled: true, hasProposers: true),
      isFalse,
    );
    expect(
      nativeInputsEnabledForAiTeam(aiTeamEnabled: true, hasProposers: false),
      isTrue,
    );
    expect(
      nativeInputsEnabledForAiTeam(aiTeamEnabled: false, hasProposers: true),
      isTrue,
    );
  });

  group('native video / Responses Astra policy', () {
    const astra = 'gpt-6.3-astra';

    ProviderConfig astraConfig({
      String id = 'openai',
      String baseUrl = 'https://api.openai.com/v1',
      String modelId = astra,
      Map<String, dynamic>? override,
      bool useResponses = true,
    }) => ProviderConfig(
      id: id,
      enabled: true,
      name: id,
      apiKey: 'test-key',
      baseUrl: baseUrl,
      providerType: ProviderKind.openai,
      useResponseApi: useResponses,
      models: <String>[modelId],
      modelOverrides: <String, dynamic>{
        modelId:
            override ??
            const <String, dynamic>{
              'input': ['text', 'audio', 'video', 'pdf'],
              'output': ['text'],
              'inputV': 2,
            },
      },
    );

    test('Responses Astra + official API key enables audio and video', () {
      final policy = resolveNativeInputPolicyForConfig(astraConfig(), astra);
      expect(policy.protocol, NativeInputProtocol.responses);
      expect(policy.nativeAudio, isTrue);
      expect(policy.nativeVideo, isTrue);
      expect(policy.nativePdf, isTrue);
      expect(policy.responsesMedia, ResponsesMediaSupport.audioAndVideo);
    });

    test('Responses Astra + ChatGPT OAuth enables audio only', () {
      final cfg = ProviderConfig.oauthAccount(
        id: 'ChatGPT',
        name: 'ChatGPT',
        provider: OAuthProvider.chatgpt,
        credentials: const <String, dynamic>{},
        models: const <String>[astra],
        modelOverrides: const <String, dynamic>{
          astra: <String, dynamic>{
            'input': ['text', 'audio', 'video', 'pdf'],
            'output': ['text'],
            'inputV': 2,
          },
        },
      );
      final policy = resolveNativeInputPolicyForConfig(cfg, astra);
      expect(policy.protocol, NativeInputProtocol.responses);
      expect(policy.nativeAudio, isTrue);
      expect(policy.nativeVideo, isFalse);
      expect(policy.responsesMedia, ResponsesMediaSupport.audio);
    });

    test('Responses Astra relay and non-Astra Responses get no media', () {
      final relay = resolveNativeInputPolicyForConfig(
        astraConfig(baseUrl: 'https://relay.example/v1'),
        astra,
      );
      expect(relay.nativeAudio, isFalse);
      expect(relay.nativeVideo, isFalse);
      expect(relay.responsesMedia, ResponsesMediaSupport.none);

      final otherModel = resolveNativeInputPolicyForConfig(
        astraConfig(modelId: 'gpt-5.2'),
        'gpt-5.2',
      );
      expect(otherModel.nativeAudio, isFalse);
      expect(otherModel.nativeVideo, isFalse);
      expect(otherModel.nativePdf, isTrue);
    });

    test('apiModelId override resolves Astra media support', () {
      final policy = resolveNativeInputPolicyForConfig(
        astraConfig(
          modelId: 'my-astra',
          override: const <String, dynamic>{
            'apiModelId': astra,
            'input': ['text', 'audio', 'video', 'pdf'],
            'output': ['text'],
            'inputV': 2,
          },
        ),
        'my-astra',
      );
      expect(policy.nativeAudio, isTrue);
      expect(policy.nativeVideo, isTrue);
      expect(policy.responsesMedia, ResponsesMediaSupport.audioAndVideo);
    });

    test('forced nativeVideo true cannot bypass missing capability', () {
      final relay = resolveNativeInputPolicyForConfig(
        astraConfig(
          baseUrl: 'https://relay.example/v1',
          override: const <String, dynamic>{
            'input': ['text', 'audio', 'video', 'pdf'],
            'inputV': 2,
            'nativeVideo': true,
            'nativeAudio': true,
          },
        ),
        astra,
      );
      expect(relay.nativeVideo, isFalse);
      expect(relay.nativeAudio, isFalse);
    });

    test('forced nativeVideo false disables official video', () {
      final policy = resolveNativeInputPolicyForConfig(
        astraConfig(
          override: const <String, dynamic>{
            'input': ['text', 'audio', 'video', 'pdf'],
            'inputV': 2,
            'nativeVideo': false,
          },
        ),
        astra,
      );
      expect(policy.nativeVideo, isFalse);
      expect(policy.nativeAudio, isTrue);
    });

    test('Gemini official/Vertex enable video; relay off unless forced', () {
      Map<String, dynamic> videoOverride([bool? nativeVideo]) =>
          <String, dynamic>{
            'input': ['text', 'audio', 'video', 'pdf'],
            'inputV': 2,
            if (nativeVideo != null) 'nativeVideo': nativeVideo,
          };
      final official = resolveNativeInputPolicyForConfig(
        _config(
          id: 'google',
          baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
          type: ProviderKind.google,
          override: videoOverride(),
        ),
        'm',
      );
      expect(official.nativeVideo, isTrue);
      final vertex = resolveNativeInputPolicyForConfig(
        _config(
          id: 'vertex',
          baseUrl: 'https://aiplatform.googleapis.com/v1',
          type: ProviderKind.google,
          vertex: true,
          override: videoOverride(),
        ),
        'm',
      );
      expect(vertex.nativeVideo, isTrue);
      final relay = resolveNativeInputPolicyForConfig(
        _config(
          id: 'gemini-relay',
          baseUrl: 'https://relay.example/v1',
          type: ProviderKind.google,
          override: videoOverride(),
        ),
        'm',
      );
      expect(relay.nativeVideo, isFalse);
      final forced = resolveNativeInputPolicyForConfig(
        _config(
          id: 'gemini-relay',
          baseUrl: 'https://relay.example/v1',
          type: ProviderKind.google,
          override: videoOverride(true),
        ),
        'm',
      );
      expect(forced.nativeVideo, isTrue);
      final noCapability = resolveNativeInputPolicyForConfig(
        _config(
          id: 'google',
          baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
          type: ProviderKind.google,
          override: const <String, dynamic>{
            'input': ['text', 'audio', 'pdf'],
            'inputV': 2,
            'nativeVideo': true,
          },
        ),
        'm',
      );
      expect(noCapability.nativeVideo, isFalse);
    });

    test('Claude never gets audio or video even with forced overrides', () {
      final policy = resolveNativeInputPolicyForConfig(
        _config(
          id: 'claude',
          baseUrl: 'https://api.anthropic.com/v1',
          type: ProviderKind.claude,
          override: const <String, dynamic>{
            'input': ['text', 'audio', 'video', 'pdf'],
            'inputV': 2,
            'nativeAudio': true,
            'nativeVideo': true,
          },
        ),
        'm',
      );
      expect(policy.nativeAudio, isFalse);
      expect(policy.nativeVideo, isFalse);
      expect(policy.nativePdf, isTrue);
    });

    test('OpenAI chat: official host has no video; relay enables it', () {
      const override = <String, dynamic>{
        'input': ['text', 'audio', 'video', 'pdf'],
        'inputV': 2,
      };
      final official = resolveNativeInputPolicyForConfig(
        _config(
          id: 'openai',
          baseUrl: 'https://api.openai.com/v1',
          override: override,
        ),
        'm',
      );
      expect(official.protocol, NativeInputProtocol.openAiChat);
      expect(official.nativeVideo, isFalse);
      expect(official.nativeAudio, isTrue);
      final forcedOfficial = resolveNativeInputPolicyForConfig(
        _config(
          id: 'openai',
          baseUrl: 'https://api.openai.com/v1',
          override: const <String, dynamic>{
            'input': ['text', 'audio', 'video', 'pdf'],
            'inputV': 2,
            'nativeVideo': true,
          },
        ),
        'm',
      );
      expect(forcedOfficial.nativeVideo, isFalse);

      final relay = resolveNativeInputPolicyForConfig(
        _config(
          id: 'relay',
          baseUrl: 'https://relay.example/v1',
          override: override,
        ),
        'm',
      );
      expect(relay.nativeVideo, isTrue);
    });

    test('model-aware defaults for the model detail sheet', () {
      expect(nativeAudioDefaultForConfig(astraConfig(), astra), isTrue);
      expect(nativeVideoDefaultForConfig(astraConfig(), astra), isTrue);
      expect(
        nativeVideoDefaultForConfig(
          astraConfig(baseUrl: 'https://relay.example/v1'),
          astra,
        ),
        isFalse,
      );
      expect(
        nativeVideoDefaultForConfig(
          _config(
            id: 'google',
            baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
            type: ProviderKind.google,
          ),
          'm',
        ),
        isTrue,
      );
      expect(
        nativeVideoDefaultForConfig(
          _config(
            id: 'claude',
            baseUrl: 'https://api.anthropic.com/v1',
            type: ProviderKind.claude,
          ),
          'm',
        ),
        isFalse,
      );
    });

    test('model detail toggle visibility matches transport possibility', () {
      expect(nativeVideoPossibleForConfig(astraConfig(), astra), isTrue);
      expect(
        nativeVideoPossibleForConfig(
          astraConfig(baseUrl: 'https://relay.example/v1'),
          astra,
        ),
        isFalse,
      );
      expect(
        nativeVideoPossibleForConfig(
          astraConfig(modelId: 'gpt-5.2'),
          'gpt-5.2',
        ),
        isFalse,
      );
      final oauth = ProviderConfig(
        id: 'ChatGPT',
        enabled: true,
        name: 'ChatGPT',
        apiKey: '',
        baseUrl: OAuthProvider.chatgpt.defaultBaseUrl,
        providerType: ProviderKind.openai,
        useResponseApi: true,
        oauthProvider: OAuthProvider.chatgpt,
        oauthCredentials: const <String, dynamic>{},
        models: const [astra],
      );
      expect(nativeVideoPossibleForConfig(oauth, astra), isFalse);
      expect(
        nativeVideoPossibleForConfig(
          _config(
            id: 'google',
            baseUrl: 'https://generativelanguage.googleapis.com/v1beta',
            type: ProviderKind.google,
          ),
          'm',
        ),
        isTrue,
      );
      expect(
        nativeVideoPossibleForConfig(
          _config(
            id: 'gemini-relay',
            baseUrl: 'https://relay.example/v1',
            type: ProviderKind.google,
          ),
          'm',
        ),
        isTrue,
      );
      expect(
        nativeVideoPossibleForConfig(
          _config(id: 'openai-chat', baseUrl: 'https://api.openai.com/v1'),
          'm',
        ),
        isFalse,
      );
      expect(
        nativeVideoPossibleForConfig(
          _config(id: 'openai-relay', baseUrl: 'https://relay.example/v1'),
          'm',
        ),
        isTrue,
      );
      expect(
        nativeVideoPossibleForConfig(
          _config(
            id: 'claude',
            baseUrl: 'https://api.anthropic.com/v1',
            type: ProviderKind.claude,
          ),
          'm',
        ),
        isFalse,
      );
    });
  });
}
