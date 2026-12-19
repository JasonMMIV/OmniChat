// Gateway `/models` metadata parsing and cache (plan P2-3).
//
// Provider `/models` responses often carry token limits, modalities and
// tool/reasoning hints beyond the model id. This cache keeps only those
// non-sensitive fields, scoped by provider id + normalized base URL + API-key
// fingerprint + proxy settings. Scope misses (credential/endpoint/proxy change)
// simply behave as unknown metadata. Changes in the underlying file are never
// used for UI refresh notifications in this plan.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb, setEquals;

import '../providers/settings_provider.dart';
import '../../utils/app_directories.dart';

/// One raw model entry returned by a provider `/models` endpoint.
class ModelListRow {
  const ModelListRow({required this.id, required this.raw});

  final String id;
  final Map<String, dynamic> raw;

  Map<String, dynamic> get json => raw;
}

/// Metadata parsed from a gateway `/models` row. Each field is nullable:
/// null means the gateway gave no usable value (unknown, never "false").
class ModelListMetadata {
  const ModelListMetadata({
    this.contextWindow,
    this.maxOutput,
    this.inputModalities,
    this.outputModalities,
    this.toolCall,
    this.reasoning,
  });

  final int? contextWindow;
  final int? maxOutput;
  final Set<String>? inputModalities;
  final Set<String>? outputModalities;
  final bool? toolCall;
  final bool? reasoning;

  bool get isEmpty =>
      contextWindow == null &&
      maxOutput == null &&
      inputModalities == null &&
      outputModalities == null &&
      toolCall == null &&
      reasoning == null;

  Map<String, dynamic> toJson() => <String, dynamic>{
    if (contextWindow != null) 'contextWindow': contextWindow,
    if (maxOutput != null) 'maxOutput': maxOutput,
    if (inputModalities != null)
      'inputModalities': (inputModalities!.toList()..sort()),
    if (outputModalities != null)
      'outputModalities': (outputModalities!.toList()..sort()),
    if (toolCall != null) 'toolCall': toolCall,
    if (reasoning != null) 'reasoning': reasoning,
  };

  static ModelListMetadata? fromJson(Map<String, dynamic> json) {
    final contextWindow = _parseTokenLimit(json['contextWindow']);
    final maxOutput = _parseTokenLimit(json['maxOutput']);
    final inputModalities = _parseModalityList(json['inputModalities']);
    final outputModalities = _parseModalityList(json['outputModalities']);
    final toolCall = json['toolCall'] is bool ? json['toolCall'] as bool : null;
    final reasoning = json['reasoning'] is bool
        ? json['reasoning'] as bool
        : null;
    final metadata = ModelListMetadata(
      contextWindow: contextWindow,
      maxOutput: maxOutput,
      inputModalities: inputModalities,
      outputModalities: outputModalities,
      toolCall: toolCall,
      reasoning: reasoning,
    );
    return metadata.isEmpty ? null : metadata;
  }

  @override
  bool operator ==(Object other) {
    if (other is! ModelListMetadata) return false;
    return contextWindow == other.contextWindow &&
        maxOutput == other.maxOutput &&
        setEquals(inputModalities, other.inputModalities) &&
        setEquals(outputModalities, other.outputModalities) &&
        toolCall == other.toolCall &&
        reasoning == other.reasoning;
  }

  @override
  int get hashCode => Object.hash(
    contextWindow,
    maxOutput,
    inputModalities == null ? null : Object.hashAllUnordered(inputModalities!),
    outputModalities == null
        ? null
        : Object.hashAllUnordered(outputModalities!),
    toolCall,
    reasoning,
  );
}

const Set<String> _knownModalities = <String>{
  'text',
  'image',
  'audio',
  'video',
  'pdf',
};

int? _parseTokenLimit(dynamic value) {
  if (value is! num) return null;
  if (!value.isFinite || value <= 0) return null;
  if (value != value.truncateToDouble()) return null;
  return value.toInt();
}

Set<String>? _parseModalityList(dynamic value) {
  if (value is! List) return null;
  final out = <String>{};
  for (final item in value) {
    if (item is! String) continue;
    final lower = item.trim().toLowerCase();
    if (lower.isEmpty) continue;
    final normalized = switch (lower) {
      'file' || 'files' || 'document' || 'documents' => 'pdf',
      _ => lower,
    };
    if (_knownModalities.contains(normalized)) out.add(normalized);
  }
  return out.isEmpty ? null : out;
}

const Set<String> _toolParameterKeys = <String>{
  'tools',
  'tool',
  'tool_choice',
  'tool_use',
  'tool_calling',
  'function_calling',
  'function_call',
  'functions',
  'parallel_tool_calls',
};

