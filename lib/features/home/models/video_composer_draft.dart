// Per-conversation / per-model composer state for video-output models.
// Drafts live only in memory (never written to global settings).

import '../../../core/services/video/video_model_capabilities.dart';

class VideoComposerDraft {
  const VideoComposerDraft({
    this.mode = VideoInputMode.textToVideo,
    this.aspectRatio,
    this.durationSec,
    this.resolution,
    this.firstFramePath,
    this.lastFramePath,
    this.referencePaths = const <String>[],
    this.lastExplicitRatio,
  });

  final VideoInputMode mode;
  final String? aspectRatio;
  final int? durationSec;
  final String? resolution;
  final String? firstFramePath;
  final String? lastFramePath;
  final List<String> referencePaths;
  final String? lastExplicitRatio;

  VideoComposerDraft copyWith({
    VideoInputMode? mode,
    String? aspectRatio,
    int? durationSec,
    String? resolution,
    String? firstFramePath,
    bool clearFirstFrame = false,
    String? lastFramePath,
    bool clearLastFrame = false,
    List<String>? referencePaths,
    String? lastExplicitRatio,
  }) => VideoComposerDraft(
    mode: mode ?? this.mode,
    aspectRatio: aspectRatio ?? this.aspectRatio,
    durationSec: durationSec ?? this.durationSec,
    resolution: resolution ?? this.resolution,
    firstFramePath: clearFirstFrame
        ? null
        : (firstFramePath ?? this.firstFramePath),
    lastFramePath: clearLastFrame
        ? null
        : (lastFramePath ?? this.lastFramePath),
    referencePaths: referencePaths ?? this.referencePaths,
    lastExplicitRatio: lastExplicitRatio ?? this.lastExplicitRatio,
  );

  /// Normalizes every field against [caps]; invalid values fall back to safe
  /// defaults instead of carrying over to a newly selected model.
  VideoComposerDraft normalize(VideoModelCapabilities caps) {
    final supportsText = caps.supportsTextToVideo || !caps.supportsAnyImage;
    final supportsFrames = caps.supportsFrames;
    final supportsRefs = caps.maxReferenceImages > 0;
    var m = mode;
    if (m == VideoInputMode.textToVideo && !supportsText) {
      m = supportsFrames
          ? VideoInputMode.frames
          : (supportsRefs
                ? VideoInputMode.references
                : VideoInputMode.textToVideo);
    } else if (m == VideoInputMode.frames && !supportsFrames) {
      m = supportsRefs ? VideoInputMode.references : VideoInputMode.textToVideo;
    } else if (m == VideoInputMode.references && !supportsRefs) {
      m = supportsFrames ? VideoInputMode.frames : VideoInputMode.textToVideo;
    }

    String? first = firstFramePath;
    String? last = lastFramePath;
    var refs = List<String>.of(referencePaths);
    if (m == VideoInputMode.textToVideo) {
      first = null;
      last = null;
      refs = <String>[];
    } else if (m == VideoInputMode.frames) {
      refs = <String>[];
      if (!caps.supportsFirstFrame) first = null;
      if (!caps.supportsLastFrame) last = null;
    } else {
      first = null;
      last = null;
      if (!caps.supportsFirstFrame &&
          !caps.supportsLastFrame &&
          !supportsRefs) {
        refs = <String>[];
      }
      if (refs.length > caps.maxReferenceImages) {
        refs = refs.sublist(0, caps.maxReferenceImages);
      }
    }

    final lockedAuto =
        caps.framesUseAutomaticRatio &&
        m == VideoInputMode.frames &&
        first != null;
    String? explicit = lastExplicitRatio;
    if (explicit != null && !caps.isValidRatio(explicit)) explicit = null;
    String? ratio;
    if (lockedAuto) {
      ratio = 'adaptive';
    } else {
      final candidate =
          (aspectRatio == null ||
              aspectRatio == 'adaptive' ||
              aspectRatio == 'auto')
          ? explicit
          : aspectRatio;
      ratio = candidate != null && caps.isValidRatio(candidate)
          ? candidate
          : explicit ?? caps.defaultAspectRatio();
      explicit = ratio;
    }
    final duration = durationSec != null && caps.isValidDuration(durationSec)
        ? durationSec
        : caps.defaultDuration();
    final res = resolution != null && caps.isValidResolution(resolution)
        ? resolution
        : caps.defaultResolution();
    return VideoComposerDraft(
      mode: m,
      aspectRatio: ratio,
      durationSec: duration,
      resolution: res,
      firstFramePath: first,
      lastFramePath: last,
      referencePaths: refs,
      lastExplicitRatio: explicit,
    );
  }

