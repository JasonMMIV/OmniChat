import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mcp_client/mcp_client.dart' as mcp;

import 'package:OmniChat/core/services/mcp/chrome_devtools_mcp_spec.dart';
import 'package:OmniChat/core/services/mcp/scoped_mcp_pool.dart';

ScopedMcpLaunchSpec _spec({String scope = ''}) =>
    ChromeDevToolsMcpSpec.buildLaunchSpec(
      isWindows: false,
      sourceEnv: const <String, String>{},
      scopeKey: scope,
    );

class _FakeConnector extends ScopedMcpConnector {
  _FakeConnector({this.failures = 0, this.connectDelay});

  int failures;
  final Duration? connectDelay;
  int connects = 0;
  int closes = 0;
  Map<String, dynamic>? lastArgs;

  @override
  Future<ScopedMcpConnection> connect(ScopedMcpLaunchSpec spec) async {
    connects++;
    if (connectDelay != null) await Future<void>.delayed(connectDelay!);
    if (failures > 0) {
      failures--;
      throw const ScopedMcpException('boom');
    }
    return ScopedMcpConnection(
      toolSchemas: <String, Map<String, dynamic>>{
        'click': <String, dynamic>{
          'type': 'object',
          'properties': <String, dynamic>{
            'pageId': <String, dynamic>{'type': 'integer'},
          },
        },
      },
      toolDescriptions: <String, String>{'click': 'Click an element'},
      callTool: (name, args) async {
        lastArgs = args;
        return mcp.CallToolResult(<mcp.Content>[
          mcp.TextContent(text: name == 'fail' ? 'bad' : 'ok'),
        ], isError: name == 'fail');
      },
      close: () async => closes++,
    );
  }
}

