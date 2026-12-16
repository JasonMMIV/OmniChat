// Tool-result image planning (file_view_image Stage 2).
//
// The persisted tool result carries `[image:<absolute-path>]` markers. At send
// time this module (skipping generate_image / spawn_subagent results, which
// stay text-only until the model explicitly calls file_view_image):
//   1. extracts markers from role:'tool' messages (newest-first, bounded),
//   2. validates the path against the workspace / session-outputs / MCP cache
//      roots or an explicitly trusted path,
//   3. decodes + downscales + re-encodes the image,
//   4. returns a per-message plan the transports turn into native vision
//      parts.
//
// No bytes are persisted here. A missing/unreadable/oversized image degrades
// to the original text marker, never to a failed turn.

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../../../utils/markdown_media_sanitizer.dart';
import 'vision_image_codec.dart';
import 'tool_image_send_status.dart';

export 'tool_image_codec.dart' show ToolImageEncoded, ToolImageTarget;
export 'tool_image_send_status.dart'
    show
        ToolImageSendState,
        ToolImageSendStatus,
        shouldRetryToolImagesWithoutImages;

/// Raw marker extracted from a tool result.
class ToolImageMarker {
  const ToolImageMarker({
    required this.path,
    required this.start,
    required this.end,
    required this.raw,
  });

  final String path;
  final int start;
  final int end;
  final String raw;
}

/// One validated image ready for a transport encoder.
class ToolImagePayload {
  const ToolImagePayload({
    required this.path,
    required this.encoded,
    required this.displayName,
  });

  /// Canonical absolute path on disk.
  final String path;
  final VisionImageEncoded encoded;

  /// Unique per `functionResponse` (Gemini); also useful for diagnostics.
  final String displayName;

  String get mime => encoded.mime;
  Uint8List get bytes => encoded.bytes;
  int get width => encoded.width;
  int get height => encoded.height;
}

/// Non-fatal image failure. These are logged and the marker stays as text.
class ToolImageError {
  const ToolImageError(this.code, this.path, [this.detail = '']);

  final String code;
  final String path;
  final String detail;

  @override
  String toString() => 'ToolImageError($code, $path): $detail';
}

/// Per-message result: cleaned text + attached images.
class ToolImageResolution {
  const ToolImageResolution({
    required this.cleanText,
    this.images = const <ToolImagePayload>[],
    this.errors = const <ToolImageError>[],
  });

  final String cleanText;
  final List<ToolImagePayload> images;
  final List<ToolImageError> errors;
}

/// Caller-supplied policy (workspace root + global enable flag).
class ToolImagePolicy {
  ToolImagePolicy({
    this.workspaceRoot,
    this.enabled = true,
    this.extraAllowedRoots = const <String>[],
    this.maxRawBytes = VisionImageCodec.defaultMaxRawBytes,
  });

  final String? workspaceRoot;
  final bool enabled;
  final List<String> extraAllowedRoots;
  final int maxRawBytes;

  /// Run-scoped memory of a provider that rejected tool-result images. The
  /// policy object is shared by every agent round in one generation, so a
  /// relay that always rejects images pays for the 400 fallback once per run,
  /// not once per tool round. A new user turn creates a new policy.
  bool _providerRejectedThisRun = false;
  bool get providerRejectedThisRun => _providerRejectedThisRun;

  void markProviderRejected() {
    _providerRejectedThisRun = true;
  }

  /// Resolves the Flutter-owned directories (session outputs + MCP screenshot
  /// cache) and the trusted-path ledger into a pure-Dart policy.
  ResolvedToolImagePolicy resolve({
    Iterable<String> systemRoots = const <String>[],
    Iterable<String> trustedPaths = const <String>[],
  }) {
    final roots = <String>[
      if (workspaceRoot != null && workspaceRoot!.trim().isNotEmpty)
        workspaceRoot!,
      ...extraAllowedRoots,
      ...systemRoots,
    ];
    return ResolvedToolImagePolicy(
      allowedRoots: <String>[
        for (final root in roots)
          if (root.trim().isNotEmpty) _normalize(root),
      ],
      trustedPaths: <String>{
        for (final path in trustedPaths)
          if (path.trim().isNotEmpty) _normalize(path),
      },
      enabled: enabled,
      maxRawBytes: maxRawBytes,
    );
  }
}

