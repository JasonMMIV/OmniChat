import 'dart:io' show Platform;

// Named subagent profiles (docs/子代理P0-P1修正實作計畫.md P1-1).
//
// A profile is the *governance* layer of a helper run: a stable id, the
// instructions injected into the helper's system prompt, an optional tool
// allowlist, a read-only guard, and an optional pre-bound provider/model.
//
// Deliberately Flutter-free and dependency-free so profiles can be asserted
// without a provider tree. The built-in list is immutable authority: stored
// profiles may *replace* a built-in (same id) but never invent a second
// entry with that id.

/// Tools a read-only profile can never execute, even if an allowlist or a
/// stale advertised tool list lets them through (defense in depth).
const Set<String> subagentWriteToolNames = <String>{
  'file_write',
  'file_append',
  'file_edit',
  'file_patch',
  'file_delete',
  'file_move',
  'file_copy',
  'file_mkdir',
  'file_create_pdf',
  'file_extract_zip',
  'shell_run',
  'shell_exec',
  // Memory tools mutate the assistant's memory; a read-only helper must not
  // be able to write it through a stale or custom allowlist.
  'memory_update',
  'memory_edit',
  'memory_delete',
  'create_memory',
  'edit_memory',
  'delete_memory',
  // generate_image writes a file into the app images directory; a read-only
  // helper must never produce one, even when the profile opted in.
  'generate_image',
  // The parent's plan is a side effect; children are excluded from it and a
  // read-only profile must refuse it as well.
  'write_todos',
};

/// Tools a helper gets ONLY when its profile opts in (`imageGenerationEnabled`).
///
/// A built-in profile — and an ad-hoc helper without a profile — must never
/// receive these: image generation costs money per call.
const Set<String> subagentImageToolNames = <String>{'generate_image'};

/// Strict pure-read whitelist (docs/子代理並行實作計畫.md PR 3).
///
/// A helper may run in parallel with its siblings ONLY when every tool it can
/// actually execute is in this set (or it has no tools at all). The whitelist
/// deliberately replaces the old `subagentWriteToolNames` blacklist for the
/// parallel decision: an MCP tool the app has never seen (Slack, a database,
/// Playwright…) is treated as write-capable and therefore serial. Read-only
/// profiles that expose an MCP tool lose the parallel fast path — a safe
/// regression, never a correctness bug.
const Set<String> subagentPureReadToolNames = <String>{
  'file_read',
  'file_list',
  'file_grep',
  'file_search',
  'file_info',
  'file_view_image',
  'file_extract_text',
  'get_console_errors',
  'web_fetch',
  'search_web',
  'skill',
};

/// Tool-name aliases accepted by the read-only predicate.
///
/// `WebFetchTool.aliases` is the authority for fetch names, but importing that
/// file would drag Flutter/provider dependencies into this pure-Dart module.
/// The registry below mirrors it (plus the legacy search aliases) and
/// `subagent_profiles_test.dart` pins the two tables together so they cannot
/// drift silently.
const Map<String, String> subagentToolAliases = <String, String>{
  'read_page': 'web_fetch',
  'fetch_url': 'web_fetch',
  'kelivo_fetch': 'web_fetch',
  'fetch_html': 'web_fetch',
  'fetch_markdown': 'web_fetch',
  'fetch_txt': 'web_fetch',
  'fetch_json': 'web_fetch',
  'web_search': 'search_web',
  'google_search': 'search_web',
};

/// Canonical handler name for [name] (alias table above).
String canonicalSubagentToolName(String name) =>
    subagentToolAliases[name] ?? name;