  VideoGenerationOptions toOptions({String? modelName}) {
    final inputs = toInputs();
    final modeWire = switch (mode) {
      VideoInputMode.textToVideo => 'text',
      VideoInputMode.frames => 'frames',
      VideoInputMode.references => 'references',
    };
    return VideoGenerationOptions(
      aspectRatio: aspectRatio,
      durationSec: durationSec,
      resolution: resolution,
      mode: modeWire,
      modelName: modelName,
    ).copyWith();
  }

  List<VideoGenerationInput> toInputs() {
    final out = <VideoGenerationInput>[];
    if (mode == VideoInputMode.frames) {
      if (firstFramePath != null && firstFramePath!.isNotEmpty) {
        out.add(
          VideoGenerationInput(
            role: VideoSourceRole.firstFrame,
            path: firstFramePath!,
          ),
        );
      }
      if (lastFramePath != null && lastFramePath!.isNotEmpty) {
        out.add(
          VideoGenerationInput(
            role: VideoSourceRole.lastFrame,
            path: lastFramePath!,
          ),
        );
      }
    } else if (mode == VideoInputMode.references) {
      for (final path in referencePaths) {
        out.add(
          VideoGenerationInput(
            role: VideoSourceRole.referenceImage,
            path: path,
          ),
        );
      }
    }
    return out;
  }

  List<String> get rolePaths => <String>[
    if (mode == VideoInputMode.frames && firstFramePath != null)
      firstFramePath!,
    if (mode == VideoInputMode.frames && lastFramePath != null) lastFramePath!,
    if (mode == VideoInputMode.references) ...referencePaths,
  ];
}

class VideoComposerImagePolicyResult {
  const VideoComposerImagePolicyResult({
    required this.draft,
    this.warnings = const <String>[],
    this.rejected = const <String>[],
  });

  final VideoComposerDraft draft;
  final List<String> warnings;
  final List<String> rejected;
}