/// Pure-Dart policy after path-directory resolution.
class ResolvedToolImagePolicy {
  const ResolvedToolImagePolicy({
    required this.allowedRoots,
    this.trustedPaths = const <String>{},
    this.enabled = true,
    this.maxRawBytes = VisionImageCodec.defaultMaxRawBytes,
  });

  final List<String> allowedRoots;
  final Set<String> trustedPaths;
  final bool enabled;
  final int maxRawBytes;

  /// Root-based allowance (workspace / session outputs / MCP cache). The
  /// caller must pass the **canonical** path so a symlink cannot smuggle a
  /// target outside the root.
  bool allowsRoot(String path) {
    final normalized = _normalize(path);
    for (final root in allowedRoots) {
      if (_isWithin(root, normalized)) return true;
    }
    return false;
  }

  /// Explicitly approved paths. This is the in-memory ledger only; persisted
  /// tool-event extras must never grant an outside path (imported backups are
  /// untrusted).
  bool allowsTrusted(String path) => trustedPaths.contains(_normalize(path));

  bool allows(String path) => allowsRoot(path) || allowsTrusted(path);
}

/// The complete send-time image plan.
class ToolImagePlan {
  const ToolImagePlan({
    this.byMessageIndex = const <int, ToolImageResolution>{},
    this.tailUserImages = const <ToolImagePayload>[],
    this.totalImages = 0,
    this.totalBase64Bytes = 0,
    this.errors = const <ToolImageError>[],
    this.statusesByToolCallId = const <String, ToolImageSendStatus>{},
  });

  static const ToolImagePlan empty = ToolImagePlan();

  /// Native transports (Claude / Responses / Gemini) read this by message index.
  final Map<int, ToolImageResolution> byMessageIndex;

  /// Chat Completions appends these after the final consecutive tool group.
  final List<ToolImagePayload> tailUserImages;

  final int totalImages;

  /// Sum of base64-encoded lengths of every attached tool image (the wire
  /// payload the request budget is measured against).
  final int totalBase64Bytes;
  final List<ToolImageError> errors;

  /// Per-tool-call send outcome. Unlike [byMessageIndex] this is populated even
  /// when no image can be sent (setting off / model without image input /
  /// transport unsupported), so the card can explain why the thumbnail was
  /// not seen by the model.
  final Map<String, ToolImageSendStatus> statusesByToolCallId;

  bool get isEmpty => totalImages == 0;

  /// Status-only plans scan history without a file cap. Bound the number of
  /// cards rewritten per round so a long conversation cannot trigger hundreds
  /// of DB writes/notifications on every agent round.
  static const int maxStatusMessages = 32;

