// Seedance family recognition and capability table (Ark / Volcengine).
//
// The family table mirrors the verified upstream (Kelivo Ark adapter) rules:
// only known versions get relaxed options, unknown Seedance versions stay
// conservative. Non-Seedance models never become video-output models.

import 'video_model_capabilities.dart';

abstract final class SeedanceModels {
  SeedanceModels._();

  /// Kelivo `arkMediaFamily` regex: Seedance family token with optional
  /// variant suffixes (`pro`, `lite`, `flash`, `fast`, `mini`, `i2v`, ...).
  static final RegExp _familyRegex = RegExp(
    r'(?:seedream|seededit|seedance)[ -]+\d[\w.-]*(?:[ -]+(?:pro|lite|flash|fast|mini|i2v|t2v|i2i)\b)*',
    caseSensitive: false,
  );

  static final RegExp _textOnlyRegex = RegExp(r'(?:^|-)t2v(?:-|$)');
  static final RegExp _requiresFrameRegex = RegExp(r'(?:^|-)i2v(?:-|$)');

  static const List<String> _aspectRatios = <String>[
    'auto',
    '16:9',
    '9:16',
    '1:1',
    '4:3',
    '3:4',
    '21:9',
  ];

  /// Extracts a normalized Seedance family token from [raw], or null.
  ///
  /// Parenthesized segments are removed, text is lowercased and whitespace is
  /// collapsed to `-`. Seedream / SeedEdit matches are rejected (they are
  /// image families, not video).
  static String? familyFromText(String? raw) {
    final input = (raw ?? '').trim();
    if (input.isEmpty) return null;
    final cleaned = input
        .replaceAll(RegExp(r'\([^)]*\)'), ' ')
        .replaceAll(RegExp(r'（[^）]*）'), ' ')
        .toLowerCase();
    final normalized = cleaned.replaceAll(RegExp(r'\s+'), '-');
    final match = _familyRegex.firstMatch(normalized);
    if (match == null) return null;
    final family = match.group(0)!.toLowerCase();
    if (!family.contains('seedance')) return null;
    final trimmed = family.replaceAll(RegExp(r'^-+|-+$'), '');
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Resolves the family from candidates in priority order (upstream id,
  /// logical id, display name). Returns null when nothing matches Seedance.
  static String? familyFromCandidates(Iterable<String?> candidates) {
    for (final candidate in candidates) {
      final family = familyFromText(candidate);
      if (family != null) return family;
    }
    return null;
  }

  /// True when [raw] names a Seedance model (used for relay hints).
  static bool looksLikeSeedance(String? raw) => familyFromText(raw) != null;

  /// Capability table for one normalized family token.
  static VideoModelCapabilities capabilitiesForFamily(String family) {
    final lower = family.toLowerCase();
    final version = lower.replaceAll('.', '-');
    final is25 = version.contains('seedance-2-5');
    final v2 = version.contains('seedance-2');
    final pro15 = version.contains('seedance-1-5');
    final textOnly = _textOnlyRegex.hasMatch(version);
    final requiresFrame = _requiresFrameRegex.hasMatch(version);
    final limited =
        version.contains('2-0-fast') ||
        version.contains('2-0-mini') ||
        (is25 && version.contains('flash'));

    final List<int> durations;
    if (is25) {
      durations = <int>[-1, for (var i = 4; i <= 30; i++) i];
    } else if (v2) {
      durations = <int>[for (var i = 4; i <= 15; i++) i];
    } else if (pro15) {
      durations = <int>[for (var i = 4; i <= 12; i++) i];
    } else {
      durations = const <int>[5, 10];
    }

    final resolutions = <String>[
      '720p',
      '480p',
      if (!limited) '1080p',
      if (v2 && !is25 && !limited) '4k',
    ];

    final int maxReferences;
    if (textOnly || requiresFrame) {
      maxReferences = 0;
    } else if (is25) {
      maxReferences = version.contains('flash') ? 10 : 30;
    } else if (v2) {
      maxReferences = 9;
    } else {
      maxReferences = 0;
    }

    final supportsFirstFrame = !textOnly;
    final supportsLastFrame =
        !textOnly &&
        (v2 ||
            pro15 ||
            (version.contains('seedance-1-0-pro') &&
                !version.contains('-fast')) ||
            lower.contains('lite-i2v'));

    return VideoModelCapabilities(
      protocol: kVideoProtocolArk,
      supportsTextToVideo: !requiresFrame,
      requiresFirstFrame: requiresFrame,
      supportsFirstFrame: supportsFirstFrame,
      supportsLastFrame: supportsLastFrame,
      framesExcludeReferences: true,
      framesUseAutomaticRatio: is25,
      maxReferenceImages: maxReferences,
      aspectRatios: _aspectRatios,
      durations: durations,
      resolutions: resolutions,
      supportsCancel: true,
      maxPromptChars: kVideoDefaultMaxPromptChars,
    );
  }
}
