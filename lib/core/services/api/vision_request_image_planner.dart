// Unified per-request image planner for chat transports.
//
// Given one API request's neutral messages, this module:
//   1. subtracts base64 bytes already consumed by `_native_input` (PDF/audio),
//   2. shares the remaining request budget + image slots with `ToolImagePlan`
//      (newest-first allocation: tool follow-up rounds protect tail tool images
//      first; normal turns protect the newest user turn first),
//   3. normalizes local attachments, `[image:path]` markers, local Markdown
//      images and `data:` URIs through `VisionImageCodec`,
//   4. separates `video/*` attachments out of the vision codec pipeline,
//      charging them first against the shared 24 MiB inline media budget
//      when native video is allowed (and refusing silently-sent text otherwise),
//   5. enforces the per-transport assistant-local-image contract (ADR-7),
//   6. degrades every failure into a text placeholder — never a failed turn.
//
// No bytes are persisted here. The planner is synchronous-in/async-out and
// deterministic for the same message list + spec, keeping prompt-cache
// prefixes stable until the request budget forces an older image out.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../../../utils/markdown_media_sanitizer.dart';
import 'inline_media_budget.dart';
import 'native_input_parts.dart';
import 'tool_result_images.dart';
import 'vision_image_codec.dart';

/// One normalized image payload ready for a transport encoder.
class VisionImagePayload {
  const VisionImagePayload({
    required this.bytes,
    required this.mime,
    required this.width,
    required this.height,
    required this.displayName,
    this.wasPassThrough = false,
  });

  final Uint8List bytes;
  final String mime;
  final int width;
  final int height;
  final String displayName;
  final bool wasPassThrough;

  int get byteLength => bytes.length;
  int get base64Length => base64EncodedLength(bytes.length);
}

/// Per-message planned content after image extraction.
class VisionMessageImages {
  const VisionMessageImages({
    required this.cleanText,
    this.images = const <VisionImagePayload>[],
    this.videos = const <String>[],
    this.remoteImageUrls = const <String>[],
    this.omittedNames = const <String>[],
  });

  final String cleanText;
  final List<VisionImagePayload> images;

  /// `video/*` user attachment paths (never sent through the vision codec).
  final List<String> videos;

  /// `http(s)` URLs the transport may attach as image parts (or as
  /// `(image) <url>` text for Gemini).
  final List<String> remoteImageUrls;

  /// Basenames of images dropped because the request budget/slots ran out.
  final List<String> omittedNames;
}

/// Non-fatal image issue recorded during planning.
class VisionImageIssue {
  const VisionImageIssue({
    required this.code,
    required this.name,
    this.detail = '',
    this.messageIndex,
  });

  final String code;
  final String name;
  final String detail;
  final int? messageIndex;

  @override
  String toString() => 'VisionImageIssue($code, $name): $detail';
}

/// Complete image plan for one API request.
class VisionRequestImagePlan {
  const VisionRequestImagePlan({
    this.byMessageIndex = const <int, VisionMessageImages>{},
    this.totalImages = 0,
    this.totalBase64Bytes = 0,
    this.omittedCount = 0,
    this.issues = const <VisionImageIssue>[],
    this.toolImagePlan = ToolImagePlan.empty,
    this.normalizeUserImages = true,
    this.nativeUsedBase64Bytes = 0,
    this.totalInputBytes = 0,
    this.totalOutputBytes = 0,
    this.passThroughCount = 0,
    this.messageImageCount = 0,
    this.messageImageBase64Bytes = 0,
  });

  static const VisionRequestImagePlan empty = VisionRequestImagePlan();

  final Map<int, VisionMessageImages> byMessageIndex;

  /// Total images sent in the request (message images + tool images).
  final int totalImages;

  /// Total base64 characters sent in the request (message + tool images).
  final int totalBase64Bytes;

  final int omittedCount;
  final List<VisionImageIssue> issues;
  final ToolImagePlan toolImagePlan;
  final bool normalizeUserImages;

  /// Base64 bytes already occupied by `_native_input` attachments (PDF/audio).
  final int nativeUsedBase64Bytes;

  // Diagnostics counters (message images only; tool images live on the plan).
  final int totalInputBytes;
  final int totalOutputBytes;
  final int passThroughCount;
  final int messageImageCount;
  final int messageImageBase64Bytes;

  bool get isEmpty => totalImages == 0;
}

/// Builds [VisionRequestImagePlan]s for chat transports.
class VisionRequestImagePlanner {
  VisionRequestImagePlanner._();