void main() {
  test('reuses one session per identical launch spec', () async {
    final connector = _FakeConnector();
    final pool = ScopedMcpPool.createForTesting(connector);
    addTearDown(pool.disposeAll);

    final first = await pool.acquire(_spec());
    final second = await pool.acquire(_spec());
    expect(identical(first, second), isTrue);
    expect(connector.connects, 1);
    expect(pool.sessionCount, 1);
  });

  test('de-duplicates concurrent acquires (single flight)', () async {
    final connector = _FakeConnector(
      connectDelay: const Duration(milliseconds: 30),
    );
    final pool = ScopedMcpPool.createForTesting(connector);
    addTearDown(pool.disposeAll);

    final sessions = await Future.wait(<Future<ScopedMcpSession>>[
      pool.acquire(_spec()),
      pool.acquire(_spec()),
      pool.acquire(_spec()),
    ]);
    expect(connector.connects, 1);
    expect(sessions.map((s) => s.key).toSet(), hasLength(1));
  });

  test('failures are not cached', () async {
    final connector = _FakeConnector(failures: 1);
    final pool = ScopedMcpPool.createForTesting(connector);
    addTearDown(pool.disposeAll);

    await expectLater(
      pool.acquire(_spec()),
      throwsA(isA<ScopedMcpException>()),
    );
    final session = await pool.acquire(_spec());
    expect(session.toolSchemas, contains('click'));
    expect(connector.connects, 2);
  });

  test('cancelling while connecting disposes the late session', () async {
    final connector = _FakeConnector(
      connectDelay: const Duration(milliseconds: 40),
    );
    final pool = ScopedMcpPool.createForTesting(connector);
    addTearDown(pool.disposeAll);
    final cancel = Completer<void>();

    final future = pool.acquire(_spec(), cancelWhen: cancel.future);
    cancel.complete();
    await expectLater(future, throwsA(isA<ScopedMcpCancelledException>()));
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(pool.sessionCount, 0);
    expect(connector.closes, 1);
  });

  test('repairs arguments before calling the tool', () async {
    final connector = _FakeConnector();
    final pool = ScopedMcpPool.createForTesting(connector);
    addTearDown(pool.disposeAll);

    final session = await pool.acquire(_spec());
    final out = await pool.callTool(session, 'click', <String, dynamic>{
      'pageId': '3',
    });
    expect(connector.lastArgs?['pageId'], 3);
    expect(out.text, 'ok');
    expect(out.images, isEmpty);
  });

  test(
    'isError results are preserved as text, not a transport failure',
    () async {
      final connector = _FakeConnector();
      final pool = ScopedMcpPool.createForTesting(connector);
      addTearDown(pool.disposeAll);

      final session = await pool.acquire(_spec());
      final out = await pool.callTool(
        session,
        'fail',
        const <String, dynamic>{},
      );
      expect(out.text, 'bad');
      expect(pool.sessionCount, 1);
    },
  );

  test('a JSON-RPC error does not evict the session', () async {
    final connector = _ErrorConnector(
      mcp.McpError('invalid params', code: -32602),
    );
    final pool = ScopedMcpPool.createForTesting(connector);
    addTearDown(pool.disposeAll);

    final session = await pool.acquire(_spec());
    final out = await pool.callTool(
      session,
      'click',
      const <String, dynamic>{},
    );
    expect(out.text, contains('mcp_protocol_error'));
    expect(out.text, contains('-32602'));
    expect(pool.sessionCount, 1);
  });

  test('a transport error evicts the session', () async {
    final connector = _ErrorConnector(
      const mcp.McpError('Transport disconnected'),
    );
    final pool = ScopedMcpPool.createForTesting(connector);
    addTearDown(pool.disposeAll);

    final session = await pool.acquire(_spec());
    await expectLater(
      pool.callTool(session, 'click', const <String, dynamic>{}),
      throwsA(isA<ScopedMcpException>()),
    );
    expect(pool.sessionCount, 0);
    expect(connector.closes, 1);
  });

  test('idle sessions are reaped', () async {
    final connector = _FakeConnector();
    final pool = ScopedMcpPool.createForTesting(
      connector,
      idleReapDuration: Duration.zero,
      reaperInterval: const Duration(milliseconds: 20),
    );
    addTearDown(pool.disposeAll);

    await pool.acquire(_spec());
    expect(pool.sessionCount, 1);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(pool.sessionCount, 0);
    expect(connector.closes, 1);
  });

  test('a timed-out connect closes the late connection', () async {
    final connector = _FakeConnector(
      connectDelay: const Duration(milliseconds: 120),
    );
    final pool = ScopedMcpPool.createForTesting(
      connector,
      connectTimeout: const Duration(milliseconds: 30),
    );
    addTearDown(pool.disposeAll);

    await expectLater(
      pool.acquire(_spec()),
      throwsA(isA<ScopedMcpException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 180));
    expect(pool.sessionCount, 0);
    expect(connector.closes, 1);
  });

  test('different scope keys never share a browser session', () async {
    final connector = _FakeConnector();
    final pool = ScopedMcpPool.createForTesting(connector);
    addTearDown(pool.disposeAll);

    final first = await pool.acquire(_spec(scope: 'conversation-a'));
    final second = await pool.acquire(_spec(scope: 'conversation-b'));
    expect(identical(first, second), isFalse);
    expect(pool.sessionCount, 2);
    expect(connector.connects, 2);

    final again = await pool.acquire(_spec(scope: 'conversation-a'));
    expect(identical(again, first), isTrue);
    expect(connector.connects, 2);
  });

  test('release is idempotent (Stop + finally can both release)', () async {
    final connector = _FakeConnector();
    final pool = ScopedMcpPool.createForTesting(connector);
    addTearDown(pool.disposeAll);

    final session = await pool.acquire(_spec());
    await pool.release(session);
    await pool.release(session);
    expect(session.isDisposed, isTrue);
    expect(pool.sessionCount, 0);
    expect(connector.closes, 1);
  });

  test('disposeAll closes everything and refuses new acquires', () async {
    final connector = _FakeConnector();
    final pool = ScopedMcpPool.createForTesting(connector);

    await pool.acquire(_spec());
    await pool.disposeAll();
    expect(pool.isDisposed, isTrue);
    expect(pool.sessionCount, 0);
    expect(connector.closes, 1);
    await expectLater(
      pool.acquire(_spec()),
      throwsA(isA<ScopedMcpException>()),
    );
  });
}

class _ErrorConnector extends ScopedMcpConnector {
  _ErrorConnector(this.error);

  final Object error;
  int closes = 0;

  @override
  Future<ScopedMcpConnection> connect(ScopedMcpLaunchSpec spec) async {
    return ScopedMcpConnection(
      toolSchemas: <String, Map<String, dynamic>>{
        'click': <String, dynamic>{'type': 'object'},
      },
      callTool: (name, args) async => throw error,
      close: () async => closes++,
    );
  }
}
