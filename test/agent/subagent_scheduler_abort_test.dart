import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/agent/subagent_scheduler.dart';

void main() {
  group('GlobalSemaphore abort race', () {
    test(
      'an aborted waiter is never granted after the holder releases',
      () async {
        final gate = GlobalSemaphore();
        final held = await gate.acquire(limit: 1);
        expect(held, isNotNull);

        final abort = Completer<void>();
        var isAborted = false;
        final waiter = gate.acquire(
          limit: 1,
          abort: abort.future,
          isAborted: () => isAborted,
        );
        isAborted = true;
        abort.complete();
        held!.release();

        expect(await waiter, isNull);
        expect(gate.inUse, 0);
        expect(gate.waiting, 0);
      },
    );
  });

  group('WorkspaceRwLock abort race', () {
    test(
      'an aborted writer never takes the lock or leaks the bucket',
      () async {
        final lock = WorkspaceRwLock();
        final held = await lock.acquire(bucket: 'w', write: true);
        expect(held, isNotNull);

        final abort = Completer<void>();
        var isAborted = false;
        final waiter = lock.acquire(
          bucket: 'w',
          write: true,
          abort: abort.future,
          isAborted: () => isAborted,
        );
        isAborted = true;
        abort.complete();
        held!.release();

        expect(await waiter, isNull);
        expect(lock.isWriteLocked('w'), isFalse);
        expect(lock.readersFor('w'), 0);
        expect(lock.bucketCount, 0);
      },
    );
  });

  group('SubagentExecutionScheduler abort', () {
    test('isAborted before acquiring never runs the action', () async {
      final scheduler = SubagentExecutionScheduler();
      var ran = false;
      final result = await scheduler.runMeasured<int>(
        () async {
          ran = true;
          return 1;
        },
        readOnly: true,
        workspacePath: 'w',
        sessionId: 's',
        isAborted: () => true,
      );

      expect(result.value, isNull);
      expect(ran, isFalse);
      expect(scheduler.sessionGateCount, 0);
      expect(scheduler.workspaceLock.bucketCount, 0);
    });

    test('idle session gates and workspace buckets are dropped', () async {
      final scheduler = SubagentExecutionScheduler();
      final result = await scheduler.runMeasured<int>(
        () async => 42,
        readOnly: true,
        workspacePath: 'w',
        sessionId: 's',
      );

      expect(result.value, 42);
      expect(scheduler.sessionGateCount, 0);
      expect(scheduler.workspaceLock.bucketCount, 0);
    });

    test('a session gate stays alive while a follow-up is queued', () async {
      final scheduler = SubagentExecutionScheduler();
      final firstStarted = Completer<void>();
      final firstRelease = Completer<void>();
      final first = scheduler.runMeasured<int>(
        () async {
          firstStarted.complete();
          await firstRelease.future;
          return 1;
        },
        readOnly: true,
        sessionId: 's',
      );
      await firstStarted.future;

      final second = scheduler.runMeasured<int>(
        () async => 2,
        readOnly: true,
        sessionId: 's',
      );
      await Future<void>.delayed(Duration.zero);
      expect(scheduler.sessionGateCount, 1);

      firstRelease.complete();
      expect((await first).value, 1);
      expect((await second).value, 2);
      expect(scheduler.sessionGateCount, 0);
    });

    test('a workspace bucket stays alive while a reader is queued', () async {
      final scheduler = SubagentExecutionScheduler();
      final writerStarted = Completer<void>();
      final writerRelease = Completer<void>();
      final writer = scheduler.runMeasured<int>(
        () async {
          writerStarted.complete();
          await writerRelease.future;
          return 1;
        },
        readOnly: false,
        workspacePath: 'w',
      );
      await writerStarted.future;

      final reader = scheduler.runMeasured<int>(
        () async => 2,
        readOnly: true,
        workspacePath: 'w',
      );
      await Future<void>.delayed(Duration.zero);
      expect(scheduler.workspaceLock.bucketCount, 1);

      writerRelease.complete();
      expect((await writer).value, 1);
      expect((await reader).value, 2);
      expect(scheduler.workspaceLock.bucketCount, 0);
    });
  });
}