const Set<String> _reasoningParameterKeys = <String>{
  'reasoning',
  'reasoning_effort',
  'include_reasoning',
  'reasoning_content',
  'reasoning_details',
  'thinking',
};

bool? _capabilityBoolFromMap(dynamic capabilities, Set<String> keys) {
  if (capabilities is! Map) return null;
  for (final key in keys) {
    final value = capabilities[key];
    if (value is bool) return value;
  }
  return null;
}

List<String>? _parameterNames(dynamic parameters) {
  if (parameters is List) {
    return <String>[
      for (final value in parameters)
        if (value is String && value.trim().isNotEmpty)
          value.trim().toLowerCase(),
    ];
  }
  if (parameters is Map) {
    return <String>[
      for (final entry in parameters.entries)
        if (entry.value == true &&
            entry.key is String &&
            (entry.key as String).trim().isNotEmpty)
          (entry.key as String).trim().toLowerCase(),
    ];
  }
  return null;
}

bool? _capabilityFromParameters(dynamic parameters, Set<String> keys) {
  final names = _parameterNames(parameters);
  if (names == null || names.isEmpty) return null;
  return names.any(keys.contains);
}

/// Parse gateway metadata from a raw `/models` row.
///
/// Supported shapes:
/// - OpenRouter: `context_length`, `top_provider.max_completion_tokens`,
///   `architecture.input_modalities` / `output_modalities`,
///   `supported_parameters`.
/// - Vercel AI Gateway and generic OpenAI-compatible gateways:
///   `context_window` / `context_length` / `max_input_tokens`,
///   `max_output_tokens` / `max_completion_tokens`,
///   `modalities` / `input_modalities` / `output_modalities`,
///   `capabilities` / `supported_parameters`.
///
/// Types are checked strictly; malformed values are ignored. Pricing,
/// descriptions, families and raw model objects are deliberately never
/// cached.
ModelListMetadata? parseModelListMetadata(
  Map<String, dynamic> raw, {
  String? host,
}) {
  final topProvider = raw['top_provider'];
  final architecture = raw['architecture'];

  final contextWindow =
      _parseTokenLimit(raw['context_length']) ??
      _parseTokenLimit(raw['context_window']) ??
      _parseTokenLimit(raw['max_input_tokens']);
  final maxOutput =
      _parseTokenLimit(
        topProvider is Map ? topProvider['max_completion_tokens'] : null,
      ) ??
      _parseTokenLimit(raw['max_output_tokens']) ??
      _parseTokenLimit(raw['max_completion_tokens']);

  final modalitiesField = raw['modalities'];
  Set<String>? inputModalities = _parseModalityList(raw['input_modalities']);
  inputModalities ??= _parseModalityList(
    architecture is Map ? architecture['input_modalities'] : null,
  );
  if (inputModalities == null && modalitiesField is Map) {
    inputModalities = _parseModalityList(modalitiesField['input']);
  } else if (inputModalities == null && modalitiesField is List) {
    inputModalities = _parseModalityList(modalitiesField);
  }

  Set<String>? outputModalities = _parseModalityList(raw['output_modalities']);
  outputModalities ??= _parseModalityList(
    architecture is Map ? architecture['output_modalities'] : null,
  );
  if (outputModalities == null && modalitiesField is Map) {
    outputModalities = _parseModalityList(modalitiesField['output']);
  }

  final capabilities = raw['capabilities'];
  final supportedParameters = raw['supported_parameters'];

  bool? toolCall = _capabilityBoolFromMap(capabilities, const <String>{
    'tool_call',
    'toolCall',
    'tools',
    'tool',
    'tool_use',
    'function_calling',
    'functionCalling',
    'functions',
  });
  toolCall ??= _capabilityFromParameters(capabilities, _toolParameterKeys);
  toolCall ??= _capabilityFromParameters(
    supportedParameters,
    _toolParameterKeys,
  );

  bool? reasoning =
      _capabilityBoolFromMap(capabilities, const <String>{
        'reasoning',
        'thinking',
        'reasoning_supported',
        'reasoningSupported',
      }) ??
      _capabilityFromParameters(capabilities, _reasoningParameterKeys) ??
      _capabilityFromParameters(supportedParameters, _reasoningParameterKeys);

  final metadata = ModelListMetadata(
    contextWindow: contextWindow,
    maxOutput: maxOutput,
    inputModalities: inputModalities,
    outputModalities: outputModalities,
    toolCall: toolCall,
    reasoning: reasoning,
  );
  return metadata.isEmpty ? null : metadata;
}

typedef ModelListRefresh = Future<void> Function(List<ModelListRow> rows);

class _CacheScope {
  _CacheScope(this.providerId, Map<String, ModelListMetadata> models)
    : exact = Map<String, ModelListMetadata>.unmodifiable(models),
      byLowercase = Map<String, ModelListMetadata>.unmodifiable(
        <String, ModelListMetadata>{
          for (final entry in models.entries)
            entry.key.toLowerCase(): entry.value,
        },
      );

