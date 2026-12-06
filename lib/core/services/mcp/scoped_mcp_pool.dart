// Phase 2 (docs/headless_browser_and_browser_use_plan.md §3.3): on-demand MCP
// connection pool for the built-in `browser_use` subagent.
//
// Properties:
//  * never persisted to `mcp_servers_v1`, no boot auto-connect, no heartbeat;
//  * one pooled connection per byte-identical launch spec (`cacheKey`), with
//    single-flight de-duplication for concurrent acquires;
//  * transport-level failures evict the session immediately — a broken
//    headless Chrome is never reused;
//  * `--idle-timeout 15m` on the browser side and a 20-minute pool reaper on
//    top, plus `disposeAll()` before the desktop window is destroyed.
//
// The connector is injectable so pooling/cancellation/eviction can be tested
// without spawning node.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:mcp_client/mcp_client.dart' as mcp;

import 'chrome_devtools_mcp_spec.dart';
import 'mcp_arg_repair.dart';
import 'mcp_tool_service.dart';
import 'stdio_process_guard.dart';

/// Structured failure with a user/model-readable message (includes the
/// transport's stderr tail, which is where `npx`/Chrome print the real cause).
class ScopedMcpException implements Exception {
  const ScopedMcpException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The acquire/connect was cancelled by the user (stop button).
class ScopedMcpCancelledException implements Exception {
  const ScopedMcpCancelledException();

  @override
  String toString() => 'Scoped MCP acquire cancelled';
}

/// One live pooled connection.
class ScopedMcpSession {
  ScopedMcpSession({
    required this.key,
    required this.toolSchemas,
    this.toolDescriptions = const <String, String>{},
    required this.pid,
    required Future<mcp.CallToolResult> Function(
      String name,
      Map<String, dynamic> args,
    )
    callRaw,
    required Future<void> Function() close,
  }) : _callRaw = callRaw,
       _close = close;

  final String key;

  /// Raw tool name → input schema (always at least `{type: object}`).
  final Map<String, Map<String, dynamic>> toolSchemas;

  /// Raw tool name → server-provided description (advertised to the helper).
  final Map<String, String> toolDescriptions;

  /// Spawned process pid (null when the transport did not expose one).
  final int? pid;

  final Future<mcp.CallToolResult> Function(
    String name,
    Map<String, dynamic> args,
  )
  _callRaw;
  final Future<void> Function() _close;

  DateTime _lastUsedAt = DateTime.now();
  bool _disposed = false;

  /// Test seam: the close path ran (idempotency invariant).
  @visibleForTesting
  bool get isDisposed => _disposed;

  DateTime get lastUsedAt => _lastUsedAt;

  void touch() => _lastUsedAt = DateTime.now();

  Future<mcp.CallToolResult> callRaw(
    String name,
    Map<String, dynamic> args,
  ) => _callRaw(name, args);

  /// Idempotent: a stop path and the `finally` release can both fire.
  Future<void> dispose() {
    if (_disposed) return Future<void>.value();
    _disposed = true;
    return _close();
  }
}

/// What a [ScopedMcpConnector] returns: tool schemas + wire callables, not a
/// concrete client, so tests never need a real socket or a Client fake.
class ScopedMcpConnection {
  const ScopedMcpConnection({
    required this.toolSchemas,
    required this.callTool,
    required this.close,
    this.toolDescriptions = const <String, String>{},
    this.pid,
    this.stderr,
  });

  final Map<String, Map<String, dynamic>> toolSchemas;
  final Map<String, String> toolDescriptions;
  final Future<mcp.CallToolResult> Function(
    String name,
    Map<String, dynamic> args,
  )
  callTool;
  final Future<void> Function() close;
  final int? pid;

  /// Bounded stderr tail from the transport (diagnostics only).
  final String Function()? stderr;
}

abstract class ScopedMcpConnector {
  const ScopedMcpConnector();

  Future<ScopedMcpConnection> connect(ScopedMcpLaunchSpec spec);
}

class ScopedMcpPool {
  ScopedMcpPool._();

  static final ScopedMcpPool instance = ScopedMcpPool._();

  /// Test factory: inject a fake connector and a short idle window.
  @visibleForTesting
  static ScopedMcpPool createForTesting(
    ScopedMcpConnector connector, {
    Duration idleReapDuration = const Duration(minutes: 20),
    Duration connectTimeout = const Duration(seconds: 150),
    Duration reaperInterval = const Duration(minutes: 1),
  }) {
    final pool = ScopedMcpPool._();
    pool._connector = connector;
    pool.idleReapDuration = idleReapDuration;
    pool.connectTimeout = connectTimeout;
    pool.reaperInterval = reaperInterval;
    return pool;
  }