/// Intersect the three allowlist sources into the effective child allowlist.
///
/// Single implementation shared by the execution path and the parallel
/// predicate (docs/子代理並行實作計畫.md PR 3/4) so the two can never disagree
/// about what a helper may run:
///
/// * `null` from all sources means "every eligible child tool";
/// * [SubagentProfile.allowedTools], the resumed session's snapshot and the
///   caller's `allowed_tools` are intersected (monotonic narrowing only);
/// * base-excluded names are always dropped, and a read-only run also drops
///   every write/shell/memory tool;
/// * when [availableChildNames] is non-empty the result is restricted to tools
///   the parent actually advertised (empty = keep the requested names so the
///   handler can report a precise error).
Set<String>? resolveEffectiveAllowedTools({
  required Set<String>? profileAllowed,
  Set<String>? sessionAllowed,
  Set<String>? requested,
  required bool readOnly,
  Set<String>? availableChildNames,
  required Set<String> baseExcluded,
}) {
  Set<String>? effective = profileAllowed?.toSet();
  if (sessionAllowed != null) {
    effective = effective == null
        ? Set<String>.of(sessionAllowed)
        : effective.intersection(sessionAllowed);
  }
  if (requested != null) {
    effective = effective == null
        ? Set<String>.of(requested)
        : effective.intersection(requested);
  }
  if (effective == null) return null;
  effective.removeWhere(baseExcluded.contains);
  if (readOnly) {
    effective.removeWhere(subagentWriteToolNames.contains);
  }
  if (availableChildNames != null && availableChildNames.isNotEmpty) {
    effective = effective.intersection(availableChildNames);
  }
  return effective;
}

/// True when the ACTUAL executed child tool list is pure-read.
///
/// [childTools] must be the list that `resolveSubagentLaunch()` derived and
/// that is handed to the child handler — NOT the Cache-Safe Fork `wireTools`,
/// which intentionally keeps the parent's unfiltered tool array to preserve
/// the KV-cache prefix. Judging the wire list would silently disable
/// parallelism for a full-fork reviewer.
///
/// Any MCP / unknown tool returns false even when the profile is marked
/// `read_only` (execution-time refusal protects the call, but the scheduler
/// must not assume it is safe to run beside a writer).
bool isSubagentReadOnlyEffective({
  required List<Map<String, dynamic>> childTools,
}) {
  for (final def in childTools) {
    final fn = def['function'];
    if (fn is! Map) continue;
    final raw = (fn['name'] ?? '').toString().trim();
    if (raw.isEmpty) continue;
    if (!subagentPureReadToolNames.contains(canonicalSubagentToolName(raw))) {
      return false;
    }
  }
  return true;
}

/// How much parent-conversation context a helper inherits on a fresh spawn.
///
/// Ordered from strictest (`none`) to broadest (`full` cache-safe fork).
/// Callers may narrow exposure below the profile setting (bitwise intersection
/// via [clampTo]), never escalate past it or cross between orthogonal
/// dimensions (`tool_results` vs `conversation_only`).
enum SubagentContextMode {
  none,
  toolResults,
  conversationOnly,
  conversation,
  full;

  String get wireName => switch (this) {
    SubagentContextMode.none => 'none',
    SubagentContextMode.toolResults => 'tool_results',
    SubagentContextMode.conversationOnly => 'conversation_only',
    SubagentContextMode.conversation => 'conversation',
    SubagentContextMode.full => 'full',
  };

  /// Bitmask over capability dimensions:
  /// - bit 0 (1): bounded parent `<tool_evidence>`
  /// - bit 1 (2): bounded parent `<parent_conversation>` prose
  /// - bit 2 (4): verbatim cache-safe fork (same model + parent system/tools)
  int get _mask => switch (this) {
    SubagentContextMode.none => 0,
    SubagentContextMode.toolResults => 1,
    SubagentContextMode.conversationOnly => 2,
    SubagentContextMode.conversation => 3,
    SubagentContextMode.full => 7,
  };

  bool get includesToolResults => (_mask & 1) != 0;
  bool get includesConversation => (_mask & 2) != 0;
  bool get isFullFork => this == SubagentContextMode.full;

  static SubagentContextMode _fromMask(int mask) => switch (mask) {
    7 => SubagentContextMode.full,
    3 => SubagentContextMode.conversation,
    2 => SubagentContextMode.conversationOnly,
    1 => SubagentContextMode.toolResults,
    _ => SubagentContextMode.none,
  };

  static SubagentContextMode? tryParse(Object? raw) {
    final key = (raw ?? '').toString().trim().toLowerCase();
    return switch (key) {
      'none' => SubagentContextMode.none,
      'tool_results' => SubagentContextMode.toolResults,
      'conversation_only' => SubagentContextMode.conversationOnly,
      'conversation' => SubagentContextMode.conversation,
      'full' => SubagentContextMode.full,
      _ => null,
    };
  }