  final String providerId;
  final Map<String, ModelListMetadata> exact;
  final Map<String, ModelListMetadata> byLowercase;

  ModelListMetadata? lookup(String modelId) {
    final id = modelId.trim();
    if (id.isEmpty) return null;
    return exact[id] ?? byLowercase[id.toLowerCase()];
  }
}

/// On-disk/offline cache of gateway `/models` metadata.
///
/// The file lives in the app cache directory (`model_list_metadata_v1.json`)
/// so the existing cache-clearing flow removes it automatically. Only parsed
/// metadata and scope hashes are stored; API keys and raw responses never are.
class ModelListMetadataCache {
  ModelListMetadataCache({Future<Directory?> Function()? cacheDirectoryLoader})
    : _cacheDirectoryLoader = cacheDirectoryLoader ?? _defaultCacheDirectory;

  static ModelListMetadataCache instance = ModelListMetadataCache();

  static const String cacheFileName = 'model_list_metadata_v1.json';
  static const int cacheFormatVersion = 1;

  final Future<Directory?> Function() _cacheDirectoryLoader;
  final Map<String, _CacheScope> _scopes = <String, _CacheScope>{};
  final Map<String, int> _latestRequest = <String, int>{};
  Future<void>? _loadFuture;
  Future<void>? _writeChain;
  bool _loaded = false;
  int _refreshCounter = 0;
  int _version = 0;

  /// Monotonic change counter (useful for tests; no listener is exposed).
  int get version => _version;

  static Future<Directory?> _defaultCacheDirectory() async {
    if (kIsWeb) return null;
    try {
      return await AppDirectories.getCacheDirectory();
    } catch (_) {
      return null;
    }
  }

  Future<Directory?> _directory() async {
    if (kIsWeb) return null;
    try {
      return await _cacheDirectoryLoader();
    } catch (_) {
      return null;
    }
  }

  /// Load the persisted cache once. Corrupt or unreadable files fall back to
  /// an empty cache and never throw.
  Future<void> ensureLoaded() {
    if (_loaded) return Future<void>.value();
    return _loadFuture ??= _load().whenComplete(() {
      _loaded = true;
      _loadFuture = null;
    });
  }

  Future<void> _load() async {
    _scopes.clear();
    try {
      final dir = await _directory();
      if (dir == null) return;
      final file = File(_filePath(dir));
      if (!await file.exists()) return;
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final scopesRaw = decoded['scopes'];
      if (scopesRaw is! Map) return;
      final loaded = <String, _CacheScope>{};
      for (final entry in scopesRaw.entries) {
        if (entry.key is! String || entry.value is! Map) continue;
        final stored = entry.value as Map;
        final providerId = stored['providerId'];
        final modelsRaw = stored['models'];
        if (providerId is! String || modelsRaw is! Map) continue;
        final models = <String, ModelListMetadata>{};
        for (final model in modelsRaw.entries) {
          if (model.key is! String || model.value is! Map) continue;
          final metadata = ModelListMetadata.fromJson(
            (model.value as Map).cast<String, dynamic>(),
          );
          if (metadata != null) models[model.key as String] = metadata;
        }
        loaded[entry.key as String] = _CacheScope(providerId, models);
      }
      _scopes.addAll(loaded);
      if (loaded.isNotEmpty) _version++;
    } catch (_) {
      // Corrupt file: start from an empty cache. The next successful refresh
      // overwrites it.
      _scopes.clear();
    }
  }

  /// Scope key: provider id + normalized base URL + API-key fingerprint +
  /// proxy settings, folded into a single SHA-256. No plaintext credential is
  /// stored. The digest is only a cache-invalidation key, not credential
  /// storage: it stays synchronous (config-only inputs) and deliberately
  /// unsalted; the real secrets live in their dedicated stores.
  String scopeKeyFor(ProviderConfig cfg) {
    final normalizedBase = _normalizeBaseUrl(cfg.baseUrl);
    final apiKey = cfg.apiKey.trim();
    final keyFingerprint = sha256.convert(utf8.encode(apiKey)).toString();
    final proxyEnabled = cfg.proxyEnabled == true;
    final proxyFingerprint = proxyEnabled
        ? sha256
              .convert(
                utf8.encode(
                  <String>[
                    cfg.proxyHost?.trim() ?? '',
                    cfg.proxyPort?.trim() ?? '',
                    cfg.proxyUsername?.trim() ?? '',
                    cfg.proxyPassword ?? '',
                  ].join('|'),
                ),
              )
              .toString()
        : 'direct';
    return sha256
        .convert(
          utf8.encode(
            '${cfg.id}|$normalizedBase|$keyFingerprint|$proxyFingerprint',
          ),
        )
        .toString();
  }