  ScopedMcpConnector _connector = const _DefaultScopedMcpConnector();
  Duration idleReapDuration = const Duration(minutes: 20);

  /// Must exceed the connector's worst case: 90 s handshake + 45 s
  /// `listTools` = 135 s. A shorter outer timeout could otherwise abandon a
  /// connection that resolves moments later (see the late-close path below).
  Duration connectTimeout = const Duration(seconds: 150);
  Duration reaperInterval = const Duration(minutes: 1);

  final Map<String, ScopedMcpSession> _sessions = <String, ScopedMcpSession>{};
  final Map<String, Future<ScopedMcpSession>> _inflight =
      <String, Future<ScopedMcpSession>>{};
  final Map<String, int> _waiters = <String, int>{};
  Timer? _reaper;
  bool _disposed = false;

  @visibleForTesting
  int get sessionCount => _sessions.length;

  @visibleForTesting
  bool get isDisposed => _disposed;

  /// Acquire the pooled session for [spec], connecting on first use.
  ///
  /// [cancelWhen] completes when the caller is stopped; while connecting, a
  /// cancellation tears down whatever the connector produced instead of
  /// caching a half-started browser.
  Future<ScopedMcpSession> acquire(
    ScopedMcpLaunchSpec spec, {
    Future<void>? cancelWhen,
  }) async {
    if (_disposed) {
      throw const ScopedMcpException('The scoped MCP pool is shut down.');
    }
    final key = spec.cacheKey;
    final existing = _sessions[key];
    if (existing != null) {
      existing.touch();
      return existing;
    }

    final inflight = _inflight[key];
    if (inflight != null) {
      _waiters[key] = (_waiters[key] ?? 0) + 1;
      try {
        if (cancelWhen == null) return await inflight;
        return await Future.any<ScopedMcpSession>(<Future<ScopedMcpSession>>[
          inflight,
          cancelWhen.then<ScopedMcpSession>(
            (_) => throw const ScopedMcpCancelledException(),
          ),
        ]);
      } finally {
        _leaveWaiter(key);
      }
    }

    late final Future<ScopedMcpSession> future;
    future = _connect(spec).whenComplete(() {
      if (identical(_inflight[key], future)) _inflight.remove(key);
    });
    _inflight[key] = future;
    _waiters[key] = (_waiters[key] ?? 0) + 1;

    try {
      if (cancelWhen == null) return await future;
      return await Future.any<ScopedMcpSession>(<Future<ScopedMcpSession>>[
        future,
        cancelWhen.then<ScopedMcpSession>(
          (_) => throw const ScopedMcpCancelledException(),
        ),
      ]);
    } on ScopedMcpCancelledException {
      // The connect may still succeed later; drop the session so a stopped
      // helper never leaves a browser running — but only when no other
      // caller is still waiting on the same connection.
      unawaited(() async {
        try {
          final session = await future;
          if ((_waiters[key] ?? 0) == 0 &&
              identical(_sessions[key], session)) {
            _sessions.remove(key);
            await _disposeSession(session);
          }
        } catch (_) {}
      }());
      rethrow;
    } finally {
      _leaveWaiter(key);
    }
  }

  void _leaveWaiter(String key) {
    final remaining = (_waiters[key] ?? 1) - 1;
    if (remaining <= 0) {
      _waiters.remove(key);
    } else {
      _waiters[key] = remaining;
    }
  }

  Future<ScopedMcpSession> _connect(ScopedMcpLaunchSpec spec) async {
    final connectFuture = _connector.connect(spec);
    ScopedMcpConnection connection;
    try {
      connection = await connectFuture.timeout(
        connectTimeout,
        onTimeout: () {
          // The timeout wins this race, but the connector may still finish
          // later. Close that late connection (and its process tree) so it
          // cannot leak until app exit.
          unawaited(() async {
            try {
              final late = await connectFuture;
              await late.close();
            } catch (_) {}
          }());
          throw ScopedMcpException(
            'Timed out starting ${ChromeDevToolsMcpSpec.serverName}. The '
            'first launch may need to download Node packages; check your '
            'network and retry.',
          );
        },
      );
    } on ScopedMcpException {
      rethrow;
    } catch (e) {
      throw ScopedMcpException(
        'Failed to start ${ChromeDevToolsMcpSpec.serverName}: $e',
      );
    }

    if (_disposed) {
      try {
        await connection.close();
      } catch (_) {}
      throw const ScopedMcpException('The scoped MCP pool is shut down.');
    }

    final session = ScopedMcpSession(
      key: spec.cacheKey,
      toolSchemas: connection.toolSchemas,
      toolDescriptions: connection.toolDescriptions,
      pid: connection.pid,
      callRaw: connection.callTool,
      close: connection.close,
    );
    _sessions[session.key] = session;
    _ensureReaper();
    return session;
  }