  static Future<VisionRequestImagePlan> build({
    required List<Map<String, dynamic>> messages,
    required VisionImageTarget target,
    VisionImageProfile profile = VisionImageProfile.user,
    String? modelId,
    List<String>? userImagePaths,
    required bool canImageInput,
    VisionImageTarget? toolImageTarget,
    ResolvedToolImagePolicy? toolImagePolicy,
    ToolImagePlan? toolPlanOverride,
    bool normalizeUserImages = true,
    NativeInputProtocol? nativeProtocol,
    bool allowNativeVideo = false,
    String Function(String path)? fixPath,
    VisionImageCodec codec = const VisionImageCodec(),
  }) async {
    final spec = VisionImageSpec.resolve(
      target: target,
      profile: profile,
      modelId: modelId,
    );
    final nativeUsed = _nativeInputBase64Bytes(messages, nativeProtocol);
    final stats = _PlanStats();
    final drafts = <int, _MessageDraft>{};

    final tailUserIndex =
        normalizeUserImages &&
            messages.isNotEmpty &&
            (messages.last['role'] ?? '').toString() == 'user' &&
            messages.last['content'] is String
        ? messages.length - 1
        : -1;

    // Video pre-pass (must run before the tool plan and any markup/image
    // allocation): videos are charged first against the shared 24 MiB inline
    // media budget and never enter the image codec. The remaining image budget
    // is `min(spec cap - native, media budget - video)`, which is exactly the
    // old formula when no video is present (18/12 MiB < 24 MiB).
    var mediaRemaining = math.max(0, inlineMediaBudgetBytes - nativeUsed);
    final preVideos = <String>[];
    List<String>? plannerUserImagePaths = userImagePaths;
    if (normalizeUserImages &&
        tailUserIndex >= 0 &&
        userImagePaths != null &&
        userImagePaths.isNotEmpty) {
      final rest = <String>[];
      for (final rawPath in userImagePaths) {
        final path = rawPath.trim();
        if (path.isEmpty) continue;
        if (_videoMimeForPath(path).isNotEmpty) {
          if (allowNativeVideo && target != VisionImageTarget.responses) {
            final encoded = await _videoEncodedBytes(
              path,
              fixPath: fixPath ?? _identityFixPath,
              messageIndex: tailUserIndex,
              stats: stats,
            );
            if (encoded > mediaRemaining) {
              throw InlineMediaBudgetExceededException(
                requiredBytes: encoded,
                budgetBytes: mediaRemaining,
              );
            }
            mediaRemaining -= encoded;
            preVideos.add(path);
          } else {
            // Never produce a `[video: name]` placeholder pretending the model
            // saw the video: record an issue and send plain text only.
            stats.issues.add(
              VisionImageIssue(
                code: 'video_unsupported',
                name: _basename(path),
                detail: 'Video input is not supported for this request.',
                messageIndex: tailUserIndex,
              ),
            );
          }
        } else {
          rest.add(rawPath);
        }
      }
      plannerUserImagePaths = rest;
    }
    final imageBudget = math.max(
      0,
      math.min(spec.maxTotalBase64Bytes - nativeUsed, mediaRemaining),
    );
    final remainingBudget = _Budget(
      base64: imageBudget,
      slots: spec.maxImagesPerRequest,
    );

    var toolPlan = toolPlanOverride ?? ToolImagePlan.empty;
    final toolLast =
        messages.isNotEmpty &&
        (messages.last['role'] ?? '').toString() == 'tool';

    Future<void> buildToolPlanIfNeeded() async {
      if (toolPlanOverride != null) return;
      if (toolImagePolicy == null || toolImageTarget == null) return;
      final built = await ToolImagePlan.build(
        messages: messages,
        policy: toolImagePolicy,
        target: toolImageTarget,
        canImageInput: canImageInput,
        maxTotalBase64Bytes: remainingBudget.base64,
        maxImages: remainingBudget.slots,
      );
      toolPlan = built;
      remainingBudget.base64 = math.max(
        0,
        remainingBudget.base64 - built.totalBase64Bytes,
      );
      remainingBudget.slots = math.max(
        0,
        remainingBudget.slots - built.totalImages,
      );
    }

    // Tool follow-up rounds reserve budget for the tail tool images first.
    if (toolLast) await buildToolPlanIfNeeded();

    if (normalizeUserImages) {
      final tailUserSeenKeys = <String>{};
      _AssistantCandidate? responsesAssistantCandidate;
      var responsesAssistantResolved = false;

      for (var i = messages.length - 1; i >= 0; i--) {
        final message = messages[i];
        final role = (message['role'] ?? '').toString();
        if (role != 'user' && role != 'assistant') continue;
        if (role == 'assistant' && message['tool_calls'] is List) continue;
        final content = message['content'];
        if (content is! String) continue;

        if (role == 'assistant' &&
            (target == VisionImageTarget.claude ||
                target == VisionImageTarget.openAiChat)) {
          final cleaned = _stripAssistantLocalImageMarkup(content);
          if (cleaned != null) {
            drafts[i] = _MessageDraft(cleanText: cleaned);
          }
          continue;
        }

        if (role == 'assistant' && target == VisionImageTarget.responses) {
          final canAttach = tailUserIndex >= 0 && !responsesAssistantResolved;
          final result = await _scanResponsesAssistantMessage(
            raw: content,
            messageIndex: i,
            spec: spec,
            profile: profile,
            modelId: modelId,
            codec: codec,
            budget: remainingBudget,
            stats: stats,
            fixPath: fixPath ?? _identityFixPath,
            canAttach: canAttach,
            tailUserSeenKeys: canAttach ? tailUserSeenKeys : null,
          );
          if (result.draft != null) drafts[i] = result.draft!;
          if (result.resolved) responsesAssistantResolved = true;
          if (result.candidate != null && responsesAssistantCandidate == null) {
            responsesAssistantCandidate = result.candidate;
          }
          continue;
        }

        final hasPaths =
            role == 'user' &&
            i == tailUserIndex &&
            plannerUserImagePaths != null &&
            plannerUserImagePaths.isNotEmpty;
        final hasMarkup =
            (content.contains('![') && content.contains('](')) ||
            content.contains('[image:');
        if (!hasMarkup && !hasPaths) continue;

        final seenKeys = <String>{};
        final scan = hasMarkup
            ? await _scanMessageMarkup(
                raw: content,
                messageIndex: i,
                spec: spec,
                target: target,
                profile: profile,
                modelId: modelId,
                allowRemoteImages:
                    canImageInput && target != VisionImageTarget.gemini,
                fixPath: fixPath ?? _identityFixPath,
                codec: codec,
                budget: remainingBudget,
                stats: stats,
                seenKeys: seenKeys,
              )
            : _MessageScanResult(
                cleanText: content,
                images: <VisionImagePayload>[],
                remoteImageUrls: <String>[],
                omittedNames: <String>[],
                hasMarkup: false,
              );

        final images = <VisionImagePayload>[...scan.images];
        final remote = <String>[...scan.remoteImageUrls];
        final omitted = <String>[...scan.omittedNames];
        final videos = <String>[];
        var cleanText = scan.cleanText;

        if (hasPaths) {
          for (final rawPath in plannerUserImagePaths) {
            final path = rawPath.trim();
            if (path.isEmpty) continue;
            final videoMime = _videoMimeForPath(path);
            if (videoMime.isNotEmpty) {
              videos.add(path);
              continue;
            }
            if (path.startsWith('data:')) {
              final key = _dataSeenKey(path, spec);
              if (!seenKeys.add(key)) continue;
              final res = await _normalizeDataImageUri(
                uri: path,
                messageIndex: i,
                spec: spec,
                target: target,
                profile: profile,
                modelId: modelId,
                codec: codec,
                budget: remainingBudget,
                stats: stats,
              );
              if (res.accepted) {
                images.add(res.payload!);
              } else if (res.placeholder != null) {
                if (res.omitted) {
                  omitted.add(_inlineDisplayNameFromDataUri(path));
                }
                cleanText = _appendPlaceholder(cleanText, res.placeholder!);
              } else {
                // Invalid data URI in an explicit attachment path: degrade to
                // a placeholder instead of leaking the raw URI into text.
                final name = _inlineDisplayNameFromDataUri(path);
                stats.issues.add(
                  VisionImageIssue(
                    code: 'image_unsupported_format',
                    name: name,
                    detail: 'Unsupported data URI in userImagePaths.',
                    messageIndex: i,
                  ),
                );
                cleanText = _appendPlaceholder(
                  cleanText,
                  '[image skipped (image_unsupported_format): $name]',
                );
              }
              continue;
            }
            if (path.startsWith('http://') || path.startsWith('https://')) {
              if (canImageInput || target == VisionImageTarget.gemini) {
                if (seenKeys.add('url:$path')) remote.add(path);
              } else {
                cleanText = _appendPlaceholder(cleanText, '[image: $path]');
              }
              continue;
            }
            if (MarkdownMediaSanitizer.isNetworkShapedPath(path) ||
                path.contains('\u0000')) {
              final name = _basename(path);
              stats.issues.add(
                VisionImageIssue(
                  code: 'image_not_found',
                  name: name,
                  detail: 'The image path is not a readable local file.',
                  messageIndex: i,
                ),
              );
              cleanText = _appendPlaceholder(
                cleanText,
                '[image skipped (image_not_found): $name]',
              );
              continue;
            }
            final fixed = _fixPath(path, fixPath ?? _identityFixPath);
            final canonical = await _canonicalExistingPath(fixed);
            if (canonical == null) {
              final name = _basename(path);
              stats.issues.add(
                VisionImageIssue(
                  code: 'image_not_found',
                  name: name,
                  detail: 'The image file does not exist or is not readable.',
                  messageIndex: i,
                ),
              );
              cleanText = _appendPlaceholder(
                cleanText,
                '[image skipped (image_not_found): $name]',
              );
              continue;
            }
            final key = 'path:${_pathKey(canonical)}';
            if (!seenKeys.add(key)) continue;
            final res = await _normalizeLocalImageFile(
              canonicalPath: canonical,
              displaySourcePath: path,
              messageIndex: i,
              spec: spec,
              target: target,
              profile: profile,
              modelId: modelId,
              codec: codec,
              budget: remainingBudget,
              stats: stats,
            );
            if (res.accepted) {
              images.add(res.payload!);
            } else if (res.placeholder != null) {
              if (res.omitted) omitted.add(_basename(path));
              cleanText = _appendPlaceholder(cleanText, res.placeholder!);
            }
          }
        }

        final hasAny =
            images.isNotEmpty ||
            videos.isNotEmpty ||
            remote.isNotEmpty ||
            omitted.isNotEmpty ||
            scan.hasMarkup ||
            hasPaths;
        if (hasAny) {
          drafts[i] = _MessageDraft(
            cleanText: (hasPaths || scan.hasMarkup)
                ? cleanText.trim()
                : content,
            images: images,
            videos: videos,
            remoteImageUrls: remote,
            omittedNames: omitted,
          );
        }
        if (i == tailUserIndex) {
          tailUserSeenKeys.addAll(seenKeys);
        }
      }

      if (preVideos.isNotEmpty && tailUserIndex >= 0) {
        final draft =
            drafts[tailUserIndex] ??
            _MessageDraft(
              cleanText: (messages[tailUserIndex]['content'] ?? '').toString(),
            );
        draft.videos.addAll(preVideos);
        drafts[tailUserIndex] = draft;
      }

      if (responsesAssistantCandidate != null && tailUserIndex >= 0) {
        final draft =
            drafts[tailUserIndex] ??
            _MessageDraft(
              cleanText: (messages[tailUserIndex]['content'] ?? '').toString(),
            );
        draft.images.add(responsesAssistantCandidate.payload);
        drafts[tailUserIndex] = draft;
      }
    }

    // Normal turns give tool images whatever budget the message pass left.
    if (!toolLast) await buildToolPlanIfNeeded();

    final byMessageIndex = <int, VisionMessageImages>{
      for (final entry in drafts.entries) entry.key: entry.value.toModel(),
    };
    final messageCount = stats.messageImageCount;
    final messageBase64 = stats.messageImageBase64Bytes;
    return VisionRequestImagePlan(
      byMessageIndex: byMessageIndex,
      totalImages: messageCount + toolPlan.totalImages,
      totalBase64Bytes: messageBase64 + toolPlan.totalBase64Bytes,
      omittedCount: stats.omittedCount,
      issues: List<VisionImageIssue>.unmodifiable(stats.issues),
      toolImagePlan: toolPlan,
      normalizeUserImages: normalizeUserImages,
      nativeUsedBase64Bytes: nativeUsed,
      totalInputBytes: stats.totalInputBytes,
      totalOutputBytes: stats.totalOutputBytes,
      passThroughCount: stats.passThroughCount,
      messageImageCount: messageCount,
      messageImageBase64Bytes: messageBase64,
    );
  }
}