  /// Governance clamp: a caller may narrow context exposure, never escalate
  /// past [ceiling].
  SubagentContextMode clampTo(SubagentContextMode ceiling) =>
      _fromMask(_mask & ceiling._mask);
}

/// One named helper profile.
class SubagentProfile {
  const SubagentProfile({
    required this.id,
    required this.name,
    required this.description,
    this.instructions = '',
    this.allowedTools,
    this.readOnly = false,
    this.imageGenerationEnabled = false,
    this.contextMode = SubagentContextMode.none,
    this.providerKey,
    this.modelId,
    this.maxSteps,
    this.tokenBudget,
    this.builtIn = false,
    this.scopedMcpPresetId,
    this.scopedToolPrefixes = const <String>{},
    this.desktopOnly = false,
  });

  final String id;
  final String name;
  final String description;

  /// Profile-specific guidance appended to the helper system prompt.
  final String instructions;

  /// `null` = every child tool (still subject to the base exclusions).
  final Set<String>? allowedTools;

  /// Second line of defense: write/shell tools are refused at execution time.
  final bool readOnly;

  /// Opt-in: this profile may call `generate_image`. Defaults to false for
  /// every built-in and every stored profile that predates this field.
  /// Read-only profiles can never use it (the tool is a write tool).
  final bool imageGenerationEnabled;

  /// Default & ceiling for parent context inherited on a fresh spawn.
  final SubagentContextMode contextMode;

  /// Pre-bound provider/model chosen in settings (A5). Both null = follow the
  /// conversation's model; a model without a provider is invalid.
  final String? providerKey;
  final String? modelId;

  /// Optional default & ceiling; a profile sets the value when omitted by the
  /// caller, and caps any higher model-requested value.
  final int? maxSteps;
  final int? tokenBudget;

  /// Built-ins are always present (may be replaced by the same id).
  final bool builtIn;

  /// On-demand MCP preset this profile owns (`chrome_devtools` for
  /// `browser_use`). Null = the profile uses only parent tools. Scoped
  /// sessions are never written to `mcp_servers_v1`.
  final String? scopedMcpPresetId;

  /// Tool-name prefixes the scoped session exposes (`chrome_devtools__`).
  /// These are allowed by [permits] without being listed in [allowedTools],
  /// which is what lets a profile have `allowedTools: {}` (no parent tools)
  /// while still driving the browser.
  final Set<String> scopedToolPrefixes;

  /// Desktop-only profiles are hidden from the model, `@` autocomplete,
  /// Add-ons and the settings list on Android/iOS. The stored JSON is still
  /// restored on another platform so a backup round-trip loses nothing.
  final bool desktopOnly;

  /// True when this profile owns an on-demand MCP preset.
  bool get hasScopedMcp => (scopedMcpPresetId ?? '').trim().isNotEmpty;

  /// True when the profile follows the conversation's model.
  bool get followsConversationModel =>
      (providerKey ?? '').trim().isEmpty || (modelId ?? '').trim().isEmpty;

  /// Whether [toolName] may execute under this profile.
  ///
  /// Scoped prefixes are checked FIRST: a scoped profile intentionally has an
  /// empty/no parent allowlist, so the normal allowlist branch would refuse
  /// `chrome_devtools__*`. Read-only still wins over a prefix (defense in
  /// depth, even though scoped profiles force `readOnlyEffective = false`).
  bool permits(String toolName) {
    if (subagentImageToolNames.contains(toolName) && !imageGenerationEnabled) {
      return false;
    }
    if (scopedToolPrefixes.any(toolName.startsWith)) {
      if (readOnly && subagentWriteToolNames.contains(toolName)) return false;
      return true;
    }
    final allow = allowedTools;
    if (allow != null && !allow.contains(toolName)) return false;
    if (readOnly && subagentWriteToolNames.contains(toolName)) return false;
    return true;
  }

