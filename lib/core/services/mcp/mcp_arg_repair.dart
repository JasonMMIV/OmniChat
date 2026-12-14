// Phase 1 (docs/headless_browser_and_browser_use_plan.md §2.2): conservative
// MCP tool-argument repair, replacing `McpProvider._normalizeBySchema`.
//
// The old normalizer walked the *schema* and filled every missing optional
// field with `default` or `enum.first`. For `chrome-devtools-mcp` and
// `@playwright/mcp` that silently changes the meaning of a call (for example
// an optional `includeSnapshot`/`type` becomes a value the model never chose).
//
// This module only iterates the keys the caller actually sent:
//   * never invent a value for an absent key;
//   * never coerce a field whose schema also accepts `string`;
//   * convert integer/number/boolean strings and restore JSON-encoded
//     array/object strings only when the schema does not accept a string;
//   * clamp `maximum` (including `anyOf`/`oneOf` branches);
//   * recurse with a depth limit and identity cycle guard.
//
// Pure Dart so the rules are unit-testable without an MCP server.
library;

import 'dart:convert';

/// Repair model-supplied [args] against the tool's JSON [schema].
///
/// Returns a new map; [args] is never mutated. Unrecognized shapes are passed
/// through untouched so the server can report its own validation error.
Map<String, dynamic> repairMcpToolArguments(
  Map<String, dynamic> args,
  Map<String, dynamic> schema, {
  int maxDepth = 5,
}) {
  if (schema.isEmpty || args.isEmpty) return Map<String, dynamic>.of(args);
  try {
    final repaired = _repairValue(
      args,
      schema,
      depth: 0,
      maxDepth: maxDepth,
      seenSchemas: Set<Object>.identity(),
    );
    return repaired is Map<String, dynamic> ? repaired : args;
  } catch (_) {
    return args;
  }
}

final RegExp _integerPattern = RegExp(r'^-?\d+$');
final RegExp _numberPattern = RegExp(r'^-?\d+(?:\.\d+)?$');