// ---------------------------------------------------------------------------
// Markup scanning
// ---------------------------------------------------------------------------

class _MarkupMatch {
  const _MarkupMatch({
    required this.start,
    required this.end,
    required this.full,
    required this.url,
    required this.isMarkdown,
  });

  final int start;
  final int end;
  final String full;
  final String url;
  final bool isMarkdown;
}

/// Manual scanner mirroring the legacy `_parseTextAndImages` patterns
/// (`![alt](url)` and `[image:path]`) without a backtracking regex: a huge
/// base64 `data:` payload must not overflow the regex stack.
List<_MarkupMatch> _findMarkupMatches(String raw) {
  final matches = <_MarkupMatch>[];
  var nextMd = raw.indexOf('![', 0);
  var nextMk = raw.indexOf('[image:', 0);
  while (nextMd >= 0 || nextMk >= 0) {
    final bool isMd;
    final int start;
    if (nextMd >= 0 && (nextMk < 0 || nextMd <= nextMk)) {
      isMd = true;
      start = nextMd;
    } else {
      isMd = false;
      start = nextMk;
    }
    if (isMd) {
      final altEnd = raw.indexOf('](', start + 2);
      if (altEnd < 0) {
        nextMd = raw.indexOf('![', start + 2);
        continue;
      }
      if (raw.substring(start + 2, altEnd).contains(']')) {
        nextMd = raw.indexOf('![', start + 2);
        continue;
      }
      final close = raw.indexOf(')', altEnd + 2);
      if (close < 0) {
        nextMd = raw.indexOf('![', start + 2);
        continue;
      }
      final url = raw.substring(altEnd + 2, close);
      if (url.isEmpty) {
        nextMd = raw.indexOf('![', start + 2);
        continue;
      }
      matches.add(
        _MarkupMatch(
          start: start,
          end: close + 1,
          full: raw.substring(start, close + 1),
          url: url,
          isMarkdown: true,
        ),
      );
      final nextPos = close + 1;
      nextMd = raw.indexOf('![', nextPos);
      if (nextMk >= 0 && nextMk < nextPos) {
        nextMk = raw.indexOf('[image:', nextPos);
      }
    } else {
      final close = raw.indexOf(']', start + 7);
      if (close < 0) {
        nextMk = raw.indexOf('[image:', start + 7);
        continue;
      }
      final url = raw.substring(start + 7, close);
      if (url.isEmpty || url.contains('\n') || url.contains('\r')) {
        nextMk = raw.indexOf('[image:', start + 7);
        continue;
      }
      matches.add(
        _MarkupMatch(
          start: start,
          end: close + 1,
          full: raw.substring(start, close + 1),
          url: url,
          isMarkdown: false,
        ),
      );
      final nextPos = close + 1;
      nextMk = raw.indexOf('[image:', nextPos);
      if (nextMd >= 0 && nextMd < nextPos) {
        nextMd = raw.indexOf('![', nextPos);
      }
    }
  }
  return matches;
}