  static Future<ToolImagePlan> build({
    required List<Map<String, dynamic>> messages,
    required ResolvedToolImagePolicy policy,
    required VisionImageTarget target,
    required bool canImageInput,
    VisionImageCodec codec = const VisionImageCodec(),
    int? maxTotalBase64Bytes,
    int? maxImages,
  }) async {
    if (messages.isEmpty) return ToolImagePlan.empty;

    final skipState = !policy.enabled
        ? ToolImageSendState.settingOff
        : (!canImageInput ? ToolImageSendState.modelUnsupported : null);
    final targetCap = target == VisionImageTarget.openAiChat ? 4 : 8;
    final maxPerRequest = maxImages == null
        ? targetCap
        : math.min(targetCap, math.max(0, maxImages));
    const maxPerMessage = 4;
    final byMessageIndex = <int, ToolImageResolution>{};
    final tailImages = <ToolImagePayload>[];
    final allErrors = <ToolImageError>[];
    final seenPaths = <String>{};
    final statusesByToolCallId = <String, ToolImageSendStatus>{};
    var totalImages = 0;
    var totalBase64Bytes = 0;
    var budgetExhausted = false;
    var hitLimit = false;
    var statusCount = 0;

    // For the Chat Completions synthetic-user path only the final consecutive
    // tool group is eligible. Earlier groups stay as text markers so replaying
    // a long history does not inject a user turn per tool round.
    var tailStart = messages.length;
    if (target == VisionImageTarget.openAiChat) {
      if (skipState != null) {
        // Nothing will be sent, so scan every marker-bearing tool message to
        // explain why. The tail-group restriction only applies to actual
        // image injection.
        tailStart = 0;
      } else {
        while (tailStart > 0 &&
            (messages[tailStart - 1]['role'] ?? '').toString() == 'tool') {
          tailStart--;
        }
        if (tailStart == messages.length) return ToolImagePlan.empty;
      }
    }

    for (var i = messages.length - 1; i >= 0; i--) {
      if (skipState == null &&
          (totalImages >= maxPerRequest || budgetExhausted)) {
        hitLimit = true;
        break;
      }
      final message = messages[i];
      if ((message['role'] ?? '').toString() != 'tool') continue;
      if (target == VisionImageTarget.openAiChat && i < tailStart) continue;
      if (_skipsAutoAttach(message)) continue;

      final text = _toolContent(message);
      if (text.isEmpty) continue;
      final markers = extractMarkers(text);
      if (markers.isEmpty) continue;

      final toolCallId = (message['tool_call_id'] ?? '').toString().trim();
      if (skipState != null) {
        if (toolCallId.isNotEmpty) {
          statusesByToolCallId[toolCallId] = ToolImageSendStatus(
            toolCallId: toolCallId,
            state: skipState,
          );
          statusCount++;
        }
        if (statusCount >= maxStatusMessages) break;
        continue;
      }

      final messageImages = <ToolImagePayload>[];
      final messageErrors = <ToolImageError>[];
      final attachedMarkers = <ToolImageMarker>[];
      var budgetHitOnMessage = false;

      for (final marker in markers) {
        if (messageImages.length >= maxPerMessage ||
            totalImages >= maxPerRequest) {
          break;
        }
        if (maxTotalBase64Bytes != null &&
            totalBase64Bytes >= maxTotalBase64Bytes) {
          budgetHitOnMessage = true;
          budgetExhausted = true;
          break;
        }
        final rawPath = marker.path.trim();
        final canonical = await _canonicalExistingFile(rawPath);
        if (canonical == null) {
          final error = ToolImageError(
            'image_not_found',
            rawPath,
            'The image file does not exist or is not readable.',
          );
          messageErrors.add(error);
          allErrors.add(error);
          continue;
        }

        final normalizedCanonical = _normalize(canonical);
        if (!_isAllowed(
          policy: policy,
          canonical: normalizedCanonical,
          raw: rawPath,
        )) {
          final error = ToolImageError(
            'image_outside_workspace',
            canonical,
            'The image path is outside the allowed roots.',
          );
          messageErrors.add(error);
          allErrors.add(error);
          continue;
        }

        // Duplicate marker whose earlier occurrence was successfully
        // attached: remove the duplicate text marker instead of sending the
        // same image twice. Crucially, `seenPaths` is only populated after a
        // successful attach below — a failed first occurrence must not erase
        // the marker or suppress a retry.
        if (seenPaths.contains(normalizedCanonical)) {
          attachedMarkers.add(marker);
          continue;
        }

        final expectedSha = _shaFor(message, rawPath, normalizedCanonical);
        if (expectedSha != null && expectedSha.isNotEmpty) {
          try {
            final actual = sha256
                .convert(await File(canonical).readAsBytes())
                .toString();
            if (actual != expectedSha) {
              final error = ToolImageError(
                'image_changed',
                canonical,
                'The file changed after the tool read it.',
              );
              messageErrors.add(error);
              allErrors.add(error);
              continue;
            }
          } catch (_) {
            final error = ToolImageError(
              'image_not_found',
              canonical,
              'The image file could not be read for verification.',
            );
            messageErrors.add(error);
            allErrors.add(error);
            continue;
          }
        }

        try {
          final encoded = await codec.normalizeFile(
            path: canonical,
            target: target,
            profile: VisionImageProfile.tool,
            maxRawBytesOverride: policy.maxRawBytes,
          );
          final encodedBase64 = base64EncodedLength(encoded.bytes.length);
          if (maxTotalBase64Bytes != null &&
              totalBase64Bytes + encodedBase64 > maxTotalBase64Bytes) {
            budgetHitOnMessage = true;
            budgetExhausted = true;
            break;
          }
          messageImages.add(
            ToolImagePayload(
              path: canonical,
              encoded: encoded,
              displayName:
                  'image_${messageImages.length}.${_extensionFor(encoded.mime)}',
            ),
          );
          seenPaths.add(normalizedCanonical);
          attachedMarkers.add(marker);
          totalImages++;
          totalBase64Bytes += encodedBase64;
        } on VisionImageCodecException catch (e) {
          final error = ToolImageError(e.code, canonical, e.message);
          messageErrors.add(error);
          allErrors.add(error);
        } catch (_) {
          final error = ToolImageError(
            'image_decode_failed',
            canonical,
            'The image could not be decoded.',
          );
          messageErrors.add(error);
          allErrors.add(error);
        }
      }

      if (toolCallId.isNotEmpty) {
        if (messageImages.isNotEmpty) {
          statusesByToolCallId[toolCallId] = ToolImageSendStatus(
            toolCallId: toolCallId,
            state: ToolImageSendState.attached,
            detail: messageErrors.isEmpty ? null : messageErrors.first.detail,
          );
        } else if (messageErrors.isNotEmpty) {
          final error = messageErrors.first;
          statusesByToolCallId[toolCallId] = ToolImageSendStatus(
            toolCallId: toolCallId,
            state: _stateForError(error.code),
            detail: error.detail,
          );
        } else if (attachedMarkers.isNotEmpty) {
          statusesByToolCallId[toolCallId] = ToolImageSendStatus(
            toolCallId: toolCallId,
            state: ToolImageSendState.attached,
          );
        } else if (budgetHitOnMessage) {
          statusesByToolCallId[toolCallId] = ToolImageSendStatus(
            toolCallId: toolCallId,
            state: ToolImageSendState.limitReached,
            detail: 'The request image budget was exceeded.',
          );
        }
      }

      if (messageImages.isEmpty) continue;

      if (target == VisionImageTarget.openAiChat) {
        tailImages.addAll(messageImages);
      } else {
        byMessageIndex[i] = ToolImageResolution(
          cleanText: _removeMarkers(text, attachedMarkers),
          images: messageImages,
          errors: messageErrors,
        );
      }
    }

    // The per-request cap stops the reverse scan before older tool results.
    // Mark those as limitReached so a stale `attached` badge cannot claim the
    // model saw an image that this request omitted.
    if (hitLimit && skipState == null) {
      var limitStatusCount = statusesByToolCallId.length;
      for (var i = messages.length - 1; i >= 0; i--) {
        if (target == VisionImageTarget.openAiChat && i < tailStart) continue;
        final message = messages[i];
        if ((message['role'] ?? '').toString() != 'tool') continue;
        if (_skipsAutoAttach(message)) continue;
        final text = _toolContent(message);
        if (text.isEmpty || extractMarkers(text).isEmpty) continue;
        final toolCallId = (message['tool_call_id'] ?? '').toString().trim();
        if (toolCallId.isEmpty ||
            statusesByToolCallId.containsKey(toolCallId)) {
          continue;
        }
        statusesByToolCallId[toolCallId] = ToolImageSendStatus(
          toolCallId: toolCallId,
          state: ToolImageSendState.limitReached,
        );
        limitStatusCount++;
        if (limitStatusCount >= maxStatusMessages) break;
      }
    }

    return ToolImagePlan(
      byMessageIndex: byMessageIndex,
      tailUserImages: tailImages,
      totalImages: totalImages,
      totalBase64Bytes: totalBase64Bytes,
      errors: allErrors,
      statusesByToolCallId: statusesByToolCallId,
    );
  }