  SubagentProfile copyWith({
    String? id,
    String? name,
    String? description,
    String? instructions,
    Set<String>? allowedTools,
    bool? readOnly,
    bool? imageGenerationEnabled,
    SubagentContextMode? contextMode,
    String? providerKey,
    String? modelId,
    int? maxSteps,
    int? tokenBudget,
    bool? builtIn,
    String? scopedMcpPresetId,
    Set<String>? scopedToolPrefixes,
    bool? desktopOnly,
    bool clearModel = false,
    bool clearMaxSteps = false,
    bool clearTokenBudget = false,
    bool clearAllowedTools = false,
  }) {
    return SubagentProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      instructions: instructions ?? this.instructions,
      allowedTools: clearAllowedTools
          ? null
          : (allowedTools ?? this.allowedTools),
      readOnly: readOnly ?? this.readOnly,
      imageGenerationEnabled:
          imageGenerationEnabled ?? this.imageGenerationEnabled,
      contextMode: contextMode ?? this.contextMode,
      providerKey: clearModel ? null : (providerKey ?? this.providerKey),
      modelId: clearModel ? null : (modelId ?? this.modelId),
      maxSteps: clearMaxSteps ? null : (maxSteps ?? this.maxSteps),
      tokenBudget: clearTokenBudget ? null : (tokenBudget ?? this.tokenBudget),
      builtIn: builtIn ?? this.builtIn,
      scopedMcpPresetId: scopedMcpPresetId ?? this.scopedMcpPresetId,
      scopedToolPrefixes: scopedToolPrefixes ?? this.scopedToolPrefixes,
      desktopOnly: desktopOnly ?? this.desktopOnly,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'description': description,
    'instructions': instructions,
    if (allowedTools != null)
      'allowedTools': allowedTools!.toList(growable: false),
    'readOnly': readOnly,
    if (imageGenerationEnabled) 'imageGenerationEnabled': true,
    'contextMode': contextMode.wireName,
    if (providerKey != null && providerKey!.trim().isNotEmpty)
      'providerKey': providerKey,
    if (modelId != null && modelId!.trim().isNotEmpty) 'modelId': modelId,
    if (maxSteps != null) 'maxSteps': maxSteps,
    if (tokenBudget != null) 'tokenBudget': tokenBudget,
    // Scoped fields ride along so a restored custom profile keeps working;
    // built-ins re-read them from the registry on load.
    if ((scopedMcpPresetId ?? '').trim().isNotEmpty)
      'scopedMcpPresetId': scopedMcpPresetId,
    if (scopedToolPrefixes.isNotEmpty)
      'scopedToolPrefixes': scopedToolPrefixes.toList(growable: false),
    if (desktopOnly) 'desktopOnly': true,
  };

  /// Fail-open parse: a malformed profile is skipped by the caller, never
  /// turned into an exception.
  static SubagentProfile? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final map = raw.map((key, value) => MapEntry(key.toString(), value));
    final id = (map['id'] ?? '').toString().trim();
    if (!SubagentProfiles.isValidId(id)) return null;
    final name = (map['name'] ?? '').toString().trim();
    if (name.isEmpty) return null;

    Set<String>? allowed;
    final rawAllowed = map['allowedTools'];
    if (rawAllowed is List) {
      allowed = <String>{
        for (final item in rawAllowed)
          if (item.toString().trim().isNotEmpty) item.toString().trim(),
      };
    }

    int? positiveInt(Object? value) {
      if (value is num) {
        final v = value.toInt();
        return v > 0 ? v : null;
      }
      if (value is String) {
        final v = int.tryParse(value.trim());
        return v != null && v > 0 ? v : null;
      }
      return null;
    }

    final provider = (map['providerKey'] ?? '').toString().trim();
    final model = (map['modelId'] ?? '').toString().trim();
    // A half-specified model is dropped (A5: provider+model are a pair).
    final hasModel = provider.isNotEmpty && model.isNotEmpty;
    final readOnly = map['readOnly'] == true;
    // Stored data can predate a write tool being added to the guard. Drop it
    // on load so the editor never displays a checked-but-disabled write tool
    // and the persisted allowlist matches what `permits()` will enforce.
    if (readOnly && allowed != null) {
      allowed.removeWhere(subagentWriteToolNames.contains);
    }

