// PR 4 of docs/子代理並行實作計畫.md: same-round parallel tool execution in the
// agent-loop kernel.
//
// The kernel stays policy-free: it only consults the synchronous
// `canRunConcurrently` predicate. These tests pin the mechanics — batching,
// completion-order emission, ordered hooks/working, error isolation and the
// strict-serial default.

import 'dart:async';
import 'dart:convert';

import 'package:OmniChat/core/services/agent/agent_loop.dart';
import 'package:OmniChat/core/services/api/chat_stream_chunk.dart';
import 'package:flutter_test/flutter_test.dart';

class _Round {
  _Round(this.calls);

  final List<ToolCallInfo> calls;
  bool delivered = false;
}

Future<Stream<ChatStreamChunk>> _sendRound(
  List<_Round> rounds,
  List<Map<String, dynamic>> messages,
) async {
  for (final round in rounds) {
    if (round.delivered) continue;
    round.delivered = true;
    return Stream<ChatStreamChunk>.fromIterable(<ChatStreamChunk>[
      ChatStreamChunk(
        content: '',
        isDone: false,
        totalTokens: 0,
        toolCalls: round.calls,
      ),
    ]);
  }
  return Stream<ChatStreamChunk>.fromIterable(<ChatStreamChunk>[
    ChatStreamChunk(content: 'done', isDone: true, totalTokens: 1),
  ]);
}

ToolCallInfo _call(String id, String name) => ToolCallInfo(
  id: id,
  name: name,
  arguments: const <String, dynamic>{},
);

