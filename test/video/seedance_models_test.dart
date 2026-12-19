import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/providers/settings_provider.dart';
import 'package:OmniChat/core/services/video/seedance_models.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/core/services/video/video_model_registry.dart';

ProviderConfig _cfg({
  required String baseUrl,
  bool enabled = true,
  List<String> models = const <String>[],
  Map<String, dynamic> overrides = const <String, dynamic>{},
}) {
  return ProviderConfig(
    id: 'p1',
    enabled: enabled,
    name: 'P1',
    apiKey: 'k',
    baseUrl: baseUrl,
    providerType: ProviderKind.openai,
    models: models,
    modelOverrides: overrides,
  );
}

void main() {
  group('SeedanceModels.familyFromText', () {
    test('recognizes documented Seedance ids', () {
      expect(
        SeedanceModels.familyFromText('doubao-seedance-2-5-260628'),
        'seedance-2-5-260628',
      );
      expect(SeedanceModels.familyFromText('seedance-2-5'), 'seedance-2-5');
      expect(SeedanceModels.familyFromText('seedance-2.5'), 'seedance-2.5');
      expect(
        SeedanceModels.familyFromText('seedance-2-5-flash'),
        'seedance-2-5-flash',
      );
      expect(SeedanceModels.familyFromText('seedance-2-0'), 'seedance-2-0');
      expect(
        SeedanceModels.familyFromText('seedance-1-5-pro'),
        'seedance-1-5-pro',
      );
      expect(
        SeedanceModels.familyFromText('seedance-1-0-pro-fast'),
        'seedance-1-0-pro-fast',
      );
      expect(
        SeedanceModels.familyFromText('seedance-2-0-t2v'),
        'seedance-2-0-t2v',
      );
      expect(
        SeedanceModels.familyFromText('seedance-2-5-i2v'),
        'seedance-2-5-i2v',
      );
      expect(SeedanceModels.familyFromText('lite-i2v'), isNull);
      expect(SeedanceModels.familyFromText('seedream-4-0'), isNull);
      expect(SeedanceModels.familyFromText('gpt-4o'), isNull);
    });

    test('resolves display name candidates', () {
      expect(
        SeedanceModels.familyFromCandidates(<String?>[
          '',
          null,
          'Seedance 2.5',
        ]),
        'seedance-2.5',
      );
    });
  });

  group('SeedanceModels.capabilitiesForFamily', () {
    test(
      '2.5 supports automatic duration, adaptive ratio and up to 30 refs',
      () {
        final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5');
        expect(caps.durations, contains(-1));
        expect(caps.durations, contains(30));
        expect(caps.resolutions, contains('1080p'));
        expect(caps.maxReferenceImages, 30);
        expect(caps.supportsFirstFrame, isTrue);
        expect(caps.supportsLastFrame, isTrue);
        expect(caps.framesUseAutomaticRatio, isTrue);
      },
    );

    test('2.5 flash is limited', () {
      final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5-flash');
      expect(caps.maxReferenceImages, 10);
      expect(caps.resolutions.contains('1080p'), isFalse);
    });

    test('t2v-only model rejects images and requires no first frame', () {
      final caps = SeedanceModels.capabilitiesForFamily('seedance-2-0-t2v');
      expect(caps.supportsAnyImage, isFalse);
      expect(caps.requiresFirstFrame, isFalse);
      expect(caps.maxReferenceImages, 0);
    });

    test('i2v model requires first frame and allows no references', () {
      final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5-i2v');
      expect(caps.requiresFirstFrame, isTrue);
      expect(caps.supportsTextToVideo, isFalse);
      expect(caps.maxReferenceImages, 0);
    });
  });

  group('VideoModelRegistry', () {
    test('Ark host Seedance model is a video model', () {
      final cfg = _cfg(
        baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
        models: const <String>['doubao-seedance-2-5-260628'],
      );
      expect(
        VideoModelRegistry.isVideoOutputModel(
          cfg,
          'doubao-seedance-2-5-260628',
        ),
        isTrue,
      );
      expect(
        VideoModelRegistry.capabilitiesFor(cfg, 'doubao-seedance-2-5-260628'),
        isNotNull,
      );
    });

    test('relay model needs explicit Ark protocol override', () {
      const model = 'seedance-2-5';
      final cfg = _cfg(
        baseUrl: 'https://relay.example.com/v1',
        models: const <String>[model],
      );
      expect(VideoModelRegistry.isVideoOutputModel(cfg, model), isFalse);
      expect(VideoModelRegistry.shouldShowRelayHint(cfg, model), isTrue);

      final optIn = _cfg(
        baseUrl: 'https://relay.example.com/v1',
        models: const <String>[model],
        overrides: const <String, dynamic>{
          model: <String, dynamic>{
            kVideoProtocolOverrideKey: kVideoProtocolArk,
          },
        },
      );
      expect(VideoModelRegistry.isVideoOutputModel(optIn, model), isTrue);
      expect(VideoModelRegistry.shouldShowRelayHint(optIn, model), isFalse);

      final auto = _cfg(
        baseUrl: 'https://relay.example.com/v1',
        models: const <String>[model],
        overrides: const <String, dynamic>{
          model: <String, dynamic>{kVideoProtocolOverrideKey: 'auto'},
        },
      );
      expect(VideoModelRegistry.isVideoOutputModel(auto, model), isFalse);
    });

    test('disabled provider or model is not a video model', () {
      final disabledProvider = _cfg(
        baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
        enabled: false,
        models: const <String>['seedance-2-5'],
      );
      expect(
        VideoModelRegistry.isVideoOutputModel(disabledProvider, 'seedance-2-5'),
        isFalse,
      );
      final disabledModel = ProviderConfig(
        id: 'p1',
        enabled: true,
        name: 'P1',
        apiKey: 'k',
        baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
        providerType: ProviderKind.openai,
        models: const <String>['seedance-2-5'],
        disabledModels: const <String>{'seedance-2-5'},
      );
      expect(
        VideoModelRegistry.isVideoOutputModel(disabledModel, 'seedance-2-5'),
        isFalse,
      );
    });

    test('precomputed key set includes only video models', () {
      final ark = _cfg(
        baseUrl: 'https://ark.cn-beijing.volces.com/api/v3',
        models: const <String>['seedance-2-5', 'gpt-4o'],
      );
      final relay = _cfg(
        baseUrl: 'https://relay.example.com/v1',
        models: const <String>['seedance-2-5'],
      );
      final keys = VideoModelRegistry.videoOutputModelKeys(<ProviderConfig>[
        ark,
        relay,
      ]);
      expect(keys, contains(VideoModelRegistry.modelKey('p1', 'seedance-2-5')));
      expect(
        keys,
        isNot(contains(VideoModelRegistry.modelKey('p1', 'gpt-4o'))),
      );
    });
  });
}
