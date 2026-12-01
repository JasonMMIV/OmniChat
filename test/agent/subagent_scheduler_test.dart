// PR 3 of docs/子代理並行實作計畫.md: the subagent lock DAG.
//
// Pure Dart: no provider tree, no HTTP. Every timing assertion uses an injected
// clock or a completer so the suite stays deterministic.

import 'dart:async';

import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/core/services/agent/subagent_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counts overlapping action bodies.
class _Tracker {
  int active = 0;
  int maxActive = 0;
  final List<String> order = <String>[];

  Future<void> run(String label, {int ms = 20}) async {
    active++;
    if (active > maxActive) maxActive = active;
    order.add(label);
    await Future<void>.delayed(Duration(milliseconds: ms));
    active--;
  }
}

SubagentExecutionScheduler _scheduler({
  DateTime Function()? clock,
  Duration cooldown = const Duration(minutes: 3),
}) => SubagentExecutionScheduler(
  clock: clock,
  providerCooldownDuration: cooldown,
  providerStaggerInterval: Duration.zero,
);

const List<String> _readTools = <String>[
  'file_read',
  'file_list',
  'search_web',
];

List<Map<String, dynamic>> _childTools(List<String> names) =>
    <Map<String, dynamic>>[
      for (final name in names)
        <String, dynamic>{
          'type': 'function',
          'function': <String, dynamic>{'name': name},
        },
    ];

