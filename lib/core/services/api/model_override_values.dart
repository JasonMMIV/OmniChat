// Shared readers for `ProviderConfig.modelOverrides` values.
//
// Both `ChatApiService` and `GeminiImageGeneration` need the upstream model id,
// the custom header list and the custom body map. Keeping one implementation
// avoids the two transports drifting on parsing rules.

import 'dart:convert';

import '../../providers/settings_provider.dart';
import 'opencode.dart';

/// Resolve the upstream/vendor model id for a logical model key.
String resolveApiModelId(ProviderConfig cfg, String modelId) {
  var resolved = modelId;
  try {
    final ov = cfg.modelOverrides[modelId];
    if (ov is Map<String, dynamic>) {
      final raw = (ov['apiModelId'] ?? ov['api_model_id'])?.toString().trim();
      if (raw != null && raw.isNotEmpty) {
        resolved = raw;
      }
    }
  } catch (_) {}
  return isOpenCodeBaseUrl(cfg.baseUrl)
      ? normalizeOpenCodeModelId(resolved)
      : resolved;
}

/// Per-model custom headers. [aihubmixAppCode] is supplied by the caller only
/// when the provider opted into the promo header.
Map<String, String> resolveCustomHeaders(
  ProviderConfig cfg,
  String modelId, {
  String? aihubmixAppCode,
}) {
  final ov = cfg.modelOverrides[modelId];
  final out = <String, String>{};
  if (aihubmixAppCode != null && aihubmixAppCode.isNotEmpty) {
    out['APP-Code'] = aihubmixAppCode;
  }
  if (ov is! Map) return out;
  final list = ov['headers'];
  if (list is! List) return out;
  for (final e in list) {
    if (e is Map) {
      final name = (e['name'] ?? e['key'] ?? '').toString().trim();
      final value = (e['value'] ?? '').toString();
      if (name.isNotEmpty) out[name] = value;
    }
  }
  return out;
}

/// Per-model custom body entries, parsed with [parseModelOverrideValue].
Map<String, dynamic> resolveCustomBody(ProviderConfig cfg, String modelId) {
  final ov = cfg.modelOverrides[modelId];
  final out = <String, dynamic>{};
  if (ov is! Map) return out;
  final list = ov['body'];
  if (list is! List) return out;
  for (final e in list) {
    if (e is Map) {
      final key = (e['key'] ?? e['name'] ?? '').toString().trim();
      final val = (e['value'] ?? '').toString();
      if (key.isNotEmpty) out[key] = parseModelOverrideValue(val);
    }
  }
  return out;
}

/// The model-detail sheet stores body values as strings; coerce the same
/// primitives/JSON shapes for every transport.
dynamic parseModelOverrideValue(String value) {
  final s = value.trim();
  if (s.isEmpty) return s;
  if (s == 'true') return true;
  if (s == 'false') return false;
  if (s == 'null') return null;
  final i = int.tryParse(s);
  if (i != null) return i;
  final d = double.tryParse(s);
  if (d != null) return d;
  if ((s.startsWith('{') && s.endsWith('}')) ||
      (s.startsWith('[') && s.endsWith(']'))) {
    try {
      return jsonDecode(s);
    } catch (_) {}
  }
  return value;
}
