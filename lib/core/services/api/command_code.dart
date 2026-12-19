// Command Code (Provider API) wire helpers.
//
// Command Code requires a stable per-conversation session id on inference
// requests (`/chat/completions`, `/responses`, `/messages`). The API checks
// `CommandCode-Session-Id` first; the value is opaque printable ASCII
// (1..256 chars). The conversation id is the natural source. When no
// conversation id is available (title generation, OCR, ...), fall back to a
// deterministic id instead of a random one so provider-side attribution and
// prompt-cache prefixes stay stable across equivalent requests.
//
// The `/models` payload carries `supported_endpoints` per model (e.g.
// `/messages` only for Claude models). Model lists filter by the provider's
// active transport so unsupported models are not offered.

import '../auth/oauth_pkce.dart';

/// Official Command Code Provider API base URL.
const String kCommandCodeBaseUrl = 'https://api.commandcode.ai/provider/v1';

/// Header Command Code checks first for session attribution.
const String kCommandCodeSessionHeader = 'CommandCode-Session-Id';

/// Exact-host match only: `api.commandcode.ai` is the Command Code Provider
/// API. Lookalike hosts (`api.commandcode.ai.example.com`,
/// `fakeapi.commandcode.ai`) must never receive the conversation id.
bool isCommandCodeBaseUrl(String baseUrl) {
  final raw = baseUrl.trim();
  if (raw.isEmpty) return false;
  var uri = Uri.tryParse(raw);
  // The provider form accepts free text; tolerate a missing scheme so
  // `api.commandcode.ai/provider/v1` is treated the same as its https form.
  if (uri == null || uri.host.isEmpty) {
    uri = Uri.tryParse('https://$raw');
  }
  return uri != null && uri.host.toLowerCase() == 'api.commandcode.ai';
}

/// Normalized endpoint path for `supported_endpoints` comparisons
/// (`/messages`, `/chat/completions`, `/responses`).
String _normalizeCommandCodeEndpoint(String raw) {
  var path = raw.trim().toLowerCase();
  if (path.isEmpty) return '';
  final uri = Uri.tryParse(path);
  if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
    path = uri.path;
  }
  if (path.isEmpty) return '';
  if (!path.startsWith('/')) path = '/$path';
  while (path.length > 1 && path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  return path;
}

/// Whether a Command Code `/models` row advertises [endpoint] (e.g.
/// `/chat/completions`, `/responses`, `/messages`).
///
/// Rows whose `supported_endpoints` is missing, empty, or has no parseable
/// string entries fail open so older payloads and unrecognized responses are
/// never hidden.
bool commandCodeModelSupportsEndpoint(
  Map<String, dynamic> row,
  String endpoint,
) {
  final rawEndpoints = row['supported_endpoints'];
  if (rawEndpoints is! List) return true;
  final wanted = _normalizeCommandCodeEndpoint(endpoint);
  if (wanted.isEmpty) return true;
  var foundAny = false;
  for (final entry in rawEndpoints) {
    if (entry is! String) continue;
    final normalized = _normalizeCommandCodeEndpoint(entry);
    if (normalized.isEmpty) continue;
    foundAny = true;
    if (normalized == wanted || normalized.endsWith(wanted)) return true;
  }
  return !foundAny;
}

bool _isValidCommandCodeSessionId(String value) {
  if (value.isEmpty || value.length > 256) return false;
  final lower = value.toLowerCase();
  if (lower == 'null' || lower == 'undefined') return false;
  for (final unit in value.codeUnits) {
    if (unit < 0x20 || unit > 0x7e) return false;
  }
  return true;
}

/// Stable session id for one conversation.
///
/// Priority: explicit conversation id -> caller session id -> request id ->
/// deterministic uuid derived from the provider identity. Candidates the API
/// rejects (empty, >256 chars, non-printable ASCII, `null`/`undefined`) are
/// skipped. The last fallback is intentionally not random (the project contract
/// is "never random").
String resolveCommandCodeSessionId({
  required String providerId,
  required String baseUrl,
  String? conversationId,
  String? sessionId,
  String? requestId,
}) {
  for (final candidate in <String?>[conversationId, sessionId, requestId]) {
    final value = (candidate ?? '').trim();
    if (_isValidCommandCodeSessionId(value)) return value;
  }
  return oauthStableUuid('commandcode:$providerId:$baseUrl');
}

Map<String, String> commandCodeSessionHeaders({
  required String providerId,
  required String baseUrl,
  String? conversationId,
  String? sessionId,
  String? requestId,
}) {
  return <String, String>{
    kCommandCodeSessionHeader: resolveCommandCodeSessionId(
      providerId: providerId,
      baseUrl: baseUrl,
      conversationId: conversationId,
      sessionId: sessionId,
      requestId: requestId,
    ),
  };
}