  /// Build a status-only plan for a request where image injection is not even
  /// attempted (e.g. an unsupported transport). Scans markers but never
  /// touches the filesystem.
  static ToolImagePlan skipped({
    required List<Map<String, dynamic>> messages,
    required ToolImageSendState state,
    String? detail,
    bool tailOnly = false,
  }) {
    var start = 0;
    if (tailOnly) {
      start = messages.length;
      while (start > 0 &&
          (messages[start - 1]['role'] ?? '').toString() == 'tool') {
        start--;
      }
      if (start == messages.length) return ToolImagePlan.empty;
    }

    final statuses = <String, ToolImageSendStatus>{};
    var count = 0;
    // Newest-first, matching build(): a capped plan keeps the cards the user
    // is most likely looking at.
    for (var i = messages.length - 1; i >= start; i--) {
      final message = messages[i];
      if ((message['role'] ?? '').toString() != 'tool') continue;
      if (_skipsAutoAttach(message)) continue;
      final text = _toolContent(message);
      if (text.isEmpty || extractMarkers(text).isEmpty) continue;
      final toolCallId = (message['tool_call_id'] ?? '').toString().trim();
      if (toolCallId.isEmpty) continue;
      statuses[toolCallId] = ToolImageSendStatus(
        toolCallId: toolCallId,
        state: state,
        detail: detail,
      );
      count++;
      if (count >= maxStatusMessages) break;
    }
    return ToolImagePlan(statusesByToolCallId: statuses);
  }
}

