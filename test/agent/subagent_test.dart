import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/agent/agent_loop.dart';
import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/agent/subagent_context.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/core/services/api/chat_stream_chunk.dart';
import 'package:OmniChat/core/services/api/stream_cancellation.dart';
import 'package:OmniChat/core/services/tools/tool_result_caps.dart';

ChatStreamChunk _text(String content, {int total = 0}) =>
    ChatStreamChunk(content: content, isDone: false, totalTokens: total);

ChatStreamChunk _done({int total = 0}) =>
    ChatStreamChunk(content: '', isDone: true, totalTokens: total);

ChatStreamChunk _toolCall(String id, String name) => ChatStreamChunk(
  content: '',
  isDone: false,
  totalTokens: 0,
  toolCalls: [ToolCallInfo(id: id, name: name, arguments: const {})],
);

void main() {
  group('subagentChildTools', () {
    test('drops the excluded tools and keeps the rest', () {
      final parent = <Map<String, dynamic>>[
        {
          'type': 'function',
          'function': {'name': 'file_read'},
        },
        {
          'type': 'function',
          'function': {'name': spawnSubagentToolName},
        },
        {
          'type': 'function',
          'function': {'name': 'ask_user'},
        },
        {
          'type': 'function',
          'function': {'name': 'write_todos'},
        },
        {
          'type': 'function',
          'function': {'name': 'search_web'},
        },
        // Malformed entries are skipped, never crash the child list.
        <String, dynamic>{'type': 'function'},
      ];

      final child = subagentChildTools(parent);
      expect(child.map((d) => (d['function'] as Map)['name']).toList(), [
        'file_read',
        'search_web',
      ]);
      expect(subagentChildTools(null), isEmpty);
      expect(subagentChildTools(const []), isEmpty);
    });
  });

  group('SubagentLaunchConfig', () {
    test('child inherits transport fields and bumps the depth', () {
      const parent = SubagentLaunchConfig(
        providerKey: 'p',
        modelId: 'm',
        tools: <Map<String, dynamic>>[],
        extraHeaders: {'X-Test': '1'},
        extraBody: {'custom': true},
        maxTokens: 4096,
      );

      final child = parent.child(<Map<String, dynamic>>[]);
      expect(child.providerKey, 'p');
      expect(child.modelId, 'm');
      expect(child.extraHeaders, {'X-Test': '1'});
      expect(child.extraBody, {'custom': true});
      expect(child.maxTokens, 4096);
      expect(child.depth, 1);
      // The parent's depth is untouched: the snapshot is immutable.
      expect(parent.depth, 0);
    });
  });

  group('SubagentSpec', () {
    test(
      'normalizes arguments without capping positive maxSteps or tokenBudget',
      () {
        final spec = SubagentSpec.fromArguments(<String, dynamic>{
          'task': '  find the TODO markers  ',
          'role': 'code reviewer',
          'max_steps': 999,
          'token_budget': 500000,
        });
        expect(spec.task, 'find the TODO markers');
        expect(spec.role, 'code reviewer');
        expect(spec.maxSteps, 999);
        expect(spec.maxStepsExplicit, isTrue);
        expect(spec.tokenBudget, 500000);

        final low = SubagentSpec.fromArguments(<String, dynamic>{
          'task': 'x',
          'max_steps': 0,
          'token_budget': 500,
        });
        expect(low.maxSteps, 1);
        expect(low.maxStepsExplicit, isTrue);
        expect(low.tokenBudget, SubagentSpec.minTokenBudget);

        final byDefault = SubagentSpec.fromArguments(<String, dynamic>{
          'task': 'x',
        });
        expect(byDefault.maxSteps, SubagentSpec.defaultMaxSteps);
        expect(SubagentSpec.defaultMaxSteps, 50);
        expect(byDefault.maxStepsExplicit, isFalse);
        expect(byDefault.tokenBudget, isNull);
        expect(byDefault.role, isNull);

        for (final raw in [0, -100, '0', '-50']) {
          final zeroOrNeg = SubagentSpec.fromArguments(<String, dynamic>{
            'task': 'x',
            'token_budget': raw,
          });
          expect(zeroOrNeg.tokenBudget, isNull, reason: 'raw=$raw');
        }
      },
    );

    test('resolveBudgets respects profile defaults and ceilings', () {
      final omitted = SubagentSpec.fromArguments(<String, dynamic>{
        'task': 'x',
      });
      // Both unset -> default 50 & unlimited (null)
      expect(omitted.resolveBudgets(), (maxSteps: 50, tokenBudget: null));
      // Profile set & caller omitted -> profile value wins (even > 50)
      expect(
        omitted.resolveBudgets(
          profileMaxSteps: 1000,
          profileTokenBudget: 250000,
        ),
        (maxSteps: 1000, tokenBudget: 250000),
      );

      final explicit = SubagentSpec.fromArguments(<String, dynamic>{
        'task': 'x',
        'max_steps': 80,
        'token_budget': 150000,
      });
      // Profile unset -> caller value wins
      expect(explicit.resolveBudgets(), (maxSteps: 80, tokenBudget: 150000));
      // Both set -> min(caller, profile)
      expect(
        explicit.resolveBudgets(
          profileMaxSteps: 30,
          profileTokenBudget: 200000,
        ),
        (maxSteps: 30, tokenBudget: 150000),
      );
      expect(
        explicit.resolveBudgets(
          profileMaxSteps: 120,
          profileTokenBudget: 90000,
        ),
        (maxSteps: 80, tokenBudget: 90000),
      );
    });
  });

  group('SubagentRunner', () {
    test('starts from a fresh system+task context and returns only the '
        'final round summary', () async {
      final calls = <List<Map<String, dynamic>>>[];
      final runner = SubagentRunner(
        sendRound: (request) async {
          final messages = request.messages;
          calls.add(List<Map<String, dynamic>>.of(messages));
          if (calls.length == 1) {
            return Stream<ChatStreamChunk>.fromIterable([
              _text('Let me inspect the file first.'),
              _toolCall('c1', 'file_read'),
              _done(),
            ]);
          }
          return Stream<ChatStreamChunk>.fromIterable([
            _text('The file contains the word alpha. '),
            _text('Summary complete.'),
            _done(total: 40),
          ]);
        },
        onToolCall: (call) async => 'alpha',
      );

      final outcome = await runner.run(
        const SubagentSpec(task: 'Summarise a.txt', role: 'reviewer'),
      );

      expect(outcome.status, 'finished');
      // The tool-round preamble is discarded; only the last round answers.
      expect(
        outcome.summary,
        'The file contains the word alpha. Summary complete.',
      );
      expect(outcome.toolCallCount, 1);
      expect(outcome.steps, 1);

      // First round: only the helper system prompt + the task. No parent
      // conversation messages are part of the request.
      expect(calls.first, hasLength(2));
      expect(calls.first[0]['role'], 'system');
      expect(calls.first[0]['content'], contains('subagent'));
      expect(calls.first[0]['content'], contains('reviewer'));
      expect(calls.first[1]['role'], 'user');
      expect(calls.first[1]['content'], contains('Summarise a.txt'));

      // Second round: the kernel appended the assistant tool_calls message and
      // the tool result to the helper's own working list.
      expect(calls[1], hasLength(4));
      expect(calls[1][2]['role'], 'assistant');
      expect(calls[1][3]['role'], 'tool');
      expect(calls[1][3]['content'], 'alpha');
    });

    test(
      'stops at its own step ceiling and reports a partial summary',
      () async {
        var rounds = 0;
        final runner = SubagentRunner(
          sendRound: (request) async {
            final messages = request.messages;
            rounds++;
            return Stream<ChatStreamChunk>.fromIterable([
              _text('round $rounds'),
              _toolCall('c$rounds', 'file_read'),
              _done(),
            ]);
          },
          onToolCall: (call) async => 'ok',
        );

        final outcome = await runner.run(
          const SubagentSpec(task: 'loop', maxSteps: 2),
        );

        expect(rounds, 2);
        expect(outcome.status, 'max_steps');
        expect(outcome.steps, 2);
        expect(outcome.toolCallCount, 2);
        final json = jsonDecode(outcome.toToolResultJson()) as Map;
        expect(json['type'], 'subagent_result');
        expect(json['status'], 'max_steps');
        expect(json['note'], contains('limit'));
      },
    );

    test('times out with a partial summary instead of hanging', () async {
      // An open stream that never terminates: the deadline must cancel it.
      final hang = StreamController<ChatStreamChunk>();
      final hangingRunner = SubagentRunner(
        sendRound: (request) async {
          final messages = request.messages;
          hang.add(_text('Partial answer so far', total: 7));
          return hang.stream;
        },
        onToolCall: (call) async => 'ok',
      );

      final outcome = await hangingRunner.run(
        const SubagentSpec(task: 'hang', timeout: Duration(milliseconds: 80)),
      );
      await hang.close();

      expect(outcome.timedOut, isTrue);
      expect(outcome.status, 'timeout');
      expect(outcome.summary, 'Partial answer so far');
      expect(
        (jsonDecode(outcome.toToolResultJson()) as Map)['note'],
        contains('time limit'),
      );
    });

    test('reports transport errors as a structured outcome', () async {
      final runner = SubagentRunner(
        sendRound: (request) async => throw StateError('boom'),
        onToolCall: (call) async => 'ok',
      );

      final outcome = await runner.run(const SubagentSpec(task: 'fail'));

      expect(outcome.status, 'error');
      expect(outcome.error, contains('boom'));
      final json = jsonDecode(outcome.toToolResultJson()) as Map;
      expect(json['type'], 'subagent_result');
      expect(json['error'], contains('boom'));
    });

    test('runs helpers one at a time across concurrent generations', () async {
      var active = 0;
      var maxActive = 0;

      Future<SubagentRunner> makeRunner() async => SubagentRunner(
        sendRound: (request) async {
          final messages = request.messages;
          active++;
          if (active > maxActive) maxActive = active;
          await Future<void>.delayed(const Duration(milliseconds: 30));
          active--;
          return Stream<ChatStreamChunk>.fromIterable([_text('done'), _done()]);
        },
        onToolCall: (call) async => 'ok',
      );

      final a = await makeRunner();
      final b = await makeRunner();
      await Future.wait([
        a.run(const SubagentSpec(task: 'one')),
        b.run(const SubagentSpec(task: 'two')),
      ]);

      expect(maxActive, 1);
    });

    test(
      'stops at a round boundary when the generation is cancelled',
      () async {
        var cancelled = false;
        final runner = SubagentRunner(
          sendRound: (request) async {
            final messages = request.messages;
            return Stream<ChatStreamChunk>.fromIterable([
              _text('working'),
              _toolCall('c1', 'file_read'),
              _done(),
            ]);
          },
          onToolCall: (call) async {
            cancelled = true;
            return 'ok';
          },
        );

        final outcome = await runner.run(
          const SubagentSpec(task: 'stop me'),
          isCancelled: () => cancelled,
        );

        expect(outcome.status, 'stopped');
        expect(outcome.summary, isEmpty);
        expect(
          (jsonDecode(outcome.toToolResultJson()) as Map)['note'],
          contains('stopped'),
        );
      },
    );

    test('reports a cancelled run as stopped even when the stream still ends '
        'cleanly', () async {
      var cancelled = false;
      final runner = SubagentRunner(
        sendRound: (request) async {
          final messages = request.messages;
          // The stop arrives while the round is in flight. The transport may
          // still end the stream without an error/terminal — the runner must
          // not report that as a finished helper.
          cancelled = true;
          return Stream<ChatStreamChunk>.fromIterable([
            _text('partial answer'),
            _done(),
          ]);
        },
        onToolCall: (call) async => 'ok',
      );

      final outcome = await runner.run(
        const SubagentSpec(task: 'cancel me'),
        isCancelled: () => cancelled,
      );

      expect(outcome.cancelled, isTrue);
      expect(outcome.status, 'stopped');
    });

    test(
      'a transport-level StreamCancelledException is reported as stopped',
      () async {
        final runner = SubagentRunner(
          sendRound: (request) async {
            throw const StreamCancelledException();
          },
          onToolCall: (call) async => 'ok',
        );

        // No isCancelled flag: the exception itself must be the cancellation
        // signal, not a generic transport error.
        final outcome = await runner.run(
          const SubagentSpec(task: 'cancel from transport'),
        );

        expect(outcome.cancelled, isTrue);
        expect(outcome.status, 'stopped');
      },
    );

    test(
      'independent usage accounting does not inherit parent tokens',
      () async {
        final runner = SubagentRunner(
          sendRound: (request) async {
            final messages = request.messages;
            return Stream<ChatStreamChunk>.fromIterable([
              _text('answer', total: 120),
              _done(total: 120),
            ]);
          },
          onToolCall: (call) async => 'ok',
        );

        final outcome = await runner.run(const SubagentSpec(task: 'count'));
        expect(outcome.tokensUsed, 120);
      },
    );
  });

  test('clips an oversized summary without corrupting the JSON contract', () {
    final largeButAllowed = SubagentOutcome(
      summary: 'y' * 50000,
      stopReason: AgentRunStopReason.finished,
    );
    final largeRaw = largeButAllowed.toToolResultJson();
    final largeJson = jsonDecode(largeRaw) as Map;
    expect(largeJson['summary_truncated'], isNull);
    expect(
      ToolResultCaps.cap(toolName: spawnSubagentToolName, result: largeRaw),
      largeRaw,
    );

    final outcome = SubagentOutcome(
      summary: 'x' * (SubagentOutcome.maxSummaryChars + 500),
      stopReason: AgentRunStopReason.finished,
    );

    final raw = outcome.toToolResultJson();
    final json = jsonDecode(raw) as Map;
    expect(json['status'], 'finished');
    expect(json['summary_truncated'], isTrue);
    final summary = json['summary'] as String;
    expect(summary, contains('summary truncated'));
    // The whole payload must stay inside the spawn_subagent 68 KB tool cap, so
    // neither handler nor transport caps ever cut the encoded JSON itself.
    expect(raw.length, lessThanOrEqualTo(SubagentOutcome.maxEncodedChars));
    expect(raw.length, lessThanOrEqualTo(ToolResultCaps.subagentCapChars));
    expect(
      ToolResultCaps.cap(toolName: spawnSubagentToolName, result: raw),
      raw,
    );
  });

  test('system prompt demands a self-contained final summary', () {
    final prompt = buildSubagentSystemPrompt(
      role: 'researcher',
      maxSteps: 50,
      tokenBudget: 200000,
    );
    expect(prompt, contains('fresh'));
    expect(prompt, contains('Your role: researcher'));
    expect(prompt, contains('at most 50 tool rounds'));
    expect(prompt, contains('200000 tokens'));
    expect(prompt, contains('FINAL message is the deliverable'));
    expect(prompt, contains('approval_required'));
    expect(prompt, isNot(contains('1500')));
    final bare = buildSubagentSystemPrompt();
    expect(bare, isNot(contains('Your role:')));
    expect(bare, isNot(contains('Budget:')));
    expect(bare, isNot(contains('1500')));
  });

  test('injects lightweight low-step reminder only on last 2 rounds without '
      'polluting transcriptMessages', () async {
    final seenByTransport = <List<Map<String, dynamic>>>[];
    var round = 0;
    final runner = SubagentRunner(
      sendRound: (request) async {
        seenByTransport.add([
          for (final m in request.messages) Map<String, dynamic>.of(m),
        ]);
        round++;
        if (round <= 3) {
          return Stream<ChatStreamChunk>.fromIterable([
            _toolCall('c$round', 'file_read'),
            _done(),
          ]);
        }
        return Stream<ChatStreamChunk>.fromIterable([
          _text('final answer'),
          _done(),
        ]);
      },
      onToolCall: (call) async => 'tool_output_${call.toolCallId}',
    );

    final outcome = await runner.run(
      const SubagentSpec(task: 'inspect', maxSteps: 4),
    );
    expect(outcome.status, 'finished');
    expect(seenByTransport, hasLength(4));

    // Round 0 (remaining 4) & Round 1 (remaining 3): no reminder
    expect(
      seenByTransport[0].last['content'].toString(),
      isNot(contains('Step budget reminder')),
    );
    expect(
      seenByTransport[1].last['content'].toString(),
      isNot(contains('Step budget reminder')),
    );
    // Round 2 (remaining 2): 2-rounds-left reminder
    expect(
      seenByTransport[2].last['content'].toString(),
      contains('2 rounds remaining before the step limit (4 max)'),
    );
    // Round 3 (remaining 1): final-round reminder
    expect(
      seenByTransport[3].last['content'].toString(),
      contains('This is your final round (4/4)'),
    );

    // Stored session transcript must remain clean of ephemeral step reminders.
    final transcript = outcome.transcriptMessages!;
    for (final msg in transcript) {
      expect(
        msg['content'].toString(),
        isNot(contains('Step budget reminder')),
      );
    }
  });

  group('Timeout separation (roundIdleTimeout & toolTimeout)', () {
    test('exposes 30m whole-run, 5m round-idle, and 3m tool defaults', () {
      expect(SubagentSpec.defaultTimeout, const Duration(minutes: 30));
      expect(SubagentSpec.defaultRoundIdleTimeout, const Duration(minutes: 5));
      expect(SubagentSpec.defaultToolTimeout, const Duration(minutes: 3));
      const spec = SubagentSpec(task: 'defaults');
      expect(spec.timeout, const Duration(minutes: 30));
      expect(spec.roundIdleTimeout, const Duration(minutes: 5));
      expect(spec.toolTimeout, const Duration(minutes: 3));
    });

    test(
      'roundIdleTimeout allows actively streaming rounds beyond idle window',
      () async {
        final runner = SubagentRunner(
          sendRound: (_) async {
            Stream<ChatStreamChunk> gen() async* {
              for (var i = 0; i < 5; i++) {
                await Future<void>.delayed(const Duration(milliseconds: 20));
                yield _text('part$i ');
              }
              yield _done();
            }

            return gen();
          },
          onToolCall: (_) async => 'ok',
        );

        final outcome = await runner.run(
          const SubagentSpec(
            task: 'slow steady stream',
            roundIdleTimeout: Duration(milliseconds: 60),
            timeout: Duration(seconds: 2),
          ),
        );
        expect(outcome.status, 'finished');
        expect(outcome.timedOut, isFalse);
        expect(outcome.summary, 'part0 part1 part2 part3 part4');
      },
    );

    test(
      'roundIdleTimeout aborts a stalled stream and triggers wrap-up',
      () async {
        var aborted = false;
        final hang = StreamController<ChatStreamChunk>();
        final runner = SubagentRunner(
          sendRound: (_) async {
            hang.add(_text('partial before stall'));
            return hang.stream;
          },
          sendWrapUpRound: (_) async => Stream<ChatStreamChunk>.fromIterable([
            _text('wrapped up after idle timeout'),
            _done(),
          ]),
          onToolCall: (_) async => 'ok',
          onAbort: () => aborted = true,
        );

        final outcome = await runner.run(
          const SubagentSpec(
            task: 'stall stream',
            roundIdleTimeout: Duration(milliseconds: 50),
            timeout: Duration(seconds: 5),
            wrapUpTimeout: Duration(seconds: 1),
          ),
        );
        await hang.close();

        expect(aborted, isTrue);
        expect(outcome.timedOut, isTrue);
        expect(outcome.status, 'timeout');
        expect(outcome.summarySource, SubagentSummarySource.wrapUp);
        expect(outcome.summary, 'wrapped up after idle timeout');
      },
    );

    test('roundIdleTimeout aborts a hung sendRound future', () async {
      var aborted = false;
      final never = Completer<Stream<ChatStreamChunk>>();
      final runner = SubagentRunner(
        sendRound: (_) => never.future,
        onToolCall: (_) async => 'ok',
        onAbort: () => aborted = true,
      );

      final outcome = await runner.run(
        const SubagentSpec(
          task: 'hang sendRound',
          roundIdleTimeout: Duration(milliseconds: 40),
          timeout: Duration(seconds: 5),
          wrapUpTimeout: Duration.zero,
        ),
      );

      expect(aborted, isTrue);
      expect(outcome.timedOut, isTrue);
      expect(outcome.status, 'timeout');
    });

    test('roundIdleTimeout Duration.zero disables idle timeout', () async {
      final runner = SubagentRunner(
        sendRound: (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return Stream<ChatStreamChunk>.fromIterable([
            _text('completed without idle cap'),
            _done(),
          ]);
        },
        onToolCall: (_) async => 'ok',
      );

      final outcome = await runner.run(
        const SubagentSpec(
          task: 'no idle cap',
          roundIdleTimeout: Duration.zero,
          timeout: Duration(seconds: 2),
        ),
      );
      expect(outcome.status, 'finished');
      expect(outcome.summary, 'completed without idle cap');
    });

    test('toolTimeout returns structured tool_timeout so helper recovers and tracks zombie', () async {
      final hungTool = Completer<String>();
      final seenToolResults = <String>[];
      var zombieCount = 0;
      var round = 0;
      final runner = SubagentRunner(
        sendRound: (request) async {
          round++;
          if (round == 1) {
            return Stream<ChatStreamChunk>.fromIterable([
              _toolCall('c1', 'web_fetch'),
              _done(),
            ]);
          }
          for (final m in request.messages) {
            if (m['role'] == 'tool') {
              seenToolResults.add(m['content'].toString());
            }
          }
          return Stream<ChatStreamChunk>.fromIterable([
            _text('Recovered after tool timeout.'),
            _done(),
          ]);
        },
        onToolCall: (_) => hungTool.future,
        onZombie: (inFlight) => zombieCount = inFlight,
      );

      final outcome = await runner.run(
        const SubagentSpec(
          task: 'fetch slow page',
          toolTimeout: Duration(milliseconds: 40),
          toolSettleGrace: Duration(milliseconds: 30),
          timeout: Duration(seconds: 5),
        ),
      );

      expect(outcome.status, 'finished');
      expect(outcome.timedOut, isFalse);
      expect(outcome.summary, 'Recovered after tool timeout.');
      expect(zombieCount, 1);
      expect(seenToolResults, hasLength(1));
      final err = jsonDecode(seenToolResults.single) as Map<String, dynamic>;
      expect(err['type'], 'tool_error');
      expect(err['error'], 'tool_timeout');
      expect(err['tool'], 'web_fetch');
      // Release the hung tool cleanly after verification.
      hungTool.complete('late');
    });

    test('toolTimeout Duration.zero disables per-tool timeout', () async {
      var round = 0;
      final runner = SubagentRunner(
        sendRound: (_) async {
          round++;
          if (round == 1) {
            return Stream<ChatStreamChunk>.fromIterable([
              _toolCall('c1', 'file_read'),
              _done(),
            ]);
          }
          return Stream<ChatStreamChunk>.fromIterable([
            _text('done after slow tool'),
            _done(),
          ]);
        },
        onToolCall: (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return 'ok';
        },
      );

      final outcome = await runner.run(
        const SubagentSpec(
          task: 'slow tool ok',
          toolTimeout: Duration.zero,
          timeout: Duration(seconds: 2),
        ),
      );
      expect(outcome.status, 'finished');
      expect(outcome.summary, 'done after slow tool');
    });

    test(
      'tool internal TimeoutException is not misclassified as spec.toolTimeout',
      () async {
        final seenToolResults = <String>[];
        var zombieCount = 0;
        var round = 0;
        final runner = SubagentRunner(
          sendRound: (request) async {
            round++;
            if (round == 1) {
              return Stream<ChatStreamChunk>.fromIterable([
                _toolCall('c1', 'web_fetch'),
                _done(),
              ]);
            }
            for (final m in request.messages) {
              if (m['role'] == 'tool') {
                seenToolResults.add(m['content'].toString());
              }
            }
            return Stream<ChatStreamChunk>.fromIterable([
              _text('Handled inner timeout.'),
              _done(),
            ]);
          },
          onToolCall: (_) async =>
              throw TimeoutException('inner HTTP head timeout'),
          onZombie: (inFlight) => zombieCount = inFlight,
        );

        final outcome = await runner.run(
          const SubagentSpec(
            task: 'inner timeout',
            toolTimeout: Duration(seconds: 5),
            timeout: Duration(seconds: 5),
          ),
        );

        expect(outcome.status, 'finished');
        expect(zombieCount, 0);
        expect(seenToolResults, hasLength(1));
        final err = jsonDecode(seenToolResults.single) as Map<String, dynamic>;
        expect(err['error'], 'execution_error');
        expect(err['message'], contains('inner HTTP head timeout'));
      },
    );

    test(
      'late events after roundIdleTimeout do not throw StateError or re-abort',
      () async {
        var abortCount = 0;
        final hang = StreamController<ChatStreamChunk>();
        final runner = SubagentRunner(
          sendRound: (_) async {
            hang.add(_text('first chunk'));
            return hang.stream;
          },
          onToolCall: (_) async => 'ok',
          onAbort: () => abortCount++,
        );

        final outcome = await runner.run(
          const SubagentSpec(
            task: 'late event after idle timeout',
            roundIdleTimeout: Duration(milliseconds: 40),
            timeout: Duration(seconds: 5),
            wrapUpTimeout: Duration.zero,
          ),
        );

        // Push an extra chunk after the stream closed due to idle timeout.
        hang.add(_text('late chunk'));
        await Future<void>.delayed(const Duration(milliseconds: 60));
        await hang.close();

        expect(outcome.timedOut, isTrue);
        expect(abortCount, 1);
      },
    );

    test('SubagentSpec parses optional agent and allowed_tools cleanly', () {
      final adHoc = SubagentSpec.fromArguments(<String, dynamic>{
        'task': 'audit auth',
        'role': 'Security Auditor',
        'allowed_tools': [' file_read ', '', null, 'file_grep'],
      });
      expect(adHoc.profileId, isNull);
      expect(adHoc.isAdHoc, isTrue);
      expect(adHoc.allowedTools, <String>{'file_read', 'file_grep'});

      final pureReasoning = SubagentSpec.fromArguments(<String, dynamic>{
        'task': 'brainstorm names',
        'allowed_tools': <dynamic>[],
      });
      expect(pureReasoning.isAdHoc, isTrue);
      expect(pureReasoning.allowedTools, <String>{});

      final preset = SubagentSpec.fromArguments(<String, dynamic>{
        'task': 'review diff',
        'agent': 'reviewer',
      });
      expect(preset.profileId, 'reviewer');
      expect(preset.isAdHoc, isFalse);
      expect(preset.allowedTools, isNull);
    });

    test('prompts omit [Profile:] for ad-hoc runs and emit read-only / no-tools rules', () {
      const adHoc = SubagentProfile(
        id: '',
        name: '',
        description: '',
        readOnly: true,
        allowedTools: <String>{},
      );
      final sysPrompt = buildSubagentSystemPrompt(
        profile: adHoc,
        maxSteps: 50,
        tokenBudget: 20000,
      );
      expect(sysPrompt, isNot(contains('[Profile:')));
      expect(sysPrompt, contains('- Read-only mode:'));
      expect(sysPrompt, contains('- No tools are available for this task'));
      expect(sysPrompt, contains('20000 tokens'));
      expect(sysPrompt, isNot(contains('tool rounds')));
      expect(sysPrompt, isNot(contains('approval_required')));
      expect(sysPrompt, isNot(contains('verify with tools')));
      expect(sysPrompt, isNot(contains('with your own tool calls')));
      expect(sysPrompt, isNot(contains('1500')));

      final noToolsConvPrompt = buildSubagentSystemPrompt(
        hasTools: false,
        contextMode: SubagentContextMode.conversation,
        maxSteps: 50,
      );
      expect(
        noToolsConvPrompt,
        contains('- No tools are available for this task'),
      );
      expect(noToolsConvPrompt, isNot(contains('with your own tools')));
      expect(noToolsConvPrompt, isNot(contains('tool rounds')));
      expect(noToolsConvPrompt, isNot(contains('approval_required')));
      expect(noToolsConvPrompt, isNot(contains('1500')));

      final forkMsg = buildSubagentForkTaskMessage(
        task: 'reason only',
        profile: adHoc,
      );
      expect(forkMsg, isNot(contains('[Profile:')));
      expect(forkMsg, contains('- Read-only mode:'));
      expect(forkMsg, contains('- Permitted tools: NONE.'));
      expect(forkMsg, isNot(contains('1500')));

      // Narrowing a preset with non-empty instructions still surfaces the
      // explicit Read-only mode rule.
      final narrowedCoder = SubagentProfiles.builtIn('coder')
          .copyWith(readOnly: true);
      final narrowedPrompt = buildSubagentSystemPrompt(profile: narrowedCoder);
      expect(narrowedPrompt, contains('[Profile: Coder]'));
      expect(narrowedPrompt, contains('- Read-only mode:'));
    });
  });
}