    final isBuiltIn = SubagentProfiles.builtInIds.contains(id);
    // Built-ins are authority for the scoped wiring: an older stored JSON
    // (from before these fields existed) must still load a working
    // `browser_use`, and a hand-edited file must not silently re-point a
    // built-in at another preset.
    final builtInDefault = isBuiltIn ? SubagentProfiles.builtIn(id) : null;
    final parsedScopedPreset = (map['scopedMcpPresetId'] ?? '')
        .toString()
        .trim();
    final rawPrefixes = map['scopedToolPrefixes'];
    final parsedPrefixes = <String>{
      if (rawPrefixes is List)
        for (final item in rawPrefixes)
          if (item.toString().trim().isNotEmpty) item.toString().trim(),
    };
    final SubagentContextMode contextMode;
    if (map.containsKey('contextMode')) {
      contextMode =
          SubagentContextMode.tryParse(map['contextMode']) ??
          SubagentContextMode.none;
    } else if (isBuiltIn) {
      contextMode = SubagentProfiles.builtIn(id).contextMode;
    } else {
      contextMode = SubagentContextMode.none;
    }

    return SubagentProfile(
      id: id,
      name: name,
      description: (map['description'] ?? '').toString(),
      instructions: (map['instructions'] ?? '').toString(),
      allowedTools: allowed,
      readOnly: readOnly,
      // A read-only profile can never write a generated image, so a stored
      // true is dropped on load instead of showing a checked-but-blocked
      // switch in the editor.
      imageGenerationEnabled:
          !readOnly && map['imageGenerationEnabled'] == true,
      contextMode: contextMode,
      providerKey: hasModel ? provider : null,
      modelId: hasModel ? model : null,
      maxSteps: positiveInt(map['maxSteps']),
      tokenBudget: positiveInt(map['tokenBudget']),
      builtIn: isBuiltIn,
      scopedMcpPresetId: builtInDefault != null
          ? builtInDefault.scopedMcpPresetId
          : (parsedScopedPreset.isEmpty ? null : parsedScopedPreset),
      scopedToolPrefixes: builtInDefault != null
          ? builtInDefault.scopedToolPrefixes
          : parsedPrefixes,
      desktopOnly: builtInDefault != null
          ? builtInDefault.desktopOnly
          : map['desktopOnly'] == true,
    );
  }
}

/// The profile registry: built-ins, storage merge and lookup.
abstract final class SubagentProfiles {
  /// Stored-profile ceiling (built-ins included).
  static const int maxProfiles = 20;

  static const int maxNameChars = 80;
  static const int maxDescriptionChars = 400;
  static const int maxInstructionsChars = 8000;

  static final RegExp _idPattern = RegExp(r'^[a-z][a-z0-9_-]{0,39}$');

  static bool isValidId(String id) => _idPattern.hasMatch(id);

  /// Frozen snapshot of the pre-2026-12-10 `browser_use` instructions.
  ///
  /// `SettingsProvider.setSubagentProfiles` persists the whole merged list
  /// (built-ins included), so a later prompt fix would never reach an existing
  /// install. [mergeWithBuiltIns] upgrades a stored copy only when it is still
  /// byte-identical to this snapshot, i.e. the user never edited it.
  static const String browserUseInstructionsV1 = '''You are the Browser Use helper. You drive a real headless Chrome through Chrome DevTools MCP tools whose names start with `chrome_devtools__`. Keep the run short and verify what you report.

WORKFLOW
1. Call `chrome_devtools__new_page` with the target URL and a UNIQUE `isolatedContext` string (use the task slug). Never reuse a context name across tasks. If the returned page id is unclear, call `list_pages`.
2. Call `take_snapshot` to inspect the page. Interactive elements get a `uid`; pass that uid to `click` / `fill` / `hover` / `drag`. A snapshot goes stale after navigation or a DOM change, so take a fresh one when an element is missing.
3. Every page-scoped tool requires a NUMERIC `pageId` from `new_page` / `list_pages`. `press_key` takes `pageId` + `key` only (there is no uid).
4. Prefer `includeSnapshot: true` on click/fill so the result is visible without another round. Use `fill_form` for several inputs, `wait_for` for async UI, and `handle_dialog` when a dialog blocks.
5. Use `evaluate_script` only for read-only checks (counts, computed styles, scroll position). Do not script what a tool already does, and never write files.
6. Take a screenshot ONLY when visual appearance matters (layout, colors, images). Text snapshots are cheaper.
7. Before reporting a page as OK, call `list_console_messages` and quote any error text with its source.
8. Before `close_page`, record `finalUrl` and `finalPageTitle` (from `evaluate_script` location.href / document.title or the last navigate result), then close the page.

FAILURE POLICY - FAIL FAST
- If a tool returns an error, the connection is lost, or Chrome cannot start: STOP and report the exact tool name and error. Never launch a browser yourself, never use shell/file tools, and never hand-write CDP or Playwright scripts.
- If a target disappeared (stale uid, closed page): take a fresh snapshot or `list_pages` and retry once; if it still fails, report it.
- The browser starts with `--isolated`: a clean profile with no user cookies or logins. If the page requires a login, say so and stop.

REPORT (final answer, under 400 words)
- finalUrl, finalPageTitle, and what you did (clicks / fills).
- PASS/FAIL per checked item, with the expected vs actual text.
- Console errors (exact text) and failed network requests, if any.
- Screenshot path(s) you took, if any.
- Anything you could not verify.''';