  /// Execute one tool on [session].
  ///
  /// JSON-RPC errors (`code != null`) are returned as structured tool errors
  /// without touching the connection. Transport failures evict the session and
  /// throw [ScopedMcpException] — the helper fails fast instead of talking to
  /// a dead browser.
  Future<McpToolCallText> callTool(
    ScopedMcpSession session,
    String rawToolName,
    Map<String, dynamic> args,
  ) async {
    final schema = session.toolSchemas[rawToolName];
    final repaired = schema == null
        ? args
        : repairMcpToolArguments(args, schema);
    try {
      final result = await session.callRaw(rawToolName, repaired);
      session.touch();
      // isError results are normal JSON-RPC responses; extractMcpCallOutput
      // preserves their text so the model can self-correct.
      return extractMcpCallOutput(result);
    } on mcp.McpError catch (e) {
      if (e.code != null) {
        session.touch();
        return McpToolCallText(
          jsonEncode(<String, dynamic>{
            'type': 'tool_error',
            'error': 'mcp_protocol_error',
            'code': e.code,
            'message': e.message,
            'tool': rawToolName,
            'instruction':
                'The browser is still connected. Revise the arguments to '
                'satisfy the tool schema and call the same tool again.',
          }),
          const <McpImagePayload>[],
        );
      }
      await _evict(session);
      throw ScopedMcpException(
        'The browser MCP connection was lost (${e.message}). Stop and report '
        'the failure instead of retrying in a loop.',
      );
    } catch (e) {
      await _evict(session);
      throw ScopedMcpException(
        'Browser MCP tool "$rawToolName" failed: $e',
      );
    }
  }

  Future<void> _evict(ScopedMcpSession session) async {
    if (identical(_sessions[session.key], session)) {
      _sessions.remove(session.key);
    }
    await _disposeSession(session);
  }

  Future<void> _disposeSession(ScopedMcpSession session) async {
    try {
      await session.dispose();
    } catch (_) {}
    final pid = session.pid;
    // `session.dispose()` closes the transport, whose cleanup already killed
    // the tree. Only sweep when the guard still tracks it (avoids a redundant
    // 3-second taskkill/pkill on every normal close).
    if (pid != null && StdioProcessGuard.instance.isTracking(pid)) {
      try {
        await StdioProcessGuard.instance.terminateTree(pid);
      } catch (_) {}
    }
  }

  void _ensureReaper() {
    _reaper ??= Timer.periodic(reaperInterval, (_) {
      unawaited(_reapIdle());
    });
  }

  Future<void> _reapIdle() async {
    final now = DateTime.now();
    final stale = _sessions.values
        .where((session) => now.difference(session.lastUsedAt) >= idleReapDuration)
        .toList(growable: false);
    for (final session in stale) {
      await _evict(session);
    }
    if (_sessions.isEmpty) {
      _reaper?.cancel();
      _reaper = null;
    }
  }

  /// Close every pooled connection and kill its process tree, but keep the
  /// pool usable. Called by `McpProvider.dispose()` (a provider tree teardown
  /// must not break a later `browser_use` in the same process).
  Future<void> drainAll() async {
    _reaper?.cancel();
    _reaper = null;
    final sessions = _sessions.values.toList(growable: false);
    _sessions.clear();
    for (final session in sessions) {
      await _disposeSession(session);
    }
  }

  /// Explicitly release one session (cancel/error of the owning helper). Safe
  /// for an already-evicted session.
  Future<void> release(ScopedMcpSession session) => _evict(session);

  /// Close every pooled connection and kill its process tree, then refuse new
  /// acquires. Called from the desktop exit path before
  /// `windowManager.destroy()`.
  Future<void> disposeAll() async {
    _disposed = true;
    await drainAll();
    // Anything still connecting will see `_disposed` and clean itself up.
  }

  /// Re-arm after [disposeAll] (tests only).
  @visibleForTesting
  void resetForTesting() {
    _sessions.clear();
    _inflight.clear();
    _waiters.clear();
    _reaper?.cancel();
    _reaper = null;
    _disposed = false;
  }
}

/// Production connector: `McpClient` + `StdioClientTransport` with a scrubbed
/// environment, a Job Object attached, and no retry on a dead transport.
class _DefaultScopedMcpConnector implements ScopedMcpConnector {
  const _DefaultScopedMcpConnector();