class _Budget {
  _Budget({required this.base64, required this.slots});

  int base64;
  int slots;
}

class _PlanStats {
  int totalInputBytes = 0;
  int totalOutputBytes = 0;
  int passThroughCount = 0;
  int messageImageCount = 0;
  int messageImageBase64Bytes = 0;
  int omittedCount = 0;
  final List<VisionImageIssue> issues = <VisionImageIssue>[];
}

class _MessageDraft {
  _MessageDraft({
    required this.cleanText,
    List<VisionImagePayload>? images,
    List<String>? videos,
    List<String>? remoteImageUrls,
    List<String>? omittedNames,
  }) : images = images ?? <VisionImagePayload>[],
       videos = videos ?? <String>[],
       remoteImageUrls = remoteImageUrls ?? <String>[],
       omittedNames = omittedNames ?? <String>[];

  final String cleanText;
  final List<VisionImagePayload> images;
  final List<String> videos;
  final List<String> remoteImageUrls;
  final List<String> omittedNames;

  VisionMessageImages toModel() => VisionMessageImages(
    cleanText: cleanText,
    images: List<VisionImagePayload>.unmodifiable(images),
    videos: List<String>.unmodifiable(videos),
    remoteImageUrls: List<String>.unmodifiable(remoteImageUrls),
    omittedNames: List<String>.unmodifiable(omittedNames),
  );
}

class _MessageScanResult {
  _MessageScanResult({
    required this.cleanText,
    required this.images,
    required this.remoteImageUrls,
    required this.omittedNames,
    required this.hasMarkup,
  });

  final String cleanText;
  final List<VisionImagePayload> images;
  final List<String> remoteImageUrls;
  final List<String> omittedNames;
  final bool hasMarkup;
}

class _CandidateResult {
  _CandidateResult({
    this.payload,
    this.placeholder,
    this.keepText = false,
    this.omitted = false,
  });

  final VisionImagePayload? payload;
  final String? placeholder;
  final bool keepText;
  final bool omitted;

  bool get accepted => payload != null;
}

class _DataUriParts {
  const _DataUriParts(this.mime, this.payloadStart, this.payloadLength);

  final String mime;

  /// Offset of the payload inside the original URI (never copied upfront — a
  /// multi-megabyte data URI is length-gated before any decoding).
  final int payloadStart;
  final int payloadLength;
}

class _AssistantCandidate {
  const _AssistantCandidate(this.payload);

  final VisionImagePayload payload;
}

class _PendingAssistantImage {
  _PendingAssistantImage({
    required this.kind,
    required this.source,
    required this.name,
    this.dataParts,
  });

  /// `'data'` or `'path'`.
  final String kind;
  final String source;
  final String name;
  final _DataUriParts? dataParts;
}

Future<_MessageScanResult> _scanMessageMarkup({
  required String raw,
  required int messageIndex,
  required VisionImageSpec spec,
  required VisionImageTarget target,
  required VisionImageProfile profile,
  required String? modelId,
  required bool allowRemoteImages,
  required String Function(String path) fixPath,
  required VisionImageCodec codec,
  required _Budget budget,
  required _PlanStats stats,
  required Set<String> seenKeys,
}) async {
  final matches = _findMarkupMatches(raw);
  if (matches.isEmpty) {
    return _MessageScanResult(
      cleanText: raw,
      images: <VisionImagePayload>[],
      remoteImageUrls: <String>[],
      omittedNames: <String>[],
      hasMarkup: false,
    );
  }

  final buf = StringBuffer();
  final images = <VisionImagePayload>[];
  final remote = <String>[];
  final omitted = <String>[];
  var changed = false;
  var cursor = 0;

  for (final match in matches) {
    buf.write(raw.substring(cursor, match.start));
    cursor = match.end;
    final full = match.full;
    final isMarkdown = match.isMarkdown;
    final url = match.url.trim();
    if (url.isEmpty) {
      buf.write(full);
      continue;
    }

    if (url.startsWith('data:')) {
      final parts = _parseDataImageUri(url);
      if (parts == null) {
        // Malformed / non-base64 / SVG data URIs stay plain text.
        buf.write(full);
        continue;
      }
      final key = _dataSeenKey(url, spec, parts);
      if (!seenKeys.add(key)) {
        changed = true;
        continue;
      }
      final res = await _normalizeDataImageUri(
        uri: url,
        messageIndex: messageIndex,
        spec: spec,
        target: target,
        profile: profile,
        modelId: modelId,
        codec: codec,
        budget: budget,
        stats: stats,
      );
      if (res.accepted) {
        images.add(res.payload!);
        changed = true;
      } else if (res.placeholder != null) {
        if (res.omitted) omitted.add(_inlineDisplayNameFromDataUri(url));
        buf.write(res.placeholder!);
        changed = true;
      } else {
        buf.write(full);
      }
      continue;
    }

    if (url.startsWith('http://') || url.startsWith('https://')) {
      if (isMarkdown || !allowRemoteImages) {
        // Remote Markdown images stay plain text so planning never performs
        // network HEAD probes and dead links in pasted Markdown cannot trigger
        // upstream provider 400 errors. Explicit `[image:https://...]` markers
        // still attach when remote images are allowed.
        buf.write(full);
        continue;
      }
      if (seenKeys.add('url:$url')) remote.add(url);
      changed = true;
      continue;
    }

    // Local path. Protocol-relative / UNC paths and NUL bytes never touch the
    // filesystem (Windows SMB probe stall guard).
    if ((url.startsWith('<') && url.endsWith('>')) ||
        url.contains('\u0000') ||
        MarkdownMediaSanitizer.isNetworkShapedPath(url)) {
      buf.write(full);
      continue;
    }
    final fixed = _fixPath(url, fixPath);
    final canonical = await _canonicalExistingPath(fixed);
    if (canonical == null) {
      // Missing local file: keep the original markup as plain text (parity
      // with the legacy parser; placeholder paths stay visible).
      buf.write(full);
      continue;
    }
    final key = 'path:${_pathKey(canonical)}';
    if (!seenKeys.add(key)) {
      changed = true;
      continue;
    }
    final res = await _normalizeLocalImageFile(
      canonicalPath: canonical,
      displaySourcePath: url,
      messageIndex: messageIndex,
      spec: spec,
      target: target,
      profile: profile,
      modelId: modelId,
      codec: codec,
      budget: budget,
      stats: stats,
    );
    if (res.accepted) {
      images.add(res.payload!);
      changed = true;
    } else if (res.placeholder != null) {
      if (res.omitted) omitted.add(_basename(url));
      buf.write(res.placeholder!);
      changed = true;
    } else {
      buf.write(full);
    }
  }
  buf.write(raw.substring(cursor));

  return _MessageScanResult(
    cleanText: changed ? buf.toString().trim() : raw,
    images: images,
    remoteImageUrls: remote,
    omittedNames: omitted,
    hasMarkup: true,
  );
}