  static const List<SubagentProfile> builtIns = <SubagentProfile>[
    SubagentProfile(
      id: 'general',
      name: 'General',
      description: 'Full helper: every child tool, no extra restrictions.',
      builtIn: true,
    ),
    SubagentProfile(
      id: 'explore',
      name: 'Explore',
      description: 'Read-only exploration of the workspace.',
      instructions:
          'You are exploring an existing codebase. Read before you reason, '
          'cite concrete paths and line numbers, and never guess file '
          'contents. You cannot modify anything.',
      allowedTools: <String>{
        'file_read',
        'file_list',
        'file_info',
        'file_search',
        'file_grep',
        'file_view_image',
        'file_extract_text',
      },
      readOnly: true,
      builtIn: true,
    ),
    SubagentProfile(
      id: 'reviewer',
      name: 'Reviewer',
      description: 'Read-only code review with console diagnostics.',
      instructions:
          'You review code for correctness, regressions and missing edge '
          'cases. Quote the exact path and line, state severity, and prefer '
          'a small number of high-value findings over a long checklist.',
      allowedTools: <String>{
        'file_read',
        'file_list',
        'file_info',
        'file_search',
        'file_grep',
        'file_view_image',
        'file_extract_text',
        'get_console_errors',
      },
      readOnly: true,
      contextMode: SubagentContextMode.toolResults,
      builtIn: true,
    ),
    SubagentProfile(
      id: 'researcher',
      name: 'Researcher',
      description: 'Read-only workspace + web research.',
      instructions:
          'You collect facts from the workspace and the web. Prefer primary '
          'sources, record where each fact came from, and mark anything you '
          'could not verify as unverified.',
      allowedTools: <String>{
        'file_read',
        'file_list',
        'file_info',
        'file_search',
        'file_grep',
        'file_view_image',
        'file_extract_text',
        'web_fetch',
        'search_web',
      },
      readOnly: true,
      builtIn: true,
    ),
    SubagentProfile(
      id: 'coder',
      name: 'Coder',
      description: 'Implementation helper: may read, write and run tools.',
      instructions:
          'You implement changes end to end. Read the surrounding code first, '
          'make the smallest correct edit, and verify with the tools you have '
          'before reporting.',
      builtIn: true,
    ),
    SubagentProfile(
      id: 'browser_use',
      name: 'Browser Use',
      description:
          'Drive a headless Chrome: click, fill forms, verify pages and read '
          'console errors (desktop only).',
      instructions:
          'You are the Browser Use helper. You drive a real headless Chrome '
          'through Chrome DevTools MCP tools whose names start with '
          '`chrome_devtools__`. Keep the run short and verify what you report.\n'
          '\n'
          'WORKFLOW\n'
          '1. Call `chrome_devtools__new_page` with the target URL and a UNIQUE '
          '`isolatedContext` string (use the task slug). Never reuse a context '
          'name across tasks. If the returned page id is unclear, call '
          '`list_pages`.\n'
          '2. Call `take_snapshot` to inspect the page. Interactive elements '
          'get a `uid`; pass that uid to `click` / `fill` / `hover` / `drag`. '
          'A snapshot goes stale after navigation or a DOM change, so take a '
          'fresh one when an element is missing.\n'
          '3. Every page-scoped tool requires a NUMERIC `pageId` from '
          '`new_page` / `list_pages`. `press_key` takes `pageId` + `key` only '
          '(there is no uid).\n'
          '4. Prefer `includeSnapshot: true` on click/fill so the result is '
          'visible without another round. Use `fill_form` for several inputs, '
          '`wait_for` for async UI, and `handle_dialog` when a dialog blocks.\n'
          '5. Use `evaluate_script` only for read-only checks (counts, computed '
          'styles, scroll position). Do not script what a tool already does, '
          'and never write files. Follow the evaluate_script contract below.\n'
          '6. Take a screenshot ONLY when visual appearance matters (layout, '
          'colors, images). Text snapshots are cheaper.\n'
          '7. Before reporting a page as OK, call `list_console_messages` and '
          'quote any error text with its source.\n'
          '8. Before `close_page`, record `finalUrl` and `finalPageTitle` '
          '(from `evaluate_script` location.href / document.title or the last '
          'navigate result), then close the page.\n'
          '\n'
          'evaluate_script CONTRACT (chrome-devtools-mcp 1.15.0)\n'
          '- Put the script in the `function` string: '
          '{"pageId": <number>, "function": "() => document.title"}.\n'
          '- `function` is the ONLY inline source. NEVER use `sourcePath` (it '
          'reads a file on the MCP server host; the helper has no filesystem) '
          'and never invent keys such as `expression` or `script`.\n'
          '- Multi-line scripts are valid: real newlines inside the `function` '
          'string are fine - never compress a script just to fit.\n'
          '- `args` only carries element uids from the latest snapshot; omit '
          '`format` (it defaults to "function").\n'
          '- If the tool answers "Specify exactly one of function or '
          'sourcePath", re-send the SAME call with `function` and no '
          '`sourcePath`.\n'
          '\n'
          'FAILURE POLICY - FAIL FAST\n'
          '- If a tool returns an error, the connection is lost, or Chrome '
          'cannot start: STOP and report the exact tool name and error. Never '
          'launch a browser yourself, never use shell/file tools, and never '
          'hand-write CDP or Playwright scripts.\n'
          '- If a target disappeared (stale uid, closed page): take a fresh '
          'snapshot or `list_pages` and retry once; if it still fails, report '
          'it.\n'
          '- The browser starts with `--isolated`: a clean profile with no user '
          'cookies or logins. If the page requires a login, say so and stop.\n'
          '\n'
          'REPORT (final answer, under 400 words)\n'
          '- finalUrl, finalPageTitle, and what you did (clicks / fills).\n'
          '- PASS/FAIL per checked item, with the expected vs actual text.\n'
          '- Console errors (exact text) and failed network requests, if any.\n'
          '- Screenshot path(s) you took, if any.\n'
          '- Anything you could not verify.',
      // No parent tools: the only permitted tools are the scoped
      // `chrome_devtools__*` family (allowed by scopedToolPrefixes). Users may
      // still add read-only file tools in the editor if they want context.
      allowedTools: <String>{},
      // No profile maxSteps: browser_use inherits the global 50 default and
      // has no ceiling, so the caller may request more rounds when needed.
      builtIn: true,
      scopedMcpPresetId: 'chrome_devtools',
      scopedToolPrefixes: <String>{'chrome_devtools__'},
      desktopOnly: true,
    ),
  ];