ToolImageSendState _stateForError(String code) {
  switch (code) {
    case 'image_not_found':
      return ToolImageSendState.notFound;
    case 'image_outside_workspace':
      return ToolImageSendState.outsideWorkspace;
    case 'image_changed':
      return ToolImageSendState.changed;
    case 'image_too_large':
    case 'image_too_many_pixels':
      return ToolImageSendState.tooLarge;
    case 'image_unsupported_format':
      return ToolImageSendState.unsupportedFormat;
    case 'image_decode_failed':
    case 'image_encode_failed':
      return ToolImageSendState.decodeFailed;
    default:
      return ToolImageSendState.unknown;
  }
}

/// Marker pattern used by `file_view_image`, MCP screenshot markers, and the
/// UI-fallback markers on generate_image results (skipped by the planner).
/// Deliberately excludes `]`, CR and LF so a malformed marker cannot swallow
/// the rest of a tool result.
final RegExp _markerPattern = RegExp(r'\[image:([^\]\r\n]+)\]');

/// Extracts local image markers. Remote/data markers stay as text; Stage 2
/// only reads local files that passed the path policy.
List<ToolImageMarker> extractMarkers(String text) {
  final markers = <ToolImageMarker>[];
  for (final match in _markerPattern.allMatches(text)) {
    final rawPath = (match.group(1) ?? '').trim();
    if (rawPath.isEmpty) continue;
    if (rawPath.startsWith('data:')) continue;
    if (rawPath.startsWith('http://') || rawPath.startsWith('https://')) {
      continue;
    }
    // Protocol-relative / UNC paths are network locations. Probing them
    // (existsSync / stat) can stall for the SMB timeout on Windows, so the
    // marker stays plain text and never becomes an eligible tool image.
    if (MarkdownMediaSanitizer.isNetworkShapedPath(rawPath)) continue;
    if (rawPath.startsWith('<') && rawPath.endsWith('>')) continue;
    if (rawPath.contains('\u0000')) continue;
    markers.add(
      ToolImageMarker(
        path: rawPath,
        start: match.start,
        end: match.end,
        raw: match.group(0) ?? '',
      ),
    );
  }
  return markers;
}

/// Tool results whose `[image:]` markers are shown in the UI but must not be
/// auto-attached as vision parts on the next model round. The model still
/// receives the saved path in the tool result JSON and can call
/// `file_view_image` on demand when it actually needs to inspect the image.
const Set<String> _noAutoAttachToolNames = <String>{
  'generate_image',
  'spawn_subagent',
};

bool _skipsAutoAttach(Map<String, dynamic> message) {
  if ((message['role'] ?? '').toString() != 'tool') return false;
  final name = (message['name'] ?? '').toString().trim();
  if (_noAutoAttachToolNames.contains(name)) return true;
  if (name.isNotEmpty) return false;
  // Legacy rows without a tool name: fall back to the result's JSON type.
  final text = _toolContent(message);
  return text.contains('"type":"image_generation"') ||
      text.contains('"type":"subagent_result"');
}

String _toolContent(Map<String, dynamic> message) {
  final content = message['content'];
  if (content is String) return content;
  if (content is List) {
    final buffer = StringBuffer();
    for (final part in content) {
      if (part is String) {
        buffer.write(part);
      } else if (part is Map && part['text'] is String) {
        buffer.write(part['text']);
      }
    }
    return buffer.toString();
  }
  return '';
}