// ---------------------------------------------------------------------------
// Candidate normalization
// ---------------------------------------------------------------------------

Future<_CandidateResult> _normalizeLocalImageFile({
  required String canonicalPath,
  required String displaySourcePath,
  required int messageIndex,
  required VisionImageSpec spec,
  required VisionImageTarget target,
  required VisionImageProfile profile,
  required String? modelId,
  required VisionImageCodec codec,
  required _Budget budget,
  required _PlanStats stats,
}) async {
  final name = _basename(displaySourcePath);
  if (budget.slots <= 0 || budget.base64 <= 0) {
    stats.omittedCount++;
    return _CandidateResult(
      placeholder: '[earlier image omitted due to request size budget: $name]',
      omitted: true,
    );
  }
  var inputBytes = 0;
  try {
    inputBytes = await File(canonicalPath).length();
  } catch (_) {}
  try {
    final encoded = await codec.normalizeFile(
      path: canonicalPath,
      target: target,
      profile: profile,
      modelId: modelId,
    );
    if (encoded.base64Length > budget.base64) {
      stats.omittedCount++;
      return _CandidateResult(
        placeholder:
            '[earlier image omitted due to request size budget: $name]',
        omitted: true,
      );
    }
    _consumeBudget(
      budget: budget,
      stats: stats,
      encoded: encoded,
      inputBytes: inputBytes,
    );
    return _CandidateResult(
      payload: VisionImagePayload(
        bytes: encoded.bytes,
        mime: encoded.mime,
        width: encoded.width,
        height: encoded.height,
        displayName: name,
        wasPassThrough: encoded.wasPassThrough,
      ),
    );
  } on VisionImageCodecException catch (e) {
    final lowered = name.toLowerCase();
    final heicish =
        e.code == 'image_unsupported_format' &&
        (lowered.endsWith('.heic') || lowered.endsWith('.heif'));
    final reason = heicish ? 'unsupported HEIC/HEIF for this provider' : e.code;
    stats.issues.add(
      VisionImageIssue(
        code: e.code,
        name: name,
        detail: e.message,
        messageIndex: messageIndex,
      ),
    );
    return _CandidateResult(placeholder: '[image skipped ($reason): $name]');
  } catch (e) {
    stats.issues.add(
      VisionImageIssue(
        code: 'image_encode_failed',
        name: name,
        detail: '$e',
        messageIndex: messageIndex,
      ),
    );
    return _CandidateResult(
      placeholder: '[image skipped (image_encode_failed): $name]',
    );
  }
}

Future<_CandidateResult> _normalizeDataImageUri({
  required String uri,
  required int messageIndex,
  required VisionImageSpec spec,
  required VisionImageTarget target,
  required VisionImageProfile profile,
  required String? modelId,
  required VisionImageCodec codec,
  required _Budget budget,
  required _PlanStats stats,
}) async {
  final parts = _parseDataImageUri(uri);
  if (parts == null) return _CandidateResult(keepText: true);
  final name = _inlineDisplayName(parts.mime);

  if (parts.payloadLength > base64EncodedLength(spec.maxRawBytes)) {
    stats.issues.add(
      VisionImageIssue(
        code: 'image_too_large',
        name: name,
        detail: 'The data URI payload exceeds the raw image budget.',
        messageIndex: messageIndex,
      ),
    );
    return _CandidateResult(
      placeholder: '[image skipped (image_too_large): $name]',
    );
  }

  if (budget.slots <= 0 || budget.base64 <= 0) {
    stats.omittedCount++;
    return _CandidateResult(
      placeholder: '[earlier image omitted due to request size budget: $name]',
      omitted: true,
    );
  }

  final cleaned = uri
      .substring(parts.payloadStart)
      .replaceAll(RegExp(r'\s+'), '');
  if (cleaned.isEmpty) return _CandidateResult(keepText: true);
  Uint8List bytes;
  try {
    bytes = base64Decode(cleaned);
  } catch (_) {
    return _CandidateResult(keepText: true);
  }
  if (bytes.isEmpty) return _CandidateResult(keepText: true);
  if (bytes.length > spec.maxRawBytes) {
    stats.issues.add(
      VisionImageIssue(
        code: 'image_too_large',
        name: name,
        detail: 'The decoded image exceeds the raw image budget.',
        messageIndex: messageIndex,
      ),
    );
    return _CandidateResult(
      placeholder: '[image skipped (image_too_large): $name]',
    );
  }
  try {
    final encoded = await codec.normalizeBytes(
      bytes: bytes,
      target: target,
      profile: profile,
      modelId: modelId,
    );
    if (encoded.base64Length > budget.base64) {
      stats.omittedCount++;
      return _CandidateResult(
        placeholder:
            '[earlier image omitted due to request size budget: $name]',
        omitted: true,
      );
    }
    _consumeBudget(
      budget: budget,
      stats: stats,
      encoded: encoded,
      inputBytes: bytes.length,
    );
    return _CandidateResult(
      payload: VisionImagePayload(
        bytes: encoded.bytes,
        mime: encoded.mime,
        width: encoded.width,
        height: encoded.height,
        displayName: _inlineDisplayName(encoded.mime),
        wasPassThrough: encoded.wasPassThrough,
      ),
    );
  } on VisionImageCodecException catch (e) {
    final declaredHeic =
        parts.mime == 'image/heic' || parts.mime == 'image/heif';
    final reason = e.code == 'image_unsupported_format' && declaredHeic
        ? 'unsupported HEIC/HEIF for this provider'
        : e.code;
    stats.issues.add(
      VisionImageIssue(
        code: e.code,
        name: name,
        detail: e.message,
        messageIndex: messageIndex,
      ),
    );
    return _CandidateResult(placeholder: '[image skipped ($reason): $name]');
  } catch (e) {
    stats.issues.add(
      VisionImageIssue(
        code: 'image_encode_failed',
        name: name,
        detail: '$e',
        messageIndex: messageIndex,
      ),
    );
    return _CandidateResult(
      placeholder: '[image skipped (image_encode_failed): $name]',
    );
  }
}