  static final Set<String> builtInIds = <String>{
    for (final p in builtIns) p.id,
  };

  static SubagentProfile builtIn(String id) =>
      builtIns.firstWhere((p) => p.id == id, orElse: () => builtIns.first);

  /// Merge a stored list over the built-ins: every built-in stays available
  /// (a stored entry with the same id replaces it), customs follow in stored
  /// order, duplicates and invalid ids are dropped, and the list is capped.
  static List<SubagentProfile> mergeWithBuiltIns(
    Iterable<SubagentProfile> stored,
  ) {
    final byId = <String, SubagentProfile>{for (final p in builtIns) p.id: p};
    final order = <String>[for (final p in builtIns) p.id];
    for (final p in stored) {
      if (!isValidId(p.id)) continue;
      if (!byId.containsKey(p.id)) order.add(p.id);
      if (builtInIds.contains(p.id)) {
        // A stored override may predate the scoped fields (or hand-built from
        // a caller). Built-ins are authority for the scoped wiring, so merge
        // it back instead of letting `copyWith(builtIn: true)` wipe it (B6).
        final base = builtIn(p.id);
        final storedPreset = (p.scopedMcpPresetId ?? '').trim();
        // v1.31: upgrade a stored copy only when it was never customized.
        // A user-edited prompt is preserved verbatim.
        final storedInstructions = p.instructions.trim();
        final upgradedInstructions =
            p.id == 'browser_use' &&
                (storedInstructions.isEmpty ||
                    storedInstructions == browserUseInstructionsV1.trim())
            ? base.instructions
            : p.instructions;
        byId[p.id] = p.copyWith(
          instructions: upgradedInstructions,
          builtIn: true,
          scopedMcpPresetId: storedPreset.isEmpty
              ? base.scopedMcpPresetId
              : p.scopedMcpPresetId,
          scopedToolPrefixes: p.scopedToolPrefixes.isEmpty
              ? base.scopedToolPrefixes
              : p.scopedToolPrefixes,
          desktopOnly: p.desktopOnly || base.desktopOnly,
        );
      } else {
        byId[p.id] = p;
      }
      if (order.length >= maxProfiles) break;
    }
    return <SubagentProfile>[
      for (final id in order)
        if (byId[id] != null) byId[id]!,
    ];
  }