void main() {
  group('parallel batches', () {
    test('eligible siblings overlap and emit as they finish', () async {
      final rounds = <_Round>[
        _Round(<ToolCallInfo>[
          _call('1', 'read_slow'),
          _call('2', 'read_fast'),
        ]),
      ];
      final events = <AgentLoopEvent>[];
      final order = <String>[];
      var active = 0;
      var maxActive = 0;

      final stream = runAgentLoop(
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'go'},
        ],
        sendRound: (messages) => _sendRound(rounds, messages),
        onToolCall: (call) async {
          active++;
          if (active > maxActive) maxActive = active;
          await Future<void>.delayed(
            Duration(milliseconds: call.name == 'read_slow' ? 40 : 5),
          );
          active--;
          order.add(call.toolCallId);
          return 'ok-${call.toolCallId}';
        },
        options: AgentLoopOptions(canRunConcurrently: (_) => true),
      );
      await for (final event in stream) {
        events.add(event);
      }

      expect(maxActive, 2);
      // Completion order, not request order.
      expect(order, <String>['2', '1']);

      final executed = events
          .whereType<AgentToolExecutedEvent>()
          .map((e) => e.call.toolCallId)
          .toList();
      expect(executed, <String>['2', '1']);
    });

    test('a throwing call is isolated and does not cancel siblings', () async {
      final rounds = <_Round>[
        _Round(<ToolCallInfo>[
          _call('1', 'read_boom'),
          _call('2', 'read_ok'),
        ]),
      ];
      final results = <String, String>{};
      final stream = runAgentLoop(
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'go'},
        ],
        sendRound: (messages) => _sendRound(rounds, messages),
        onToolCall: (call) async {
          if (call.name == 'read_boom') throw StateError('kaboom');
          return 'fine';
        },
        options: AgentLoopOptions(canRunConcurrently: (_) => true),
      );
      await for (final event in stream) {
        if (event is AgentToolExecutedEvent) {
          results[event.call.toolCallId] = event.result;
        }
      }
      expect(results['2'], 'fine');
      final failed = jsonDecode(results['1']!) as Map<String, dynamic>;
      expect(failed['type'], 'tool_error');
      expect(failed['tool'], 'read_boom');
    });

    test('hooks and the working list keep the original call order', () async {
      final rounds = <_Round>[
        _Round(<ToolCallInfo>[
          _call('1', 'read_slow'),
          _call('2', 'read_fast'),
        ]),
      ];
      final hookOrder = <String>[];
      AgentRunFinishedEvent? finished;
      final stream = runAgentLoop(
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'go'},
        ],
        sendRound: (messages) => _sendRound(rounds, messages),
        onToolCall: (call) async {
          await Future<void>.delayed(
            Duration(milliseconds: call.name == 'read_slow' ? 30 : 1),
          );
          return 'ok-${call.toolCallId}';
        },
        options: AgentLoopOptions(canRunConcurrently: (_) => true),
        hooks: AgentLoopHooks(
          onToolExecuted: (call, result) async {
            hookOrder.add(call.toolCallId);
          },
        ),
      );
      await for (final event in stream) {
        if (event is AgentRunFinishedEvent) finished = event;
      }
      expect(hookOrder, <String>['1', '2']);
      final toolMessages = finished!.messages
          .where((m) => m['role'] == 'tool')
          .map((m) => m['tool_call_id'])
          .toList();
      expect(toolMessages, <String>['1', '2']);
    });

    test('ineligible calls form an order barrier', () async {
      final rounds = <_Round>[
        _Round(<ToolCallInfo>[
          _call('1', 'read_a'),
          _call('2', 'read_b'),
          _call('3', 'write_c'),
          _call('4', 'read_d'),
          _call('5', 'read_e'),
        ]),
      ];
      final order = <String>[];
      AgentRoundFinishedEvent? round;
      final stream = runAgentLoop(
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'go'},
        ],
        sendRound: (messages) => _sendRound(rounds, messages),
        onToolCall: (call) async {
          order.add(call.toolCallId);
          await Future<void>.delayed(const Duration(milliseconds: 5));
          return 'ok';
        },
        options: AgentLoopOptions(
          canRunConcurrently: (call) => call.name.startsWith('read'),
        ),
      );
      await for (final event in stream) {
        if (event is AgentRoundFinishedEvent) round = event;
      }
      // The writer must start only after both readers of the first batch.
      expect(order.indexOf('3'), greaterThan(order.indexOf('1')));
      expect(order.indexOf('3'), greaterThan(order.indexOf('2')));
      // And the second batch starts only after the writer.
      expect(order.indexOf('4'), greaterThan(order.indexOf('3')));
      expect(round?.parallelBatchCount, 2);
      expect(round?.roundSpawnCount, 4);
    });

    test('a single eligible call still runs alone', () async {
      final rounds = <_Round>[
        _Round(<ToolCallInfo>[_call('1', 'read_only')]),
      ];
      AgentRoundFinishedEvent? round;
      final stream = runAgentLoop(
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'go'},
        ],
        sendRound: (messages) => _sendRound(rounds, messages),
        onToolCall: (call) async => 'ok',
        options: AgentLoopOptions(canRunConcurrently: (_) => true),
      );
      await for (final event in stream) {
        if (event is AgentRoundFinishedEvent) round = event;
      }
      expect(round?.parallelBatchCount, 0);
      expect(round?.roundSpawnCount, 0);
    });

    test('null predicate keeps the historical serial order', () async {
      final rounds = <_Round>[
        _Round(<ToolCallInfo>[
          _call('1', 'read_slow'),
          _call('2', 'read_fast'),
        ]),
      ];
      final order = <String>[];
      var active = 0;
      var maxActive = 0;
      final stream = runAgentLoop(
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'go'},
        ],
        sendRound: (messages) => _sendRound(rounds, messages),
        onToolCall: (call) async {
          active++;
          if (active > maxActive) maxActive = active;
          order.add(call.toolCallId);
          await Future<void>.delayed(
            Duration(milliseconds: call.name == 'read_slow' ? 20 : 1),
          );
          active--;
          return 'ok';
        },
      );
      await for (final _ in stream) {}
      expect(maxActive, 1);
      expect(order, <String>['1', '2']);
    });

    test('emitCalls still yields one toolResults chunk per call', () async {
      final rounds = <_Round>[
        _Round(<ToolCallInfo>[
          _call('1', 'read_a'),
          _call('2', 'read_b'),
        ]),
      ];
      final resultChunks = <List<ToolResultInfo>>[];
      final stream = runAgentLoop(
        messages: const <Map<String, dynamic>>[
          {'role': 'user', 'content': 'go'},
        ],
        sendRound: (messages) => _sendRound(rounds, messages),
        onToolCall: (call) async => 'ok-${call.toolCallId}',
        options: AgentLoopOptions(
          canRunConcurrently: (_) => true,
          emitCalls: true,
        ),
      );
      await for (final event in stream) {
        if (event is AgentStreamEvent &&
            (event.chunk.toolResults ?? const []).isNotEmpty) {
          resultChunks.add(event.chunk.toolResults!);
        }
      }
      expect(resultChunks, hasLength(2));
      expect(
        resultChunks.expand((chunk) => chunk).map((r) => r.id).toSet(),
        <String>{'1', '2'},
      );
    });
  });
}