void _consumeBudget({
  required _Budget budget,
  required _PlanStats stats,
  required VisionImageEncoded encoded,
  required int inputBytes,
}) {
  budget.base64 = math.max(0, budget.base64 - encoded.base64Length);
  budget.slots = math.max(0, budget.slots - 1);
  stats.totalInputBytes += inputBytes;
  stats.totalOutputBytes += encoded.byteLength;
  if (encoded.wasPassThrough) stats.passThroughCount++;
  stats.messageImageCount++;
  stats.messageImageBase64Bytes += encoded.base64Length;
}

// ---------------------------------------------------------------------------
// Assistant contracts (ADR-7)
// ---------------------------------------------------------------------------

/// Claude / OpenAI Chat: no vision, no base64; local markers become
/// `[assistant image: <basename>]`, remote Markdown stays untouched.
/// Returns null when nothing changed.
String? _stripAssistantLocalImageMarkup(String raw) {
  final matches = _findMarkupMatches(raw);
  if (matches.isEmpty) return null;
  final buf = StringBuffer();
  var cursor = 0;
  var changed = false;
  for (final match in matches) {
    buf.write(raw.substring(cursor, match.start));
    cursor = match.end;
    final full = match.full;
    final url = match.url.trim();
    if (url.isEmpty ||
        url.startsWith('http://') ||
        url.startsWith('https://') ||
        (url.startsWith('<') && url.endsWith('>'))) {
      buf.write(full);
      continue;
    }
    changed = true;
    if (url.startsWith('data:')) {
      buf.write('[assistant image: ${_inlineDisplayNameFromDataUri(url)}]');
    } else {
      buf.write('[assistant image: ${_basename(url)}]');
    }
  }
  buf.write(raw.substring(cursor));
  return changed ? buf.toString() : null;
}

Future<({_MessageDraft? draft, _AssistantCandidate? candidate, bool resolved})>
_scanResponsesAssistantMessage({
  required String raw,
  required int messageIndex,
  required VisionImageSpec spec,
  required VisionImageProfile profile,
  required String? modelId,
  required VisionImageCodec codec,
  required _Budget budget,
  required _PlanStats stats,
  required String Function(String path) fixPath,
  required bool canAttach,
  required Set<String>? tailUserSeenKeys,
}) async {
  final matches = _findMarkupMatches(raw);
  if (matches.isEmpty) {
    return (draft: null, candidate: null, resolved: false);
  }

  final buf = StringBuffer();
  final pending = <_PendingAssistantImage>[];
  var cursor = 0;
  var changed = false;
  var resolved = false;

  for (final match in matches) {
    buf.write(raw.substring(cursor, match.start));
    cursor = match.end;
    final full = match.full;
    final url = match.url.trim();
    if (url.isEmpty ||
        url.startsWith('http://') ||
        url.startsWith('https://') ||
        (url.startsWith('<') && url.endsWith('>'))) {
      buf.write(full);
      continue;
    }
    changed = true;
    if (url.startsWith('data:')) {
      final name = _inlineDisplayNameFromDataUri(url);
      buf.write('[assistant image: $name]');
      pending.add(
        _PendingAssistantImage(
          kind: 'data',
          source: url,
          name: name,
          dataParts: _parseDataImageUri(url),
        ),
      );
    } else {
      final name = _basename(url);
      buf.write('[assistant image: $name]');
      pending.add(
        _PendingAssistantImage(kind: 'path', source: url, name: name),
      );
    }
  }
  buf.write(raw.substring(cursor));
  if (!changed) return (draft: null, candidate: null, resolved: false);

  _AssistantCandidate? candidate;
  if (canAttach && tailUserSeenKeys != null) {
    // The newest assistant turn carrying an image is the only one eligible to
    // ride the tail user turn. Even if every candidate fails to normalize,
    // older assistant turns must only be flattened to placeholders — retrying
    // them would waste request budget/slots and attach stale images.
    if (pending.isNotEmpty) resolved = true;
    for (final item in pending.reversed) {
      if (item.kind == 'data') {
        final key = _dataSeenKey(item.source, spec, item.dataParts);
        if (tailUserSeenKeys.contains(key)) {
          resolved = true;
          break;
        }
        final payload = await _tryNormalizeDataForAssistant(
          uri: item.source,
          name: item.name,
          messageIndex: messageIndex,
          spec: spec,
          profile: profile,
          modelId: modelId,
          codec: codec,
          budget: budget,
          stats: stats,
        );
        if (payload != null) {
          tailUserSeenKeys.add(key);
          candidate = _AssistantCandidate(payload);
          resolved = true;
          break;
        }
        continue;
      }
      if (MarkdownMediaSanitizer.isNetworkShapedPath(item.source) ||
          item.source.contains('\u0000')) {
        continue;
      }
      final fixed = _fixPath(item.source, fixPath);
      final canonical = await _canonicalExistingPath(fixed);
      if (canonical == null) continue;
      final key = 'path:${_pathKey(canonical)}';
      if (tailUserSeenKeys.contains(key)) {
        resolved = true;
        break;
      }
      final payload = await _tryNormalizeLocalForAssistant(
        canonicalPath: canonical,
        name: item.name,
        messageIndex: messageIndex,
        spec: spec,
        profile: profile,
        modelId: modelId,
        codec: codec,
        budget: budget,
        stats: stats,
      );
      if (payload != null) {
        tailUserSeenKeys.add(key);
        candidate = _AssistantCandidate(payload);
        resolved = true;
        break;
      }
    }
  }

  return (
    draft: _MessageDraft(cleanText: buf.toString()),
    candidate: candidate,
    resolved: resolved,
  );
}