  @override
  Future<ScopedMcpConnection> connect(ScopedMcpLaunchSpec spec) async {
    mcp.Client? client;
    mcp.StdioClientTransport? transport;
    int? pid;
    try {
      client = mcp.McpClient.createClient(
        const mcp.McpClientConfig(
          name: 'OmniChat Scoped MCP',
          version: '1.0.0',
          requestTimeout: Duration(seconds: 45),
          handshakeTimeout: Duration(seconds: 90),
          maxRetries: 1,
        ),
      );
      transport = await mcp.StdioClientTransport.create(
        command: spec.command,
        arguments: spec.arguments,
        workingDirectory: spec.workingDirectory,
        environment: spec.environment,
        includeParentEnvironment: false,
        onProcessStarted: (process) {
          pid = process.pid;
          StdioProcessGuard.instance.attach(process);
        },
        onProcessTerminate: StdioProcessGuard.instance.terminateTree,
      );
      final activeClient = client;
      final activeTransport = transport;
      // Direct connect: `connectWithRetry` would retry an already-closed
      // transport. A failure here is final and the session is not cached.
      await activeClient.connect(activeTransport);
      final tools = await activeClient.listTools();
      final schemas = <String, Map<String, dynamic>>{};
      final descriptions = <String, String>{};
      for (final tool in tools) {
        schemas[tool.name] =
            _schemaMap(tool.inputSchema) ?? const <String, dynamic>{
              'type': 'object',
            };
        final description = tool.description.trim();
        if (description.isNotEmpty) descriptions[tool.name] = description;
      }
      return ScopedMcpConnection(
        toolSchemas: schemas,
        toolDescriptions: descriptions,
        pid: pid,
        stderr: () => activeTransport.recentStderr,
        callTool: (name, args) => activeClient.callTool(name, args),
        close: () async {
          try {
            activeClient.disconnect();
          } catch (_) {}
          try {
            activeTransport.close();
          } catch (_) {}
          final boundPid = pid;
          if (boundPid != null &&
              StdioProcessGuard.instance.isTracking(boundPid)) {
            await StdioProcessGuard.instance.terminateTree(boundPid);
          }
        },
      );
    } catch (e) {
      try {
        client?.disconnect();
      } catch (_) {}
      try {
        transport?.close();
      } catch (_) {}
      final boundPid = pid;
      if (boundPid != null && StdioProcessGuard.instance.isTracking(boundPid)) {
        try {
          await StdioProcessGuard.instance.terminateTree(boundPid);
        } catch (_) {}
      }
      final stderr = (transport?.recentStderr ?? '').trim();
      final tail = stderr.isEmpty
          ? ''
          : '\nServer stderr: ${stderr.length > 512 ? stderr.substring(stderr.length - 512) : stderr}';
      throw ScopedMcpException(
        'Failed to start ${ChromeDevToolsMcpSpec.serverName}: $e$tail'
        '${_proxyHint(stderr)}',
      );
    }
  }

  /// Turns an opaque corporate-proxy timeout into an actionable hint. The
  /// scoped environment deliberately scrubs `HTTP(S)_PROXY` (credentials can
  /// live in the URL), so a first `npx` download on a proxy network can fail
  /// before the browser ever starts.
  static String _proxyHint(String stderr) {
    final lower = stderr.toLowerCase();
    final networkFailure =
        lower.contains('econnrefused') ||
        lower.contains('etimedout') ||
        lower.contains('enotfound') ||
        lower.contains('timed out') ||
        lower.contains('timeout');
    if (!networkFailure) return '';
    final env = Platform.environment;
    final hasProxy = const <String>[
      'HTTP_PROXY',
      'HTTPS_PROXY',
      'ALL_PROXY',
      'http_proxy',
      'https_proxy',
      'all_proxy',
    ].any((key) => (env[key] ?? '').trim().isNotEmpty);
    if (!hasProxy) return '';
    return '\nA proxy is configured in this environment but scoped MCP runs '
        'with a scrubbed environment. Configure npm\'s proxy in ~/.npmrc, or '
        'pre-cache chrome-devtools-mcp before retrying.';
  }

  static Map<String, dynamic>? _schemaMap(dynamic schema) {
    if (schema == null) return null;
    try {
      if (schema is Map) return schema.cast<String, dynamic>();
      final json = (schema as dynamic).toJson?.call();
      if (json is Map) return json.cast<String, dynamic>();
    } catch (_) {}
    return null;
  }
}