/// Pure function shared by paste / drop / picker / share entry points.
class VideoComposerImagePolicy {
  static VideoComposerImagePolicyResult apply({
    required VideoComposerDraft current,
    required List<String> incomingPaths,
    required VideoModelCapabilities caps,
    bool replace = false,
  }) {
    var draft = current.normalize(caps);
    final incoming = incomingPaths
        .where((p) => p.trim().isNotEmpty)
        .toList(growable: false);
    if (incoming.isEmpty) {
      return VideoComposerImagePolicyResult(draft: draft);
    }
    if (!caps.supportsAnyImage) {
      return VideoComposerImagePolicyResult(
        draft: draft,
        rejected: incoming,
        warnings: const <String>['video_input_not_supported'],
      );
    }
    final warnings = <String>[];
    final rejected = <String>[];
    if (replace) {
      draft = draft.copyWith(
        clearFirstFrame: true,
        clearLastFrame: true,
        referencePaths: const <String>[],
      );
    }
    var mode = draft.mode;
    if (mode == VideoInputMode.textToVideo) {
      if (incoming.length == 1 && caps.supportsFirstFrame) {
        mode = VideoInputMode.frames;
      } else if (incoming.length == 2 &&
          caps.supportsFirstFrame &&
          caps.supportsLastFrame) {
        mode = VideoInputMode.frames;
      } else if (caps.maxReferenceImages > 0) {
        mode = VideoInputMode.references;
      } else if (caps.supportsFirstFrame) {
        mode = VideoInputMode.frames;
      }
    }
    if (mode == VideoInputMode.frames) {
      var first = draft.firstFramePath;
      var last = draft.lastFramePath;
      for (final path in incoming) {
        if (first == null && caps.supportsFirstFrame) {
          first = path;
        } else if (last == null && caps.supportsLastFrame) {
          last = path;
        } else if (last == null && caps.supportsLastFrame) {
          last = path;
        } else {
          rejected.add(path);
          warnings.add('video_image_slot_full');
        }
      }
      draft = draft.copyWith(
        mode: VideoInputMode.frames,
        firstFramePath: first,
        lastFramePath: last,
        referencePaths: const <String>[],
      );
    } else if (mode == VideoInputMode.references) {
      final refs = List<String>.of(draft.referencePaths);
      for (final path in incoming) {
        if (refs.length >= caps.maxReferenceImages) {
          rejected.add(path);
          warnings.add('video_reference_limit');
        } else {
          refs.add(path);
        }
      }
      draft = draft.copyWith(
        mode: VideoInputMode.references,
        referencePaths: refs,
        clearFirstFrame: true,
        clearLastFrame: true,
      );
    } else {
      rejected.addAll(incoming);
      warnings.add('video_input_not_supported');
    }
    return VideoComposerImagePolicyResult(
      draft: draft.normalize(caps),
      warnings: warnings,
      rejected: rejected,
    );
  }
}

/// In-memory store of video composer drafts keyed by conversation + model.
class VideoComposerDraftStore {
  VideoComposerDraftStore._();

  static final VideoComposerDraftStore instance = VideoComposerDraftStore._();

  final Map<String, VideoComposerDraft> _drafts =
      <String, VideoComposerDraft>{};

  String keyOf(String conversationId, String providerKey, String modelId) =>
      '$conversationId::$providerKey::$modelId';

  VideoComposerDraft draftFor({
    required String conversationId,
    required String providerKey,
    required String modelId,
    required VideoModelCapabilities caps,
  }) {
    final key = keyOf(conversationId, providerKey, modelId);
    final existing = _drafts[key] ?? const VideoComposerDraft();
    final normalized = existing.normalize(caps);
    _drafts[key] = normalized;
    return normalized;
  }

  void save(String key, VideoComposerDraft draft) {
    _drafts[key] = draft;
  }

  /// Seeds a fresh draft from a history card's arguments; used by "load
  /// prompt to edit" before selecting the original video model.
  VideoComposerDraft seedFromHistory({
    required String conversationId,
    required String providerKey,
    required String modelId,
    required VideoGenerationOptions options,
    List<VideoGenerationInput> inputs = const <VideoGenerationInput>[],
  }) {
    final key = keyOf(conversationId, providerKey, modelId);
    final mode = switch (options.mode) {
      'frames' => VideoInputMode.frames,
      'references' => VideoInputMode.references,
      _ =>
        inputs.any((i) => i.role == VideoSourceRole.referenceImage)
            ? VideoInputMode.references
            : (inputs.isNotEmpty
                  ? VideoInputMode.frames
                  : VideoInputMode.textToVideo),
    };
    String? first;
    String? last;
    final refs = <String>[];
    for (final input in inputs) {
      if (input.role == VideoSourceRole.firstFrame) first = input.path;
      if (input.role == VideoSourceRole.lastFrame) last = input.path;
      if (input.role == VideoSourceRole.referenceImage) refs.add(input.path);
    }
    final ratio = options.aspectRatio;
    final draft = VideoComposerDraft(
      mode: mode,
      aspectRatio: ratio,
      durationSec: options.durationSec,
      resolution: options.resolution,
      firstFramePath: first,
      lastFramePath: last,
      referencePaths: refs,
      lastExplicitRatio: ratio != null && ratio != 'adaptive' && ratio != 'auto'
          ? ratio
          : null,
    );
    _drafts[key] = draft;
    return draft;
  }
}