Future<VisionImagePayload?> _tryNormalizeLocalForAssistant({
  required String canonicalPath,
  required String name,
  required int messageIndex,
  required VisionImageSpec spec,
  required VisionImageProfile profile,
  required String? modelId,
  required VisionImageCodec codec,
  required _Budget budget,
  required _PlanStats stats,
}) async {
  if (budget.slots <= 0 || budget.base64 <= 0) return null;
  var inputBytes = 0;
  try {
    inputBytes = await File(canonicalPath).length();
  } catch (_) {}
  try {
    final encoded = await codec.normalizeFile(
      path: canonicalPath,
      target: VisionImageTarget.responses,
      profile: profile,
      modelId: modelId,
    );
    if (encoded.base64Length > budget.base64) return null;
    _consumeBudget(
      budget: budget,
      stats: stats,
      encoded: encoded,
      inputBytes: inputBytes,
    );
    return VisionImagePayload(
      bytes: encoded.bytes,
      mime: encoded.mime,
      width: encoded.width,
      height: encoded.height,
      displayName: name,
      wasPassThrough: encoded.wasPassThrough,
    );
  } on VisionImageCodecException catch (e) {
    stats.issues.add(
      VisionImageIssue(
        code: e.code,
        name: name,
        detail: e.message,
        messageIndex: messageIndex,
      ),
    );
    return null;
  } catch (e) {
    stats.issues.add(
      VisionImageIssue(
        code: 'image_encode_failed',
        name: name,
        detail: '$e',
        messageIndex: messageIndex,
      ),
    );
    return null;
  }
}

