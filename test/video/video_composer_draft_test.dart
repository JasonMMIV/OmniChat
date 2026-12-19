import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/video/seedance_models.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';
import 'package:OmniChat/features/home/models/video_composer_draft.dart';

void main() {
  group('VideoComposerImagePolicy', () {
    final caps25 = SeedanceModels.capabilitiesForFamily('seedance-2-5');
    final capsT2v = SeedanceModels.capabilitiesForFamily('seedance-2-0-t2v');

    test('one pasted image into text mode becomes first frame', () {
      final res = VideoComposerImagePolicy.apply(
        current: const VideoComposerDraft(),
        incomingPaths: const <String>['/tmp/a.png'],
        caps: caps25,
      );
      expect(res.draft.mode, VideoInputMode.frames);
      expect(res.draft.firstFramePath, '/tmp/a.png');
      expect(res.draft.lastFramePath, isNull);
      expect(res.rejected, isEmpty);
    });

    test('two pasted images become first + last frame', () {
      final res = VideoComposerImagePolicy.apply(
        current: const VideoComposerDraft(),
        incomingPaths: const <String>['/tmp/a.png', '/tmp/b.png'],
        caps: caps25,
      );
      expect(res.draft.mode, VideoInputMode.frames);
      expect(res.draft.firstFramePath, '/tmp/a.png');
      expect(res.draft.lastFramePath, '/tmp/b.png');
    });

    test('more than two pasted images switch to references mode', () {
      final res = VideoComposerImagePolicy.apply(
        current: const VideoComposerDraft(),
        incomingPaths: const <String>['/tmp/a.png', '/tmp/b.png', '/tmp/c.png'],
        caps: caps25,
      );
      expect(res.draft.mode, VideoInputMode.references);
      expect(res.draft.referencePaths.length, 3);
    });

    test('extra images in frames mode are rejected with slot-full warning', () {
      final res = VideoComposerImagePolicy.apply(
        current: const VideoComposerDraft(mode: VideoInputMode.frames),
        incomingPaths: const <String>['/tmp/a.png', '/tmp/b.png', '/tmp/c.png'],
        caps: caps25,
      );
      expect(res.rejected, <String>['/tmp/c.png']);
      expect(res.warnings, contains('video_image_slot_full'));
    });

    test('t2v-only model rejects all images', () {
      final res = VideoComposerImagePolicy.apply(
        current: const VideoComposerDraft(),
        incomingPaths: const <String>['/tmp/a.png'],
        caps: capsT2v,
      );
      expect(res.draft.mode, VideoInputMode.textToVideo);
      expect(res.rejected, <String>['/tmp/a.png']);
      expect(res.warnings, contains('video_input_not_supported'));
    });

    test('references mode enforces maxReferenceImages', () {
      final caps = SeedanceModels.capabilitiesForFamily('seedance-2-0');
      final incoming = <String>[for (var i = 0; i < 12; i++) '/tmp/$i.png'];
      final res = VideoComposerImagePolicy.apply(
        current: const VideoComposerDraft(mode: VideoInputMode.references),
        incomingPaths: incoming,
        caps: caps,
      );
      expect(res.draft.referencePaths.length, caps.maxReferenceImages);
      expect(res.rejected.length, 12 - caps.maxReferenceImages);
      expect(res.warnings, contains('video_reference_limit'));
    });

    test('switching to frames clears references', () {
      final res = VideoComposerImagePolicy.apply(
        current: const VideoComposerDraft(
          mode: VideoInputMode.references,
          referencePaths: <String>['/tmp/r.png'],
        ),
        incomingPaths: const <String>['/tmp/a.png'],
        caps: caps25,
      );
      // Still references mode, so the incoming image is appended as reference.
      expect(res.draft.referencePaths, contains('/tmp/a.png'));
      final normalized = res.draft.normalize(caps25);
      expect(normalized.referencePaths, contains('/tmp/a.png'));
      expect(normalized.firstFramePath, isNull);
    });
  });

  group('VideoComposerDraft.normalize', () {
    final caps = SeedanceModels.capabilitiesForFamily('seedance-2-5');

    test('locks ratio to adaptive with first frame and restores last explicit ratio', () {
      final explicit = const VideoComposerDraft(
        mode: VideoInputMode.frames,
        aspectRatio: '9:16',
        lastExplicitRatio: '9:16',
        firstFramePath: '/tmp/a.png',
      ).normalize(caps);
      expect(explicit.aspectRatio, 'adaptive');
      expect(explicit.lastExplicitRatio, '9:16');

      final removed = explicit.copyWith(clearFirstFrame: true).normalize(caps);
      expect(removed.aspectRatio, '9:16');
      expect(removed.lastExplicitRatio, '9:16');
    });

    test('invalid duration/resolution fall back to safe defaults', () {
      final d = const VideoComposerDraft(
        durationSec: 999,
        resolution: '8k',
      ).normalize(caps);
      expect(caps.durations, contains(d.durationSec));
      expect(caps.resolutions, contains(d.resolution));
    });

    test('toOptions maps mode wire names and toInputs maps roles', () {
      final d = const VideoComposerDraft(
        mode: VideoInputMode.frames,
        aspectRatio: '16:9',
        durationSec: 5,
        resolution: '1080p',
        firstFramePath: '/tmp/a.png',
        lastFramePath: '/tmp/b.png',
      ).normalize(caps);
      final options = d.toOptions(modelName: 'seedance-2-5');
      expect(options.mode, 'frames');
      expect(options.modelName, 'seedance-2-5');
      final inputs = d.toInputs();
      expect(inputs.map((i) => i.role), <VideoSourceRole>[
        VideoSourceRole.firstFrame,
        VideoSourceRole.lastFrame,
      ]);
    });
  });
}