void main() {
  group('WorkspaceRwLock.bucketFor', () {
    test('normalises separators, trailing slashes and empty input', () {
      expect(WorkspaceRwLock.bucketFor(null), '<none>');
      expect(WorkspaceRwLock.bucketFor('   '), '<none>');
      expect(
        WorkspaceRwLock.bucketFor('C:/Work/Proj/'),
        WorkspaceRwLock.bucketFor('c:/work/proj'),
      );
      expect(
        WorkspaceRwLock.bucketFor('C:/Work/Proj'),
        WorkspaceRwLock.bucketFor('C:/Work/Proj/'),
      );
    });
  });

  group('bounded concurrency', () {
    test('pure-read helpers run up to maxConcurrency', () async {
      final scheduler = _scheduler();
      final tracker = _Tracker();
      Future<GateRunResult<void>> run() => scheduler.runMeasured<void>(
        () => tracker.run('read'),
        readOnly: true,
        workspacePath: '/ws',
        providerKey: 'p',
        maxConcurrency: 2,
      );
      await Future.wait(<Future<GateRunResult<void>>>[run(), run(), run()]);
      expect(tracker.maxActive, 2);
    });

    test('setting 1 keeps the historical serial behaviour', () async {
      final scheduler = _scheduler();
      final tracker = _Tracker();
      Future<GateRunResult<void>> run() => scheduler.runMeasured<void>(
        () => tracker.run('read'),
        readOnly: true,
        workspacePath: '/ws',
        providerKey: 'p',
        maxConcurrency: 1,
      );
      await Future.wait(<Future<GateRunResult<void>>>[run(), run()]);
      expect(tracker.maxActive, 1);
      expect(tracker.order, hasLength(2));
    });
  });

  group('workspace lock', () {
    test('a writer excludes a same-workspace reader', () async {
      final scheduler = _scheduler();
      final tracker = _Tracker();
      final writer = scheduler.runMeasured<void>(
        () => tracker.run('write', ms: 40),
        readOnly: false,
        workspacePath: '/ws',
        providerKey: 'p',
        maxConcurrency: 2,
      );
      await Future<void>.delayed(Duration.zero);
      final reader = scheduler.runMeasured<void>(
        () => tracker.run('read', ms: 10),
        readOnly: true,
        workspacePath: '/ws',
        providerKey: 'p',
        maxConcurrency: 2,
      );
      await Future.wait(<Future<GateRunResult<void>>>[writer, reader]);
      expect(tracker.maxActive, 1);
      expect(tracker.order, <String>['write', 'read']);
    });

    test('different workspaces do not block each other', () async {
      final scheduler = _scheduler();
      final tracker = _Tracker();
      final a = scheduler.runMeasured<void>(
        () => tracker.run('a', ms: 30),
        readOnly: false,
        workspacePath: '/ws-a',
        providerKey: 'p',
        maxConcurrency: 2,
      );
      final b = scheduler.runMeasured<void>(
        () => tracker.run('b', ms: 30),
        readOnly: false,
        workspacePath: '/ws-b',
        providerKey: 'p',
        maxConcurrency: 2,
      );
      await Future.wait(<Future<GateRunResult<void>>>[a, b]);
      expect(tracker.maxActive, 2);
    });
  });

  group('session lock', () {
    test('the same session id never overlaps', () async {
      final scheduler = _scheduler();
      final tracker = _Tracker();
      Future<GateRunResult<void>> run() => scheduler.runMeasured<void>(
        () => tracker.run('resume'),
        readOnly: true,
        sessionId: 's1',
        providerKey: 'p',
        maxConcurrency: 2,
      );
      await Future.wait(<Future<GateRunResult<void>>>[run(), run()]);
      expect(tracker.maxActive, 1);
    });

    test('different session ids stay independent', () async {
      final scheduler = _scheduler();
      final tracker = _Tracker();
      await Future.wait(<Future<GateRunResult<void>>>[
        scheduler.runMeasured<void>(
          () => tracker.run('s1'),
          readOnly: true,
          sessionId: 's1',
          providerKey: 'p',
          maxConcurrency: 2,
        ),
        scheduler.runMeasured<void>(
          () => tracker.run('s2'),
          readOnly: true,
          sessionId: 's2',
          providerKey: 'p',
          maxConcurrency: 2,
        ),
      ]);
      expect(tracker.maxActive, 2);
    });
  });

  group('ProviderConcurrencyGuard', () {
    test('429 degrades only the reported provider and recovers', () async {
      var now = DateTime(2026, 12, 1, 12);
      final guard = ProviderConcurrencyGuard(
        clock: () => now,
        staggerInterval: Duration.zero,
      );
      expect(guard.effectiveLimit('A', 3), 3);
      expect(guard.effectiveLimit('B', 3), 3);

      guard.reportRateLimit('A');
      expect(guard.isCoolingDown('A'), isTrue);
      expect(guard.effectiveLimit('A', 3), 1);
      expect(guard.effectiveLimit('B', 3), 3);

      now = now.add(const Duration(minutes: 2, seconds: 59));
      expect(guard.effectiveLimit('A', 3), 1);
      now = now.add(const Duration(seconds: 2));
      expect(guard.isCoolingDown('A'), isFalse);
      expect(guard.effectiveLimit('A', 3), 3);
    });

    test('a long Retry-After extends the window without shortening it', () {
      var now = DateTime(2026, 12, 1, 12);
      final guard = ProviderConcurrencyGuard(
        clock: () => now,
        staggerInterval: Duration.zero,
      );
      guard.reportRateLimit('A', retryAfterMs: 10 * 60 * 1000);
      now = now.add(const Duration(minutes: 5));
      expect(guard.isCoolingDown('A'), isTrue);
      guard.reportRateLimit('A', retryAfterMs: 1000);
      now = now.add(const Duration(minutes: 5, seconds: 1));
      expect(guard.isCoolingDown('A'), isFalse);
    });

    test('degradation does not interrupt a running helper', () async {
      var now = DateTime(2026, 12, 1, 12);
      final scheduler = _scheduler(clock: () => now);
      final started = Completer<void>();
      final release = Completer<void>();
      final first = scheduler.runMeasured<bool>(
        () async {
          started.complete();
          await release.future;
          return true;
        },
        readOnly: true,
        providerKey: 'A',
        maxConcurrency: 3,
      );
      await started.future;
      scheduler.reportRateLimit('A', retryAfterMs: 1000);
      release.complete();
      final result = await first;
      expect(result.value, isTrue);
      expect(scheduler.isProviderCoolingDown('A'), isTrue);
    });

    test('scheduler exposes degradation for the transport callback', () {
      var now = DateTime(2026, 12, 1, 12);
      final scheduler = _scheduler(clock: () => now);
      scheduler.reportRateLimit('p', retryAfterMs: 1500);
      expect(scheduler.providerGuard.effectiveLimit('p', 3), 1);
      expect(scheduler.providerGuard.effectiveLimit('other', 3), 3);
    });
  });

  group('abort while queued', () {
    test('releases the outer locks and never runs the action', () async {
      final scheduler = _scheduler();
      final release = Completer<void>();
      final holder = scheduler.runMeasured<void>(
        () => release.future,
        readOnly: false,
        workspacePath: '/ws',
        providerKey: 'p',
        maxConcurrency: 1,
      );
      await Future<void>.delayed(Duration.zero);

      final abort = Completer<void>();
      var ran = false;
      final queued = scheduler.runMeasured<bool>(
        () async {
          ran = true;
          return true;
        },
        readOnly: false,
        workspacePath: '/ws',
        providerKey: 'p',
        maxConcurrency: 1,
        abort: abort.future,
      );
      await Future<void>.delayed(Duration.zero);
      abort.complete();
      final skipped = await queued;
      expect(skipped.value, isNull);
      expect(ran, isFalse);

      release.complete();
      await holder;

      // The locks are free again: a fresh run gets a turn.
      final next = await scheduler.runMeasured<bool>(
        () async => true,
        readOnly: false,
        workspacePath: '/ws',
        providerKey: 'p',
        maxConcurrency: 1,
      );
      expect(next.value, isTrue);
      expect(scheduler.globalSemaphore.inUse, 0);
      expect(scheduler.workspaceLock.isWriteLocked('/ws'), isFalse);
    });
  });

  group('SerialGate façade', () {
    test('delegates to a scheduler with concurrency 1', () async {
      final gate = SerialGate();
      final tracker = _Tracker();
      await Future.wait(<Future<void>>[
        gate.run<void>(() => tracker.run('a')).then((_) {}),
        gate.run<void>(() => tracker.run('b')).then((_) {}),
      ]);
      expect(tracker.maxActive, 1);
    });

    test('abort while queued returns null', () async {
      final gate = SerialGate();
      final release = Completer<void>();
      final holder = gate.run<void>(() => release.future);
      await Future<void>.delayed(Duration.zero);
      final abort = Completer<void>();
      var ran = false;
      final queued = gate.run<bool>(() async {
        ran = true;
        return true;
      }, abort: abort.future);
      await Future<void>.delayed(Duration.zero);
      abort.complete();
      expect(await queued, isNull);
      expect(ran, isFalse);
      release.complete();
      await holder;
    });
  });

  group('read-only verdict', () {
    test('pure-read and zero-tool sets qualify', () {
      expect(
        isSubagentReadOnlyEffective(childTools: _childTools(_readTools)),
        isTrue,
      );
      expect(
        isSubagentReadOnlyEffective(childTools: const <Map<String, dynamic>>[]),
        isTrue,
      );
    });

    test('aliases normalise before matching', () {
      expect(
        isSubagentReadOnlyEffective(
          childTools: _childTools(<String>['fetch_url', 'web_search']),
        ),
        isTrue,
      );
    });

    test('write, shell and any MCP/unknown tool disqualify', () {
      expect(
        isSubagentReadOnlyEffective(
          childTools: _childTools(<String>['file_read', 'file_write']),
        ),
        isFalse,
      );
      expect(
        isSubagentReadOnlyEffective(
          childTools: _childTools(<String>['shell_run']),
        ),
        isFalse,
      );
      expect(
        isSubagentReadOnlyEffective(
          childTools: _childTools(<String>['slack_post_message']),
        ),
        isFalse,
      );
    });

    test('Cache-Safe Fork judges the child list, not the wire list', () {
      // wireTools keeps the parent's tools for the KV-cache prefix; childTools
      // is the enforced list. Only childTools may decide parallelism.
      const wire = <Map<String, dynamic>>[
        <String, dynamic>{
          'type': 'function',
          'function': <String, dynamic>{'name': 'file_write'},
        },
      ];
      expect(
        isSubagentReadOnlyEffective(
          childTools: _childTools(<String>['file_read']),
        ),
        isTrue,
        reason: 'wire list must be irrelevant',
      );
      expect(isSubagentReadOnlyEffective(childTools: wire), isFalse);
    });
  });

  group('resolveEffectiveAllowedTools', () {
    test('null everywhere means unrestricted', () {
      expect(
        resolveEffectiveAllowedTools(
          profileAllowed: null,
          readOnly: false,
          baseExcluded: subagentExcludedToolNames,
        ),
        isNull,
      );
    });

    test('intersects every source and drops excluded/write tools', () {
      final effective = resolveEffectiveAllowedTools(
        profileAllowed: <String>{'file_read', 'file_grep', 'file_delete'},
        sessionAllowed: <String>{'file_read', 'file_grep', 'file_delete'},
        requested: <String>{'file_read', 'file_grep'},
        readOnly: true,
        availableChildNames: <String>{'file_read', 'file_grep', 'file_delete'},
        baseExcluded: subagentExcludedToolNames,
      );
      expect(effective, <String>{'file_read', 'file_grep'});
    });

    test('restricts to advertised tools when available', () {
      final effective = resolveEffectiveAllowedTools(
        profileAllowed: <String>{'file_read', 'not_advertised'},
        readOnly: false,
        availableChildNames: <String>{'file_read'},
        baseExcluded: subagentExcludedToolNames,
      );
      expect(effective, <String>{'file_read'});
    });

    test('drops base-excluded tools even without a profile allowlist', () {
      final effective = resolveEffectiveAllowedTools(
        profileAllowed: null,
        requested: <String>{'file_read', 'ask_user', 'spawn_subagent'},
        readOnly: false,
        baseExcluded: subagentExcludedToolNames,
      );
      expect(effective, <String>{'file_read'});
    });
  });
}
