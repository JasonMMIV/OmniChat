// Thin compatibility layer over [VisionImageCodec].
//
// Historical tool-result image API kept for existing call sites and tests.
// New code should use `vision_image_codec.dart` directly with an explicit
// [VisionImageProfile]. `ToolImageTarget` and friends are type aliases so both
// spellings resolve to the same runtime types.

import 'vision_image_codec.dart';

export 'vision_image_codec.dart'
    show
        VisionImageCache,
        VisionImageCodec,
        VisionImageCodecException,
        VisionImageEncoded,
        VisionImageProfile,
        VisionImageSpec,
        VisionImageTarget,
        base64EncodedLength,
        detectVisionImageMime,
        isClaudeHighResVisionModel;

@Deprecated(
  'Transitional shim; use VisionImageTarget from vision_image_codec.dart.',
)
typedef ToolImageTarget = VisionImageTarget;
@Deprecated(
  'Transitional shim; use VisionImageEncoded from vision_image_codec.dart.',
)
typedef ToolImageEncoded = VisionImageEncoded;
@Deprecated(
  'Transitional shim; use VisionImageCodecException from vision_image_codec.dart.',
)
typedef ToolImageCodecException = VisionImageCodecException;

@Deprecated('Transitional shim; use VisionImageSpec.resolve instead.')
extension ToolImageTargetLimits on VisionImageTarget {
  /// Legacy binary ceiling. Prefer [VisionImageSpec.maxBase64Bytes], which is
  /// measured on the base64-encoded payload actually placed on the wire.
  @Deprecated('Use VisionImageSpec.maxBase64Bytes')
  int get maxEncodedBytes {
    final spec = VisionImageSpec.resolve(
      target: this,
      profile: VisionImageProfile.tool,
    );
    return (spec.maxBase64Bytes ~/ 4) * 3;
  }

  /// Tool-profile long-edge limit (Claude 1568 px, others 2048 px).
  int get maxLongestEdge => VisionImageSpec.resolve(
    target: this,
    profile: VisionImageProfile.tool,
  ).maxLongestEdge;

  int get maxImagesPerToolMessage => 4;

  /// Legacy tool-request cap. Kept unchanged (Chat Completions 4 / native 8):
  /// combined user+tool request caps live on [VisionImageSpec].
  int get maxImagesPerRequest => switch (this) {
    VisionImageTarget.openAiChat => 4,
    _ => 8,
  };
}

/// Legacy cache facade delegating to [VisionImageCache].
@Deprecated(
  'Transitional shim; use VisionImageCache from vision_image_codec.dart.',
)
abstract final class ToolImageCache {
  ToolImageCache._();

  static int get maxEntries => VisionImageCache.maxEntries;
  static int get maxBytes => VisionImageCache.maxBytes;

  static VisionImageEncoded? get(String key) => VisionImageCache.get(key);

  static void put(String key, VisionImageEncoded value) =>
      VisionImageCache.put(key, value);

  static void clear() => VisionImageCache.clear();
}

/// Decodes, resizes and re-encodes tool-result images.
@Deprecated(
  'Transitional shim; use VisionImageCodec with VisionImageProfile.tool.',
)
class ToolImageCodec {
  const ToolImageCodec();

  /// Raw input ceiling before decoding. Bounded to keep memory predictable.
  static const int defaultMaxRawBytes = VisionImageCodec.defaultMaxRawBytes;

  Future<VisionImageEncoded> normalize({
    required String path,
    required VisionImageTarget target,
    int maxRawBytes = defaultMaxRawBytes,
  }) {
    return const VisionImageCodec().normalizeFile(
      path: path,
      target: target,
      profile: VisionImageProfile.tool,
      maxRawBytesOverride: maxRawBytes,
    );
  }
}
