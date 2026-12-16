// Shared size estimation for base64 image payloads returned by MCP tools.
//
// Kept separate from [McpToolService] so the tool-result flattener and
// [McpScreenshotStore] agree on "too large" without a second 12 MB constant
// (plan: OmniChat 圖片正規化管線優化計畫.md §E).

/// Approximate decoded size of a base64 payload without decoding it.
///
/// Trim-only and allocation-free: a base64 string with embedded newlines is
/// over-estimated (each newline counts as a base64 character), never
/// under-estimated, so the check is a safe upper bound.
int approxBase64Bytes(String base64) {
  final trimmed = base64.trim();
  if (trimmed.isEmpty) return 0;
  var padding = 0;
  if (trimmed.endsWith('==')) {
    padding = 2;
  } else if (trimmed.endsWith('=')) {
    padding = 1;
  }
  final size = (trimmed.length * 3) ~/ 4 - padding;
  return size < 0 ? 0 : size;
}

/// Rounded-up megabyte label for model-facing text (`~13 MB` for 12 MB + 1 B).
int approxMegabyteCeiling(int bytes) =>
    bytes <= 0 ? 0 : (bytes + 1024 * 1024 - 1) ~/ (1024 * 1024);