dynamic _repairValue(
  dynamic value,
  Map<String, dynamic> schema, {
  required int depth,
  required int maxDepth,
  required Set<Object> seenSchemas,
}) {
  if (depth >= maxDepth) return value;
  if (seenSchemas.contains(schema)) return value;

  // Every type mentioned anywhere in the schema (including unions) decides
  // whether coercion is allowed. A field that accepts `string` is untouched.
  final allTypes = _collectSchemaTypes(schema);
  final acceptsString = allTypes.contains('string');

  final resolved = _selectBranch(schema, value);
  final types = _collectSchemaTypes(resolved).isEmpty
      ? allTypes
      : _collectSchemaTypes(resolved);

  seenSchemas.add(schema);
  try {
    // Structural repair first: object / array containers are normalized
    // recursively so nested scalar strings can still be fixed.
    if (value is Map &&
        (types.contains('object') || resolved['properties'] is Map)) {
      final props =
          (resolved['properties'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{};
      final out = <String, dynamic>{};
      for (final entry in value.entries) {
        final key = entry.key.toString();
        final propSchema = props[key];
        out[key] = propSchema is Map
            ? _repairValue(
                entry.value,
                propSchema.cast<String, dynamic>(),
                depth: depth + 1,
                maxDepth: maxDepth,
                seenSchemas: seenSchemas,
              )
            : entry.value;
      }
      return out;
    }

    if (value is List &&
        (types.contains('array') || resolved['items'] is Map)) {
      final items = (resolved['items'] as Map?)?.cast<String, dynamic>();
      if (items == null || items.isEmpty) return value;
      return <dynamic>[
        for (final item in value)
          _repairValue(
            item,
            items,
            depth: depth + 1,
            maxDepth: maxDepth,
            seenSchemas: seenSchemas,
          ),
      ];
    }

    if (acceptsString) return value;

    // Structural strings: `"[1,2]"` sent for an array parameter, `"{\"a\":1}"`
    // for an object parameter. Only replace when the decoded shape matches;
    // invalid JSON stays as-is so the server can explain the error.
    if (value is String && value.isNotEmpty) {
      final first = value.codeUnitAt(0);
      final looksArray = first == 0x5B; // [
      final looksObject = first == 0x7B; // {
      if ((looksArray && types.contains('array')) ||
          (looksObject && types.contains('object'))) {
        try {
          final decoded = jsonDecode(value);
          if (looksArray && decoded is List) {
            final rawItems = resolved['items'];
            if (rawItems is! Map) return decoded;
            final itemSchema = rawItems.cast<String, dynamic>();
            // Repair nested values too (`'[{"pageId":"7"}]'`).
            return <dynamic>[
              for (final item in decoded)
                _repairValue(
                  item,
                  itemSchema,
                  depth: depth + 1,
                  maxDepth: maxDepth,
                  seenSchemas: seenSchemas,
                ),
            ];
          }
          if (looksObject && decoded is Map) {
            // Fresh maps so the identity cycle guard (which currently holds
            // `resolved`) does not short-circuit this decoded subtree.
            return _repairValue(
              Map<String, dynamic>.from(decoded),
              Map<String, dynamic>.from(resolved),
              depth: depth + 1,
              maxDepth: maxDepth,
              seenSchemas: seenSchemas,
            );
          }
        } catch (_) {}
      }
    }

    if (value is String) {
      if (types.contains('integer') && _integerPattern.hasMatch(value)) {
        final parsed = int.tryParse(value);
        if (parsed != null) return _clampToMaximum(parsed, schema, resolved);
      } else if (types.contains('number') && _numberPattern.hasMatch(value)) {
        final parsed = num.tryParse(value);
        if (parsed != null) return _clampToMaximum(parsed, schema, resolved);
      } else if (types.contains('boolean')) {
        final lower = value.toLowerCase();
        if (lower == 'true') return true;
        if (lower == 'false') return false;
      }
    }

    if (value is num) return _clampToMaximum(value, schema, resolved);
    return value;
  } finally {
    seenSchemas.remove(schema);
  }
}

/// Clamp a numeric value to `maximum` declared on the schema or any union
/// branch. Never raises a value.
num _clampToMaximum(
  num value,
  Map<String, dynamic> schema,
  Map<String, dynamic> resolved,
) {
  num? limit = _maximumOf(resolved);
  if (limit == null) {
    for (final branch in _unionBranches(schema)) {
      final candidate = _maximumOf(branch);
      if (candidate == null) continue;
      if (limit == null || candidate < limit) limit = candidate;
    }
  }
  if (limit == null) return value;
  return value > limit ? limit : value;
}

num? _maximumOf(Map<String, dynamic> schema) {
  final raw = schema['maximum'];
  if (raw is num) return raw;
  if (raw is String) return num.tryParse(raw);
  return null;
}

/// Choose the union branch that matches [value]'s runtime shape. Falls back to
/// the first non-null branch (so `type: ['number','null']` becomes `number`).
Map<String, dynamic> _selectBranch(Map<String, dynamic> schema, dynamic value) {
  final branches = _unionBranches(schema);
  if (branches.isEmpty) return schema;
  for (final branch in branches) {
    if (_matchesBranch(value, branch)) return branch;
  }
  for (final branch in branches) {
    if (!_isNullSchema(branch)) return branch;
  }
  return branches.first;
}

List<Map<String, dynamic>> _unionBranches(Map<String, dynamic> schema) {
  final out = <Map<String, dynamic>>[];
  for (final key in const <String>['anyOf', 'oneOf', 'allOf']) {
    final raw = schema[key];
    if (raw is! List) continue;
    for (final branch in raw) {
      if (branch is Map) {
        out.add(branch.cast<String, dynamic>());
      }
    }
  }
  return out;
}

bool _isNullSchema(Map<String, dynamic> schema) {
  final type = schema['type'];
  if (type == 'null') return true;
  if (type is List && type.isNotEmpty) {
    return type.every((item) => item == 'null');
  }
  return false;
}

bool _matchesBranch(dynamic value, Map<String, dynamic> branch) {
  if (_isNullSchema(branch)) return value == null;
  final types = _collectSchemaTypes(branch);
  if (types.isEmpty) return false;
  if (value == null) return false;
  if (value is Map) return types.contains('object');
  if (value is List) return types.contains('array');
  if (value is bool) return types.contains('boolean');
  if (value is int) {
    return types.contains('integer') || types.contains('number');
  }
  if (value is num) return types.contains('number');
  if (value is String) {
    if (types.contains('string')) return true;
    if (types.contains('integer')) return _integerPattern.hasMatch(value);
    if (types.contains('number')) return _numberPattern.hasMatch(value);
    final lower = value.toLowerCase();
    return types.contains('boolean') && (lower == 'true' || lower == 'false');
  }
  return false;
}

/// Every `type` mentioned by [schema], including unions and `type` lists.
Set<String> _collectSchemaTypes(Map<String, dynamic> schema) {
  final out = <String>{};
  final seen = Set<Object>.identity();
  void addFrom(Map<String, dynamic> node) {
    if (!seen.add(node)) return; // self-referencing anyOf/oneOf
    final raw = node['type'];
    if (raw is String) out.add(raw);
    if (raw is List) {
      for (final item in raw) {
        if (item is String) out.add(item);
      }
    }
    for (final key in const <String>['anyOf', 'oneOf', 'allOf']) {
      final branches = node[key];
      if (branches is! List) continue;
      for (final branch in branches) {
        if (branch is Map) addFrom(branch.cast<String, dynamic>());
      }
    }
  }

  addFrom(schema);
  return out;
}
