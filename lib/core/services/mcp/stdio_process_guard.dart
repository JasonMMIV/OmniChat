// Phase 1 (docs/headless_browser_and_browser_use_plan.md §2.1): process-tree
// governance for STDIO MCP servers.
//
// `Process.kill()` only reaches the direct child. On Windows a server is
// commonly launched as `cmd /c npx …`, so killing cmd.exe leaves node.exe and
// headless Chrome alive. This guard keeps a per-pid Windows Job Object (the
// same object-owning helper `shell_run` uses) and falls back to
// `taskkill /F /T` / `pkill -TERM -P` when no job exists.
//
// The guard is a singleton so every transport, `McpProvider.dispose()` and
// the desktop exit path share one registry: a process can only be terminated
// once, and app shutdown can sweep everything that leaked.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../shell/windows_job_object.dart';

class StdioProcessGuard {
  StdioProcessGuard._();

  static final StdioProcessGuard instance = StdioProcessGuard._();

  /// Job Object per pid (Windows only). Absent on other platforms or when the
  /// kernel refused to create one (the taskkill fallback still runs).
  final Map<int, WindowsJobObject> _jobs = <int, WindowsJobObject>{};

  /// The spawned process per pid, kept for the direct-kill fallback.
  final Map<int, Process> _processes = <int, Process>{};

  /// Number of tracked processes (job + plain). Test seam.
  @visibleForTesting
  int get trackedCount => _processes.length;

  /// True while [pid] still has a live registry entry.
  ///
  /// Callers use this before a *second* termination attempt: the transport's
  /// `_cleanup()` already terminates through `onProcessTerminate`, and a
  /// redundant `taskkill`/`pkill` on a dead pid costs up to 3 seconds.
  bool isTracking(int pid) =>
      _jobs.containsKey(pid) || _processes.containsKey(pid);

  /// Attach [process] to the registry. Windows also creates a Job Object with
  /// KILL_ON_JOB_CLOSE, so an app crash cannot leave the tree orphaned.
  void attach(Process process) {
    final pid = process.pid;
    _processes[pid] = process;
    if (!Platform.isWindows) return;
    try {
      final job = WindowsJobObject.createForProcess(pid);
      if (job != null) _jobs[pid] = job;
    } catch (_) {
      // Best effort: terminateTree() falls back to taskkill /T.
    }
  }

  /// Terminate the whole tree rooted at [pid]: Job Object first (Windows),
  /// then `taskkill /F /T` / `pkill -TERM -P`, plus a direct kill as the last
  /// resort. Safe to call for an unknown or already-exited pid.
  Future<void> terminateTree(int pid) async {
    final job = _jobs.remove(pid);
    if (job != null) {
      var terminated = false;
      try {
        terminated = job.terminate();
      } catch (_) {
        terminated = false;
      }
      try {
        job.close();
      } catch (_) {}
      if (terminated) {
        _processes.remove(pid);
        return;
      }
    }

    // Tree-aware kill BEFORE the root dies. Once the parent exits, POSIX
    // children reparent to PID 1 (`pkill -P <pid>` then finds nothing) and
    // Windows `taskkill /T /PID` cannot resolve a dead pid either. If the
    // root has ALREADY exited before this cleanup runs, a pid-based sweep is
    // inherently best-effort on POSIX; Windows is still covered because the
    // Job Object owns every child (KILL_ON_JOB_CLOSE).
    if (Platform.isWindows) {
      try {
        await Process.run('taskkill', <String>[
          '/F',
          '/T',
          '/PID',
          '$pid',
        ], runInShell: false).timeout(const Duration(seconds: 3));
      } catch (_) {}
    } else {
      try {
        await Process.run('pkill', <String>[
          '-TERM',
          '-P',
          '$pid',
        ]).timeout(const Duration(seconds: 3));
      } catch (_) {}
    }

    // Last resort: kill the direct child if the tree sweep left it alive.
    final process = _processes.remove(pid);
    if (process != null) {
      try {
        process.kill(ProcessSignal.sigkill);
      } catch (_) {}
    }
  }

  /// Terminate every tracked tree but keep the guard armed.
  ///
  /// Used by `McpProvider.dispose()`: a provider tree can be torn down while
  /// the app keeps running (hot restart, widget tests), and new STDIO servers
  /// must still be protected afterwards.
  Future<void> drainAll() async {
    final pids = <int>{..._jobs.keys, ..._processes.keys};
    for (final pid in pids) {
      await terminateTree(pid);
    }
    _jobs.clear();
    _processes.clear();
  }

  /// Exit-path alias: terminate every tracked tree. Kept separate from
  /// [drainAll] so call sites read as "final shutdown" vs "provider teardown",
  /// but there is deliberately no permanent latch — a late `attach()` after a
  /// cancelled exit attempt must still be protected.
  Future<void> disposeAll() => drainAll();

  /// Clear the registry and close any leaked job handles (tests).
  @visibleForTesting
  void resetForTesting() {
    for (final job in _jobs.values) {
      try {
        job.close();
      } catch (_) {}
    }
    _jobs.clear();
    _processes.clear();
  }
}
