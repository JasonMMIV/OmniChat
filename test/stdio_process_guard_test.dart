import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mcp_client/mcp_client.dart' as mcp;

import 'package:OmniChat/core/services/mcp/stdio_process_guard.dart';

void main() {
  final isWindows = Platform.isWindows;
  final shell = isWindows
      ? '${Platform.environment['SystemRoot'] ?? r'C:\Windows'}\\System32\\cmd.exe'
      : '/bin/sh';
  List<String> echoArgs(String text) =>
      isWindows ? <String>['/c', 'echo $text'] : <String>['-c', 'echo $text'];
  Map<String, String> minimalEnv() => isWindows
      ? <String, String>{
          'SystemRoot': Platform.environment['SystemRoot'] ?? r'C:\Windows',
          'ComSpec':
              Platform.environment['ComSpec'] ??
              r'C:\Windows\System32\cmd.exe',
          'PATH': Platform.environment['PATH'] ?? r'C:\Windows\System32',
        }
      : <String, String>{'PATH': '/usr/bin:/bin'};

  group('StdioTransportConfig (Phase 1 §2.1)', () {
    test('carries the environment-isolation flag and process callbacks', () {
      void onStarted(Process process) {}
      FutureOr<void> onTerminate(int pid) {}

      final config =
          mcp.TransportConfig.stdio(
                command: 'npx',
                includeParentEnvironment: false,
                onProcessStarted: onStarted,
                onProcessTerminate: onTerminate,
              )
              as mcp.StdioTransportConfig;

      expect(config.includeParentEnvironment, isFalse);
      expect(config.onProcessStarted, same(onStarted));
      expect(config.onProcessTerminate, same(onTerminate));
      expect(config.command, 'npx');
    });

    test('defaults to the historical inherited environment', () {
      final config =
          mcp.TransportConfig.stdio(command: 'npx') as mcp.StdioTransportConfig;
      expect(config.includeParentEnvironment, isTrue);
      expect(config.onProcessStarted, isNull);
      expect(config.onProcessTerminate, isNull);
    });
  });

  Future<void> waitFor(
    bool Function() predicate, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final sw = Stopwatch()..start();
    while (!predicate()) {
      if (sw.elapsed > timeout) fail('timed out waiting for condition');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  group('StdioClientTransport.create', () {
    test('forwards onProcessStarted and runs without parent env', () async {
      Process? started;
      final terminated = Completer<int>();
      final transport = await mcp.StdioClientTransport.create(
        command: shell,
        arguments: echoArgs('hello'),
        environment: minimalEnv(),
        includeParentEnvironment: false,
        onProcessStarted: (process) => started = process,
        onProcessTerminate: (pid) {
          if (!terminated.isCompleted) terminated.complete(pid);
        },
      );

      expect(started, isNotNull);
      expect(transport.recentStderr, isEmpty);
      // Wait for the child to exit; cleanup fires the terminate callback.
      final pid = await terminated.future.timeout(const Duration(seconds: 10));
      expect(pid, started!.pid);
      transport.close();
    });

    test('does not inherit the parent environment', () async {
      final parentValue = isWindows
          ? (Platform.environment['USERPROFILE'] ?? r'C:\Users\test')
          : (Platform.environment['HOME'] ?? '/home/test');
      final child = isWindows
          ? <String>['/c', 'echo %USERPROFILE% 1>&2']
          : <String>['-c', 'echo "\$HOME" 1>&2'];
      final transport = await mcp.StdioClientTransport.create(
        command: shell,
        arguments: child,
        environment: minimalEnv(),
        includeParentEnvironment: false,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(transport.recentStderr, isNot(contains(parentValue)));
      transport.close();
    });

    test('decodes non-UTF-8 stderr without killing the transport', () async {
      final powershell =
          '${Platform.environment['SystemRoot'] ?? r'C:\Windows'}\\System32\\WindowsPowerShell\\v1.0\\powershell.exe';
      final command = isWindows ? powershell : '/bin/sh';
      final args = isWindows
          ? <String>[
              '-NoProfile',
              '-Command',
              r'[Console]::OpenStandardError().Write([byte[]](0xFF,0xFE)); ',
            ]
          : <String>['-c', r"printf '\377\376' 1>&2"];
      final terminated = Completer<int>();
      final transport = await mcp.StdioClientTransport.create(
        command: command,
        arguments: args,
        environment: minimalEnv(),
        includeParentEnvironment: false,
        onProcessTerminate: (pid) {
          if (!terminated.isCompleted) terminated.complete(pid);
        },
      );
      await terminated.future.timeout(const Duration(seconds: 10));
      // The transport survived malformed bytes (no unhandled FormatException).
      expect(transport.recentStderr, isA<String>());
      transport.close();
    });

    test('keeps the last 8 KB of stderr', () async {
      final child = isWindows
          ? <String>[
              '/c',
              'for /L %i in (1,1,1000) do @echo 1234567890 1>&2',
            ]
          : <String>[
              '-c',
              r'i=0; while [ $i -lt 1000 ]; do echo 1234567890 1>&2; i=$((i+1)); done',
            ];
      final terminated = Completer<int>();
      final transport = await mcp.StdioClientTransport.create(
        command: shell,
        arguments: child,
        environment: minimalEnv(),
        includeParentEnvironment: false,
        onProcessTerminate: (pid) {
          if (!terminated.isCompleted) terminated.complete(pid);
        },
      );
      await terminated.future.timeout(const Duration(seconds: 10));
      await waitFor(() => transport.recentStderr.isNotEmpty);
      expect(transport.recentStderr.length, lessThanOrEqualTo(8192));
      expect(transport.recentStderr, contains('1234567890'));
      transport.close();
    });
  });

  group('StdioProcessGuard', () {
    final guard = StdioProcessGuard.instance;

    setUp(guard.resetForTesting);
    tearDown(guard.resetForTesting);

    test('tracks an attached process and forgets it after termination', () async {
      final process = await Process.start(
        shell,
        echoArgs('bye'),
        environment: minimalEnv(),
        includeParentEnvironment: false,
      );
      guard.attach(process);
      expect(guard.trackedCount, 1);

      await process.exitCode.timeout(const Duration(seconds: 10));
      await guard.terminateTree(process.pid);
      expect(guard.trackedCount, 0);
    });

    test('terminating an unknown pid is safe', () async {
      await guard.terminateTree(999999);
      expect(guard.trackedCount, 0);
    });

    test('disposeAll on an empty registry completes', () async {
      await guard.disposeAll();
      expect(guard.trackedCount, 0);
    });
  });
}
