// Shared inline-media budget for a single chat request body.
//
// Single source of truth for the encoded (base64) size one request may spend
// on inline media. The 32 MiB JSON body ceiling in [ApiRequestEncoding] is the
// real local limit (mobile memory), so inline media is capped at 24 MiB and
// the remaining 8 MiB is reserved for instructions / history / tool schemas.
//
// Consumers:
//   - `ResponsesMediaInput` inline audio (Responses Astra).
//   - `VisionRequestImagePlanner` Gemini / OpenAI-chat inline video (videos
//     are charged first, images receive the remainder).
//   - `ChatActions` preflight gate (same formula; planner is the backstop).
//
// Pure Dart (dart:io only) so it can be unit-tested without Flutter bindings.

import 'dart:io';

import 'api_request_encoding.dart';

/// Encoded (base64) inline media ceiling for one chat request (24 MiB).
///
/// Equal to [ApiRequestEncoding.defaultMaxJsonBodyBytes] minus 8 MiB
/// headroom; tests pin both the value and the headroom relationship.
const int inlineMediaBudgetBytes =
    ApiRequestEncoding.defaultMaxJsonBodyBytes - 8 * 1024 * 1024;

/// Responses inline-audio alias. Deliberately the same number as
/// [inlineMediaBudgetBytes] — do not introduce a second cap.
const int inlineAudioBudgetBytes = inlineMediaBudgetBytes;

/// Raised when a same-turn media set exceeds [inlineMediaBudgetBytes].
///
/// [toString] only carries byte counts: file paths, names and base64 payloads
/// must never reach logs or the UI.
class InlineMediaBudgetExceededException implements Exception {
  const InlineMediaBudgetExceededException({
    required this.requiredBytes,
    required this.budgetBytes,
  });

  /// Encoded bytes needed for the media being planned.
  final int requiredBytes;

  /// Encoded bytes still available in this request.
  final int budgetBytes;

  /// Stable wire/log code for this failure.
  String get code => 'inline_media_too_large';

  @override
  String toString() =>
      'InlineMediaBudgetExceededException: requires $requiredBytes encoded '
      'bytes, budget is $budgetBytes encoded bytes';
}

/// Raised when a planner video attachment cannot be read (missing, empty,
/// directory, or malformed `data:video/...` URI).
///
/// `toString` never includes the file path or base64 payload.
class InlineMediaUnreadableException implements Exception {
  const InlineMediaUnreadableException(
    this.name, {
    this.code = 'video_unreadable',
  });

  /// Display basename only (never a full path).
  final String name;

  /// Stable code recorded in planner issues / mapped by the UI.
  final String code;

  @override
  String toString() => 'InlineMediaUnreadableException($code): $name';
}

/// Base64 length (including `=` padding) of [rawBytes] bytes.
int inlineMediaEncodedLength(int rawBytes) => ((rawBytes + 2) ~/ 3) * 4;

/// Base64 payload length of a `data:` URI, or 0 when it has no `;base64,`
/// marker (the caller decides whether that is an error).
int dataUriBase64PayloadLength(String uri) {
  final comma = uri.indexOf(',');
  if (comma < 0) return 0;
  final header = uri.substring(0, comma).toLowerCase();
  if (!header.endsWith(';base64')) return 0;
  return uri.length - comma - 1;
}

/// Encoded length of one media path without reading its bytes.
///
/// - `http(s)` URLs: 0 (sent by reference, no inline payload).
/// - `data:` URIs: base64 payload length (0 when malformed).
/// - Local files: base64 length of `stat.size` via `stat` only.
///
/// Throws [FileSystemException] when a local path is missing, not a regular
/// file, or empty; callers decide whether that is a typed media error.
Future<int> mediaEncodedBytesForPath(
  String path, {
  String Function(String path)? fixPath,
}) async {
  final trimmed = path.trim();
  if (trimmed.isEmpty) return 0;
  final lower = trimmed.toLowerCase();
  if (lower.startsWith('http://') || lower.startsWith('https://')) return 0;
  if (lower.startsWith('data:')) return dataUriBase64PayloadLength(trimmed);
  final fixed = fixPath != null ? fixPath(trimmed) : trimmed;
  final stat = await File(fixed).stat();
  if (stat.type != FileSystemEntityType.file || stat.size <= 0) {
    throw FileSystemException('Media attachment is missing or empty.', trimmed);
  }
  return inlineMediaEncodedLength(stat.size);
}
