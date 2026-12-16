// Single-pass JSON → UTF-8 request body encoding for chat/utility requests.
//
// Why this exists (plan: OmniChat 圖片正規化管線優化計畫.md §B):
//   - `jsonEncode(body)` allocates the whole UTF-16 JSON string first and only
//     then encodes it to UTF-8, doubling the peak body copy for large payloads
//     (base64 images, tool schemas, long histories).
//   - The image planner only accounts for image / native-input base64 bytes.
//     Text, system prompts and tool schemas have no final ceiling, so a runaway
//     request could only fail at the provider with an opaque 413.
//
// `JsonUtf8Encoder().convert` writes UTF-8 directly from the object graph. The
// returned `List<int>` is a `Uint8List` in the SDK; the `is Uint8List` fast
// path avoids copying the whole body again.
//
// The exception message deliberately contains only byte counts: callers must
// never surface body text, base64, file paths or prompts through it.

import 'dart:convert';
import 'dart:typed_data';

/// Central JSON→UTF-8 body encoder with a hard size ceiling.
abstract final class ApiRequestEncoding {
  ApiRequestEncoding._();

  /// Last-line-of-defense cap for one JSON request body (32 MiB).
  ///
  /// The image planner's per-request base64 budget still applies; this ceiling
  /// only guards the parts the planner does not count (text, schemas, tool
  /// results). Deliberately not 256 MiB — mobile devices cannot afford it.
  static const int defaultMaxJsonBodyBytes = 32 * 1024 * 1024;

  /// Stateless and reusable; avoids allocating one encoder per request.
  static final JsonUtf8Encoder _encoder = JsonUtf8Encoder();

  /// Encodes [body] directly to UTF-8 bytes without an intermediate JSON string.
  ///
  /// Throws [ApiRequestTooLargeException] when the encoded body exceeds
  /// [maxBodyBytes]. Never includes the body in the exception.
  static Uint8List encodeJsonBody(
    Object? body, {
    int maxBodyBytes = defaultMaxJsonBodyBytes,
  }) {
    final encoded = _encoder.convert(body);
    final bytes = encoded is Uint8List ? encoded : Uint8List.fromList(encoded);
    if (bytes.length > maxBodyBytes) {
      throw ApiRequestTooLargeException(bytes.length, maxBodyBytes);
    }
    return bytes;
  }
}

/// Raised before any bytes hit the wire when a JSON body exceeds the ceiling.
///
/// [StreamRetryPolicy.classify] treats it as terminal (unknown exception), and
/// `ChatActions._handleStreamError` shows a short localized message instead of
/// `toString()`, so the counts below never reach the user.
class ApiRequestTooLargeException implements Exception {
  const ApiRequestTooLargeException(this.actualBytes, this.limitBytes);

  final int actualBytes;
  final int limitBytes;

  @override
  String toString() =>
      'ApiRequestTooLargeException: request body is $actualBytes bytes, '
      'limit is $limitBytes bytes';
}