Future<VisionImagePayload?> _tryNormalizeDataForAssistant({
  required String uri,
  required String name,
  required int messageIndex,
  required VisionImageSpec spec,
  required VisionImageProfile profile,
  required String? modelId,
  required VisionImageCodec codec,
  required _Budget budget,
  required _PlanStats stats,
}) async {
  final parts = _parseDataImageUri(uri);
  if (parts == null) return null;
  if (parts.payloadLength > base64EncodedLength(spec.maxRawBytes)) return null;
  if (budget.slots <= 0 || budget.base64 <= 0) return null;
  final cleaned = uri
      .substring(parts.payloadStart)
      .replaceAll(RegExp(r'\s+'), '');
  if (cleaned.isEmpty) return null;
  Uint8List bytes;
  try {
    bytes = base64Decode(cleaned);
  } catch (_) {
    return null;
  }
  if (bytes.isEmpty || bytes.length > spec.maxRawBytes) return null;
  try {
    final encoded = await codec.normalizeBytes(
      bytes: bytes,
      target: VisionImageTarget.responses,
      profile: profile,
      modelId: modelId,
    );
    if (encoded.base64Length > budget.base64) return null;
    _consumeBudget(
      budget: budget,
      stats: stats,
      encoded: encoded,
      inputBytes: bytes.length,
    );
    return VisionImagePayload(
      bytes: encoded.bytes,
      mime: encoded.mime,
      width: encoded.width,
      height: encoded.height,
      displayName: name,
      wasPassThrough: encoded.wasPassThrough,
    );
  } on VisionImageCodecException catch (e) {
    stats.issues.add(
      VisionImageIssue(
        code: e.code,
        name: name,
        detail: e.message,
        messageIndex: messageIndex,
      ),
    );
    return null;
  } catch (e) {
    stats.issues.add(
      VisionImageIssue(
        code: 'image_encode_failed',
        name: name,
        detail: '$e',
        messageIndex: messageIndex,
      ),
    );
    return null;
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

int _nativeInputBase64Bytes(
  List<Map<String, dynamic>> messages,
  NativeInputProtocol? protocol,
) {
  var total = 0;
  for (final message in messages) {
    final raw = message['_native_input'];
    if (raw is! Map) continue;
    if (protocol != null &&
        (raw['protocol'] ?? '').toString() != protocol.name) {
      continue;
    }
    final parts = raw['parts'];
    if (parts is! List) continue;
    total += _countBase64InNativeParts(parts);
  }
  return total;
}

int _countBase64InNativeParts(dynamic value) {
  var total = 0;
  if (value is List) {
    for (final item in value) {
      total += _countBase64InNativeParts(item);
    }
  } else if (value is Map) {
    value.forEach((key, v) {
      if ((key == 'data' || key == 'file_data') && v is String) {
        total += _base64PayloadLength(v);
      } else {
        total += _countBase64InNativeParts(v);
      }
    });
  }
  return total;
}

int _base64PayloadLength(String value) {
  final trimmed = value.trim();
  final lower = trimmed.toLowerCase();
  if (lower.startsWith('data:')) {
    final marker = lower.indexOf(';base64,');
    if (marker >= 0) return trimmed.length - (marker + 8);
    final comma = trimmed.indexOf(',');
    if (comma >= 0) return trimmed.length - comma - 1;
    return 0;
  }
  return trimmed.length;
}

_DataUriParts? _parseDataImageUri(String uri) {
  const prefix = 'data:image/';
  if (uri.length <= prefix.length) return null;
  if (uri.substring(0, prefix.length).toLowerCase() != prefix) return null;
  final comma = uri.indexOf(',');
  if (comma < 0) return null;
  // Only the (small) header is lowercased; the payload is never copied or
  // case-folded — a 16 MB data URI must stay cheap to validate.
  final header = uri.substring(0, comma).toLowerCase();
  if (!header.endsWith(';base64')) return null;
  final semi = header.indexOf(';');
  if (semi < 5) return null;
  final declared = header.substring(5, semi).trim();
  if (declared.isEmpty || !declared.startsWith('image/')) return null;
  if (declared == 'image/svg+xml' || declared == 'image/svg') return null;
  return _DataUriParts(declared, comma + 1, uri.length - comma - 1);
}

String _dataKey(String uri) =>
    'data:${sha256.convert(utf8.encode(uri)).toString()}';

/// Dedup key for a data URI. Oversized payloads never hash the full URI: the
/// caller is about to reject them after the length gate, so a bounded
/// length + head/tail span is enough to dedup repeated occurrences cheaply.
String _dataSeenKey(String uri, VisionImageSpec spec, [_DataUriParts? parsed]) {
  final parts = parsed ?? _parseDataImageUri(uri);
  final maxPayload = base64EncodedLength(spec.maxRawBytes);
  final oversized = parts != null
      ? parts.payloadLength > maxPayload
      : uri.length > maxPayload;
  if (oversized) {
    final headEnd = math.min(uri.length, 64);
    final tailStart = math.max(headEnd, uri.length - 64);
    return 'data-oversize:${uri.length}:${uri.substring(0, headEnd)}'
        ':${uri.substring(tailStart)}';
  }
  return _dataKey(uri);
}

String _pathKey(String path) {
  var normalized = p.normalize(path.trim()).replaceAll('\\', '/');
  if (Platform.isWindows) normalized = normalized.toLowerCase();
  return normalized;
}

Future<String?> _canonicalExistingPath(String path) async {
  if (path.isEmpty ||
      path.contains('\u0000') ||
      MarkdownMediaSanitizer.isNetworkShapedPath(path)) {
    return null;
  }
  try {
    final file = File(path);
    if (!await file.exists()) return null;
    try {
      return await file.resolveSymbolicLinks();
    } catch (_) {
      return file.absolute.path;
    }
  } catch (_) {
    return null;
  }
}

String _identityFixPath(String path) => path.trim();

String _fixPath(String path, String Function(String path) fixPath) {
  try {
    return fixPath(path);
  } catch (_) {
    return path;
  }
}

String _basename(String rawPath) {
  final cleaned = rawPath.trim().replaceAll('\\', '/');
  final name = p.posix.basename(cleaned);
  if (name.isEmpty || name == '/' || name == '.') return 'image';
  return name;
}

String _inlineDisplayName(String mime) {
  final lower = mime.trim().toLowerCase();
  final sub = lower.startsWith('image/') ? lower.substring(6) : lower;
  switch (sub) {
    case 'jpeg':
    case 'jpg':
      return 'inline.jpg';
    case 'png':
      return 'inline.png';
    case 'webp':
      return 'inline.webp';
    case 'gif':
      return 'inline.gif';
    case 'bmp':
      return 'inline.bmp';
    case 'heic':
      return 'inline.heic';
    case 'heif':
      return 'inline.heif';
    default:
      final ext = sub.replaceAll(RegExp(r'[^a-z0-9]'), '');
      return ext.isEmpty ? 'inline-image' : 'inline.$ext';
  }
}

String _inlineDisplayNameFromDataUri(String uri) {
  if (uri.length > 5 && uri.substring(0, 5).toLowerCase() == 'data:') {
    final semi = uri.indexOf(';', 5);
    final comma = uri.indexOf(',', 5);
    var end = uri.length;
    if (semi > 5) end = semi;
    if (comma > 5 && comma < end) end = comma;
    if (end > 5) {
      final mime = uri.substring(5, end).trim();
      if (mime.toLowerCase().startsWith('image/')) {
        return _inlineDisplayName(mime);
      }
    }
  }
  return 'inline-image';
}

/// Encoded (base64) size of one planner video path without reading bytes.
///
/// Remote `http(s)` URLs count 0 (sent by reference). A missing/empty/`
/// malformed video records a `video_unreadable` issue and throws
/// [InlineMediaUnreadableException] so the transport never sends a text-only
/// request pretending the video was seen.
Future<int> _videoEncodedBytes(
  String path, {
  required String Function(String path) fixPath,
  required int messageIndex,
  required _PlanStats stats,
}) async {
  final lower = path.toLowerCase();
  if (lower.startsWith('http://') || lower.startsWith('https://')) return 0;
  if (lower.startsWith('data:')) {
    final comma = path.indexOf(',');
    final header = comma >= 0 ? path.substring(0, comma).toLowerCase() : '';
    final length = comma >= 0 ? path.length - comma - 1 : 0;
    if (comma < 0 || !header.endsWith(';base64') || length <= 0) {
      stats.issues.add(
        VisionImageIssue(
          code: 'video_unreadable',
          name: _basename(path),
          detail: 'Malformed video data URI.',
          messageIndex: messageIndex,
        ),
      );
      throw InlineMediaUnreadableException(_basename(path));
    }
    return length;
  }
  try {
    final fixed = _fixPath(path, fixPath);
    final stat = await File(fixed).stat();
    if (stat.type != FileSystemEntityType.file || stat.size <= 0) {
      throw const FileSystemException('Video attachment is missing or empty.');
    }
    return base64EncodedLength(stat.size);
  } catch (_) {
    stats.issues.add(
      VisionImageIssue(
        code: 'video_unreadable',
        name: _basename(path),
        detail: 'The video file does not exist or is not readable.',
        messageIndex: messageIndex,
      ),
    );
    throw InlineMediaUnreadableException(_basename(path));
  }
}

String _videoMimeForPath(String path) {
  final lower = path.toLowerCase();
  if (lower.startsWith('data:video/')) {
    final semi = lower.indexOf(';');
    if (semi > 5) return lower.substring(5, semi);
    return 'video/mp4';
  }
  if (lower.endsWith('.mp4')) return 'video/mp4';
  if (lower.endsWith('.mpeg') || lower.endsWith('.mpg')) return 'video/mpeg';
  if (lower.endsWith('.mov')) return 'video/quicktime';
  if (lower.endsWith('.avi')) return 'video/x-msvideo';
  if (lower.endsWith('.mkv')) return 'video/x-matroska';
  if (lower.endsWith('.flv')) return 'video/x-flv';
  if (lower.endsWith('.wmv')) return 'video/x-ms-wmv';
  if (lower.endsWith('.webm')) return 'video/webm';
  if (lower.endsWith('.3gp') || lower.endsWith('.3gpp')) return 'video/3gpp';
  if (lower.endsWith('.m4v')) return 'video/x-m4v';
  return '';
}

String _appendPlaceholder(String text, String placeholder) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return placeholder;
  return '$trimmed\n$placeholder';
}