  static String _normalizeBaseUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      return trimmed.replaceAll(RegExp(r'/+$'), '').toLowerCase();
    }
    final scheme = uri.scheme.toLowerCase();
    final path = uri.path.replaceAll(RegExp(r'/+$'), '');
    final defaultPort = switch (scheme) {
      'http' || 'ws' => 80,
      'https' || 'wss' => 443,
      _ => null,
    };
    final normalized = Uri(
      scheme: scheme,
      host: uri.host.toLowerCase(),
      port: uri.hasPort && uri.port != defaultPort ? uri.port : null,
      path: path,
      query: uri.hasQuery ? uri.query : null,
    );
    return normalized.toString().replaceAll(RegExp(r'/+$'), '');
  }

  static String _hostOf(ProviderConfig cfg) {
    final trimmed = cfg.baseUrl.trim();
    if (trimmed.isEmpty) return '';
    return Uri.tryParse(trimmed)?.host.toLowerCase() ?? '';
  }

  ModelListMetadata? lookup(ProviderConfig cfg, String modelId) {
    final scope = _scopes[scopeKeyFor(cfg)];
    if (scope == null) return null;
    return scope.lookup(modelId);
  }

  /// Start a refresh for [cfg]. The returned callback is safe to invoke after
  /// the HTTP response arrives: older in-flight refreshes are ignored, empty
  /// row lists never clear prior data, and a successful non-empty reply
  /// atomically replaces this provider's scope.
  Future<ModelListRefresh> startRefresh(ProviderConfig cfg) async {
    await ensureLoaded();
    final providerId = cfg.id;
    final scope = scopeKeyFor(cfg);
    final request = ++_refreshCounter;
    _latestRequest[providerId] = request;
    final host = _hostOf(cfg);
    return (List<ModelListRow> rows) async {
      if (_latestRequest[providerId] != request) return;
      if (rows.isEmpty) return;
      final entries = <String, ModelListMetadata>{};
      for (final row in rows) {
        final id = row.id.trim();
        if (id.isEmpty) continue;
        final metadata = parseModelListMetadata(row.raw, host: host);
        if (metadata != null) entries.putIfAbsent(id, () => metadata);
      }
      _scopes.removeWhere(
        (key, value) => value.providerId == providerId && key != scope,
      );
      _scopes[scope] = _CacheScope(providerId, entries);
      _version++;
      await _persist();
    };
  }

  /// Convenience wrapper used by `ProviderManager.listModels`.
  Future<void> updateFromConfig(
    ProviderConfig cfg,
    List<ModelListRow> rows,
  ) async {
    final commit = await startRefresh(cfg);
    await commit(rows);
  }

  /// Remove every cached scope belonging to [providerId] (provider deleted).
  Future<void> clearProvider(String providerId) async {
    await ensureLoaded();
    _latestRequest.remove(providerId);
    var removed = false;
    _scopes.removeWhere((_, scope) {
      final match = scope.providerId == providerId;
      if (match) removed = true;
      return match;
    });
    if (!removed) return;
    _version++;
    await _persist();
  }

  Future<void> _persist() {
    final pending = _writeChain;
    final next = pending == null ? _write() : pending.then((_) => _write());
    _writeChain = next;
    return next.whenComplete(() {
      if (identical(_writeChain, next)) _writeChain = null;
    });
  }

  static String _filePath(Directory dir) {
    final sep = Platform.pathSeparator;
    final base = dir.path.endsWith(sep)
        ? dir.path.substring(0, dir.path.length - sep.length)
        : dir.path;
    return '$base$sep$cacheFileName';
  }

  Future<void> _write() async {
    try {
      final dir = await _directory();
      if (dir == null) return;
      if (!await dir.exists()) await dir.create(recursive: true);
      final data = <String, dynamic>{
        'version': cacheFormatVersion,
        'scopes': <String, dynamic>{
          for (final entry in _scopes.entries)
            entry.key: <String, dynamic>{
              'providerId': entry.value.providerId,
              'models': <String, dynamic>{
                for (final model in entry.value.exact.entries)
                  model.key: model.value.toJson(),
              },
            },
        },
      };
      final target = File(_filePath(dir));
      final temp = File('${target.path}.tmp');
      try {
        await temp.writeAsString(jsonEncode(data), flush: true);
        try {
          await temp.rename(target.path);
        } catch (_) {
          // Windows cannot rename over an existing file; remove then rename.
          if (await target.exists()) await target.delete();
          await temp.rename(target.path);
        }
      } catch (_) {
        try {
          if (await temp.exists()) await temp.delete();
        } catch (_) {}
      }
    } catch (_) {
      // Cache persistence is best-effort; in-memory data stays valid.
    }
  }
}