Future<String?> _canonicalExistingFile(String rawPath) async {
  if (rawPath.isEmpty ||
      rawPath.contains('\u0000') ||
      MarkdownMediaSanitizer.isNetworkShapedPath(rawPath)) {
    return null;
  }
  try {
    final file = File(rawPath);
    // Async probes: a misclassified network path must never block the UI
    // isolate (SMB timeouts measured 10-25s on Windows).
    if (!await file.exists()) return null;
    return await file.resolveSymbolicLinks();
  } catch (_) {
    return null;
  }
}

bool _isAllowed({
  required ResolvedToolImagePolicy policy,
  required String canonical,
  required String raw,
}) {
  // Root checks use the canonical target only: a symlink inside the workspace
  // that points outside must be rejected. The raw path is checked only against
  // the in-memory trusted ledger (an explicit user approval), never against a
  // persisted tool-event extra.
  if (policy.allowsRoot(canonical)) return true;
  final normalizedRaw = _normalize(raw);
  return policy.allowsTrusted(normalizedRaw) || policy.allowsTrusted(canonical);
}

String? _shaFor(
  Map<String, dynamic> message,
  String rawPath,
  String canonicalPath,
) {
  final raw = message['_tool_image_sha256'];
  if (raw is String && raw.trim().isNotEmpty) return raw.trim();
  if (raw is Map) {
    final byCanonical = raw[canonicalPath];
    if (byCanonical is String && byCanonical.trim().isNotEmpty) {
      return byCanonical.trim();
    }
    final byRaw = raw[rawPath];
    if (byRaw is String && byRaw.trim().isNotEmpty) return byRaw.trim();
  }
  return null;
}

String _removeMarkers(String text, List<ToolImageMarker> markers) {
  if (markers.isEmpty) return text;
  final sorted = List<ToolImageMarker>.of(markers)
    ..sort((a, b) => b.start.compareTo(a.start));
  var out = text;
  for (final marker in sorted) {
    if (marker.start < 0 || marker.end > out.length) continue;
    var start = marker.start;
    var end = marker.end;
    // If the marker occupied its own line, remove that line (including the
    // following newline). Otherwise remove only the marker span. Never run a
    // global whitespace regex: tool results can carry JSON strings whose
    // embedded newlines/trailing spaces are meaningful.
    final before = start > 0 ? out[start - 1] : '\n';
    final after = end < out.length ? out[end] : '\n';
    final ownLine =
        (before == '\n' || before == '\r') && (after == '\n' || after == '\r');
    if (ownLine) {
      while (start > 0 && (out[start - 1] == ' ' || out[start - 1] == '\t')) {
        start--;
      }
      if (end < out.length) {
        if (after == '\r' && end + 1 < out.length && out[end + 1] == '\n') {
          end += 2;
        } else {
          end += 1;
        }
      }
    }
    out = out.replaceRange(start, end, '');
  }
  return out.trim();
}

String _normalize(String path) {
  final normalized = p.normalize(path.trim()).replaceAll('\\', '/');
  // Windows paths are case-insensitive; the allow-list and ledger both use
  // this comparison form.
  return Platform.isWindows ? normalized.toLowerCase() : normalized;
}

bool _isWithin(String root, String path) {
  if (root.isEmpty) return false;
  final normalizedRoot = root.endsWith('/')
      ? root.substring(0, root.length - 1)
      : root;
  if (normalizedRoot.isEmpty) return false;
  if (Platform.isWindows) {
    final r = normalizedRoot.toLowerCase();
    final candidate = path.toLowerCase();
    return candidate == r || candidate.startsWith('$r/');
  }
  return path == normalizedRoot || path.startsWith('$normalizedRoot/');
}

String _extensionFor(String mime) {
  switch (mime.toLowerCase()) {
    case 'image/jpeg':
    case 'image/jpg':
      return 'jpg';
    case 'image/png':
      return 'png';
    case 'image/webp':
      return 'webp';
    case 'image/gif':
      return 'gif';
    default:
      return 'img';
  }
}