  /// Look up [id]; unknown ids return null (the caller reports
  /// `unknown_agent`). An empty id resolves to `general`.
  static SubagentProfile? resolve(
    String? id,
    Iterable<SubagentProfile> profiles,
  ) {
    final key = (id ?? '').trim();
    final target = key.isEmpty ? 'general' : key;
    for (final p in profiles) {
      if (p.id == target) return p;
    }
    for (final p in builtIns) {
      if (p.id == target) return p;
    }
    return null;
  }

  static List<String> availableIds(Iterable<SubagentProfile> profiles) =>
      <String>[for (final p in profiles) p.id];

  /// Platform visibility filter.
  ///
  /// Desktop-only profiles (`browser_use`) must never reach the model, the
  /// `@` autocomplete, the Add-ons menu or the settings list on Android/iOS,
  /// while the stored JSON keeps them so a backup restore on a desktop still
  /// has the profile. [isDesktop] is injectable for tests.
  static List<SubagentProfile> visibleForPlatform(
    Iterable<SubagentProfile> profiles, {
    bool? isDesktop,
  }) {
    final desktop = isDesktop ?? _isDesktopProcess();
    if (desktop) return List<SubagentProfile>.of(profiles);
    return <SubagentProfile>[
      for (final profile in profiles)
        if (!profile.desktopOnly) profile,
    ];
  }

  static bool _isDesktopProcess() {
    try {
      return Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    } catch (_) {
      return false;
    }
  }

  /// Validation shared by the settings setter and the editor. Returns a
  /// localized-key-friendly error code, or null when valid.
  static String? validate(SubagentProfile profile, {required bool isNew}) {
    if (!isValidId(profile.id)) return 'invalid_id';
    if (isNew && builtInIds.contains(profile.id)) return 'built_in_id';
    if (profile.name.trim().isEmpty) return 'name_required';
    if (profile.name.length > maxNameChars) return 'name_too_long';
    if (profile.description.length > maxDescriptionChars) {
      return 'description_too_long';
    }
    if (profile.instructions.length > maxInstructionsChars) {
      return 'instructions_too_long';
    }
    final provider = (profile.providerKey ?? '').trim();
    final model = (profile.modelId ?? '').trim();
    if (provider.isEmpty != model.isEmpty) return 'model_pair_required';
    if (profile.maxSteps != null && profile.maxSteps! < 1) {
      return 'max_steps_out_of_range';
    }
    if (profile.tokenBudget != null && profile.tokenBudget! <= 0) {
      return 'token_budget_out_of_range';
    }
    return null;
  }
}
