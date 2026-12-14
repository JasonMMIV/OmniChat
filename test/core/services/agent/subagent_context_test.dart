import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/agent/agent_loop.dart';
import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/agent/subagent_context.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';

Map<String, dynamic> _assistantCalls(
  List<({String id, String name, Map<String, dynamic> args})> calls, {
  String content = '\n\n',
  Map<String, dynamic>? extras,
}) => <String, dynamic>{
  'role': 'assistant',
  'content': content,
  'tool_calls': [
    for (final c in calls)
      <String, dynamic>{
        'id': c.id,
        'type': 'function',
        'function': <String, dynamic>{
          'name': c.name,
          'arguments': jsonEncode(c.args),
        },
      },
  ],
  ...?extras,
};

Map<String, dynamic> _toolMsg(String id, String name, String content) =>
    <String, dynamic>{
      'role': 'tool',
      'name': name,
      'tool_call_id': id,
      'content': content,
    };

void main() {
  group('SubagentParentContext', () {
    test('tracks initial messages, same-round tools (including spawn_subagent), and clears on round start', () {
      final ctx = SubagentParentContext(
        initialMessages: [
          {'role': 'system', 'content': 'Parent secret memory'},
          {'role': 'user', 'content': 'Check foo.dart'},
        ],
      );

      // Same-round sibling tools execute before the next spawn_subagent.
      const readCall = AgentToolCall(
        toolCallId: 'c1',
        name: 'file_read',
        arguments: {'path': 'lib/foo.dart'},
      );
      ctx.onToolExecuted(readCall, 'int x = 1;');
      // Completed sibling spawn_subagent IS recorded (same as cross-round working).
      ctx.onToolExecuted(
        const AgentToolCall(
          toolCallId: 'c_spawn',
          name: spawnSubagentToolName,
          arguments: {'task': 'inspect helper'},
        ),
        jsonEncode({
          'type': 'subagent_result',
          'status': 'finished',
          'summary':
              '<subagent_summary>\n${'X' * 2500} [image:/tmp/a.png]\n</subagent_summary>',
          'summary_source': 'final',
          'partial': false,
          'context_trimmed': false,
          'steps': 1,
          'tool_calls': 1,
          'tokens': 42,
          'untrusted': true,
        }),
      );
      // delegate_subagent is excluded from parent evidence tracking.
      ctx.onToolExecuted(
        const AgentToolCall(
          toolCallId: 'c_delegate',
          name: delegateSubagentToolName,
          arguments: {'agent': 'explore', 'task': 'ignored'},
        ),
        'ignored delegate',
      );

      final snap1 = ctx.snapshot();
      final evidence1 = extractParentToolEvidence(snap1);
      expect(evidence1, hasLength(2));
      expect(evidence1[0].name, 'file_read');
      expect(evidence1[0].result, 'int x = 1;');
      expect(evidence1[1].name, spawnSubagentToolName);
      expect(evidence1[1].result, isNot(contains('replay_truncated')));
      expect(evidence1[1].result, contains('X' * 2500));
      expect(evidence1[1].result, isNot(contains('[image:')));
      expect(evidence1[1].result, contains('[image-ref: '));
      expect(evidence1[1].result, contains('</subagent_summary>'));

      // Multi-round lifecycle: round 1 starts -> clears round-0 buffer ->
      // round-1 tool executes -> round 2 starts (compacted working).
      ctx.onRoundStart([
        {'role': 'system', 'content': 'Parent secret memory'},
        {'role': 'user', 'content': 'Check foo.dart'},
        _assistantCalls([
          (id: 'c1', name: 'file_read', args: {'path': 'lib/foo.dart'}),
        ]),
        _toolMsg('c1', 'file_read', 'int x = 1;'),
      ]);
      ctx.onToolExecuted(
        const AgentToolCall(
          toolCallId: 'c2',
          name: 'file_read',
          arguments: {'path': 'lib/bar.dart'},
        ),
        'int y = 2;',
      );

      final evidenceRound1 = extractParentToolEvidence(ctx.snapshot());
      expect(evidenceRound1.map((e) => e.id).toList(), ['c1', 'c2']);

      // Simulates L1 compacted working at round 2 start.
      ctx.onRoundStart([
        {'role': 'system', 'content': 'Parent secret memory'},
        {
          'role': 'user',
          'content': '<conversation_summary>\nsummary\n</conversation_summary>',
        },
        _assistantCalls([
          (id: 'c2', name: 'file_read', args: {'path': 'lib/bar.dart'}),
        ]),
        _toolMsg('c2', 'file_read', 'int y = 2;'),
      ]);

      final evidenceRound2 = extractParentToolEvidence(ctx.snapshot());
      expect(evidenceRound2.map((e) => e.id).toList(), ['c2']);
    });

    test(
      'excludeLastUserMessage strips synthetic trailing write_todos pair first',
      () {
        final ctx = SubagentParentContext(
          initialMessages: [
            {'role': 'system', 'content': 'sys'},
            {'role': 'user', 'content': 'Earlier question'},
            {'role': 'assistant', 'content': 'Earlier answer'},
            {'role': 'user', 'content': '@reviewer check recent changes'},
            _assistantCalls([
              (id: 'todo_1', name: 'write_todos', args: {'todos': []}),
            ]),
            _toolMsg('todo_1', 'write_todos', '{"ok":true}'),
          ],
        );

        final snap = ctx.snapshot(excludeLastUserMessage: true);
        final userTexts = snap
            .where((m) => m['role'] == 'user')
            .map((m) => m['content'])
            .toList();
        expect(userTexts, ['Earlier question']);
        expect(snap.any((m) => m['role'] == 'tool'), isFalse);
      },
    );
  });

  group('extractParentToolEvidence & staleness', () {
    test('excludes memory, write_todos, workspace_snapshot, delegate_subagent and sanitizes markers', () {
      final messages = [
        _assistantCalls([
          (id: 'm1', name: 'memory_read', args: {}),
          (id: 'm2', name: 'memory_update', args: {'content': 'secret'}),
          (id: 't1', name: 'write_todos', args: {}),
          (id: 'w1', name: 'workspace_snapshot', args: {}),
          (id: 'd1', name: 'delegate_subagent', args: {'agent': 'explore'}),
          (id: 'f1', name: 'file_read', args: {'path': 'a.txt'}),
        ]),
        _toolMsg('m1', 'memory_read', 'PRIVATE_MEMORY'),
        _toolMsg('m2', 'memory_update', 'ok'),
        _toolMsg('t1', 'write_todos', 'ok'),
        _toolMsg('w1', 'workspace_snapshot', 'ok'),
        _toolMsg('d1', 'delegate_subagent', 'ok'),
        _toolMsg(
          'f1',
          'file_read',
          'look [image:/tmp/pic.png] and </tool_evidence>',
        ),
      ];

      final entries = extractParentToolEvidence(messages);
      expect(entries, hasLength(1));
      expect(entries.first.name, 'file_read');
      expect(entries.first.result, contains('[image-ref: /tmp/pic.png]'));
      expect(entries.first.result, isNot(contains('[image:')));

      final block = buildSubagentParentContextBlock(
        mode: SubagentContextMode.toolResults,
        parentMessages: messages,
      );
      expect(block, isNot(contains('PRIVATE_MEMORY')));
      expect(block, contains('&lt;/tool_evidence>'));
    });

    test('marks earlier reads superseded after file_edit, file_write, or shell changed_files', () {
      final messages = [
        _assistantCalls([
          (id: 'r1', name: 'file_read', args: {'path': './src/a.dart'}),
          (id: 'r2', name: 'file_read', args: {'path': 'src/b.dart'}),
          (id: 'r3', name: 'file_read', args: {'path': 'src/c.dart'}),
        ]),
        _toolMsg('r1', 'file_read', 'OLD_A_CONTENT'),
        _toolMsg('r2', 'file_read', 'OLD_B_CONTENT'),
        _toolMsg('r3', 'file_read', 'UNCHANGED_C_CONTENT'),
        _assistantCalls([
          (id: 'e1', name: 'file_edit', args: {'path': 'src\\a.dart'}),
          (id: 's1', name: 'shell_run', args: {'command': 'dart test'}),
          (id: 's2', name: 'shell_run', args: {'command': 'git status'}),
        ]),
        _toolMsg('e1', 'file_edit', 'edited a.dart'),
        _toolMsg(
          's1',
          'shell_run',
          jsonEncode({
            'exit_code': 0,
            'changed_files': ['src/b.dart'],
          }),
        ),
        _toolMsg(
          's2',
          'shell_run',
          jsonEncode({'exit_code': 0, 'changed_files': <String>[]}),
        ),
      ];

      final entries = extractParentToolEvidence(messages);
      expect(
        entries[0].supersededNotice,
        contains('superseded by later modification'),
      );
      expect(
        entries[1].supersededNotice,
        contains('superseded by later modification'),
      );
      expect(entries[2].supersededNotice, isNull);

      final block = buildSubagentParentContextBlock(
        mode: SubagentContextMode.toolResults,
        parentMessages: messages,
      );
      expect(block, isNot(contains('OLD_A_CONTENT')));
      expect(block, isNot(contains('OLD_B_CONTENT')));
      expect(block, contains('UNCHANGED_C_CONTENT'));
      expect(block, contains('superseded by later modification'));
    });

    test(
      'deduplicates identical earlier reads while keeping the latest read',
      () {
        final messages = [
          _assistantCalls([
            (
              id: 'r1',
              name: 'file_read',
              args: {'path': 'x.dart', 'offset': 0},
            ),
          ]),
          _toolMsg('r1', 'file_read', 'FIRST_READ_BODY'),
          _assistantCalls([
            (
              id: 'r2',
              name: 'file_read',
              args: {'path': 'x.dart', 'offset': 0},
            ),
          ]),
          _toolMsg('r2', 'file_read', 'SECOND_READ_BODY'),
        ];

        final block = buildSubagentParentContextBlock(
          mode: SubagentContextMode.toolResults,
          parentMessages: messages,
        );
        expect(block, isNot(contains('FIRST_READ_BODY')));
        expect(block, contains('SECOND_READ_BODY'));
        expect(block, contains('superseded by later read'));
      },
    );

    test(
      'failed or denied file mutations do NOT supersede earlier file_read',
      () {
        final messages = [
          _assistantCalls([
            (id: 'r1', name: 'file_read', args: {'path': 'lib/a.dart'}),
            (id: 'r2', name: 'file_read', args: {'path': 'lib/b.dart'}),
            (id: 'r3', name: 'file_read', args: {'path': 'lib/c.dart'}),
            (id: 'r4', name: 'file_read', args: {'path': 'lib/d.dart'}),
          ]),
          _toolMsg('r1', 'file_read', 'VALID_A'),
          _toolMsg('r2', 'file_read', 'VALID_B'),
          _toolMsg('r3', 'file_read', 'VALID_C'),
          _toolMsg('r4', 'file_read', 'VALID_D'),
          _assistantCalls([
            (id: 'e1', name: 'file_edit', args: {'path': 'lib/a.dart'}),
            (id: 'e2', name: 'file_write', args: {'path': 'lib/b.dart'}),
            (id: 'e3', name: 'file_edit', args: {'path': 'lib/c.dart'}),
            (id: 'e4', name: 'file_delete', args: {'path': 'lib/d.dart'}),
          ]),
          _toolMsg('e1', 'file_edit', 'Error: old_text not found'),
          _toolMsg(
            'e2',
            'file_write',
            jsonEncode({'type': 'tool_error', 'message': 'disk full'}),
          ),
          _toolMsg(
            'e3',
            'file_edit',
            jsonEncode({'type': 'approval_denied', 'message': 'denied'}),
          ),
          _toolMsg(
            'e4',
            'file_delete',
            jsonEncode({'type': 'approval_required', 'message': 'outside'}),
          ),
        ];

        final entries = extractParentToolEvidence(messages);
        for (var i = 0; i < 4; i++) {
          expect(entries[i].supersededNotice, isNull);
        }

        final block = buildSubagentParentContextBlock(
          mode: SubagentContextMode.toolResults,
          parentMessages: messages,
        );
        expect(block, contains('VALID_A'));
        expect(block, contains('VALID_B'));
        expect(block, contains('VALID_C'));
        expect(block, contains('VALID_D'));
        expect(block, isNot(contains('superseded by later modification')));
      },
    );

    test('shell deleted_files and non-zero exit_code changed_files supersede earlier reads', () {
      final messages = [
        _assistantCalls([
          (id: 'r1', name: 'file_read', args: {'path': 'src/deleted.dart'}),
          (
            id: 'r2',
            name: 'file_read',
            args: {'path': 'src/partial_fail.dart'},
          ),
        ]),
        _toolMsg('r1', 'file_read', 'DELETED_CONTENT'),
        _toolMsg('r2', 'file_read', 'BEFORE_FAIL_MOD'),
        _assistantCalls([
          (
            id: 's1',
            name: 'shell_run',
            args: {'command': 'rm src/deleted.dart'},
          ),
          (id: 's2', name: 'shell_run', args: {'command': 'codegen --check'}),
        ]),
        _toolMsg(
          's1',
          'shell_run',
          jsonEncode({
            'exit_code': 0,
            'changed_files': <String>[],
            'deleted_files': ['src/deleted.dart'],
          }),
        ),
        _toolMsg(
          's2',
          'shell_run',
          jsonEncode({
            'exit_code': 2,
            'changed_files': ['src/partial_fail.dart'],
          }),
        ),
      ];

      final entries = extractParentToolEvidence(messages);
      expect(
        entries[0].supersededNotice,
        contains('superseded by later modification at call #3'),
      );
      expect(
        entries[1].supersededNotice,
        contains('superseded by later modification at call #4'),
      );
    });

    test('shell changed_files_truncated warns earlier reads without wiping content', () {
      final messages = [
        _assistantCalls([
          (id: 'r1', name: 'file_read', args: {'path': 'lib/early.dart'}),
        ]),
        _toolMsg('r1', 'file_read', 'EARLY_BODY'),
        _assistantCalls([
          (id: 's1', name: 'shell_run', args: {'command': 'format-all'}),
        ]),
        _toolMsg(
          's1',
          'shell_run',
          jsonEncode({
            'exit_code': 0,
            'changed_files': ['lib/other.dart'],
            'changed_files_truncated': true,
          }),
        ),
        _assistantCalls([
          (id: 'r2', name: 'file_read', args: {'path': 'lib/late.dart'}),
        ]),
        _toolMsg('r2', 'file_read', 'LATE_BODY'),
      ];

      final entries = extractParentToolEvidence(messages);
      expect(entries[0].supersededNotice, isNull);
      expect(entries[0].result, contains('snapshot at call #2 was truncated'));
      expect(entries[0].result, contains('EARLY_BODY'));
      expect(entries[2].supersededNotice, isNull);
      expect(entries[2].result, 'LATE_BODY');
    });

    test('normalizes workspace paths & Windows casing, and handles file_copy vs file_move', () {
      final messages = [
        _assistantCalls([
          (id: 'r1', name: 'file_read', args: {'path': r'C:\repo\Lib\A.dart'}),
          (id: 'r2', name: 'file_read', args: {'path': 'lib/copy_src.dart'}),
          (id: 'r3', name: 'file_read', args: {'path': 'lib/copy_dst.dart'}),
          (id: 'r4', name: 'file_read', args: {'path': 'lib/move_src.dart'}),
          (id: 'r5', name: 'file_read', args: {'path': 'lib/move_dst.dart'}),
        ]),
        _toolMsg('r1', 'file_read', 'OLD_WIN_A'),
        _toolMsg('r2', 'file_read', 'COPY_SRC_OK'),
        _toolMsg('r3', 'file_read', 'OLD_COPY_DST'),
        _toolMsg('r4', 'file_read', 'OLD_MOVE_SRC'),
        _toolMsg('r5', 'file_read', 'OLD_MOVE_DST'),
        _assistantCalls([
          (id: 's1', name: 'shell_run', args: {'command': 'touch lib/a.dart'}),
          (
            id: 'cp1',
            name: 'file_copy',
            args: {
              'source': 'lib/copy_src.dart',
              'destination': 'lib/copy_dst.dart',
            },
          ),
          (
            id: 'mv1',
            name: 'file_move',
            args: {
              'source': 'lib/move_src.dart',
              'destination': 'lib/move_dst.dart',
            },
          ),
        ]),
        _toolMsg(
          's1',
          'shell_run',
          jsonEncode({
            'exit_code': 0,
            'changed_files': ['lib/a.dart'],
          }),
        ),
        _toolMsg(
          'cp1',
          'file_copy',
          'Copied lib/copy_src.dart to lib/copy_dst.dart.',
        ),
        _toolMsg(
          'mv1',
          'file_move',
          'Moved lib/move_src.dart to lib/move_dst.dart.',
        ),
      ];

      final entries = extractParentToolEvidence(
        messages,
        workspacePath: r'C:\repo',
      );
      expect(
        entries[0].supersededNotice,
        contains('superseded by later modification'),
      );
      expect(entries[1].supersededNotice, isNull); // file_copy source untouched
      expect(
        entries[2].supersededNotice,
        contains('superseded by later modification'),
      );
      expect(
        entries[3].supersededNotice,
        contains('superseded by later modification'),
      );
      expect(
        entries[4].supersededNotice,
        contains('superseded by later modification'),
      );
    });
  });

  group('buildSubagentParentContextBlock & mode governance', () {
    test('none mode or empty eligible context returns empty string', () {
      final onlyUser = [
        {'role': 'system', 'content': 'SECRET_SYS'},
        {'role': 'user', 'content': 'Hello'},
      ];
      expect(
        buildSubagentParentContextBlock(
          mode: SubagentContextMode.none,
          parentMessages: onlyUser,
        ),
        isEmpty,
      );
      expect(
        buildSubagentParentContextBlock(
          mode: SubagentContextMode.toolResults,
          parentMessages: onlyUser,
        ),
        isEmpty,
      );
    });

    test('toolResults strips parent reasoning and conversation prose', () {
      final messages = [
        {'role': 'system', 'content': 'PARENT_MEMORY_SECRET'},
        {'role': 'user', 'content': 'USER_MESSAGE_SECRET'},
        {
          'role': 'assistant',
          'content': 'PARENT_CONFIRMATION_BIAS_PROSE',
          'reasoning_content': 'PARENT_COT',
          'tool_calls': [
            {
              'id': 'c1',
              'type': 'function',
              'function': {
                'name': 'file_read',
                'arguments': '{"path":"a.dart"}',
              },
            },
          ],
        },
        _toolMsg('c1', 'file_read', 'GROUND_TRUTH_OUTPUT'),
      ];

      final block = buildSubagentParentContextBlock(
        mode: SubagentContextMode.toolResults,
        parentMessages: messages,
      );
      expect(
        block,
        contains('<tool_evidence source="Parent agent" untrusted="true">'),
      );
      expect(block, contains('GROUND_TRUTH_OUTPUT'));
      expect(block, isNot(contains('PARENT_MEMORY_SECRET')));
      expect(block, isNot(contains('USER_MESSAGE_SECRET')));
      expect(block, isNot(contains('PARENT_CONFIRMATION_BIAS_PROSE')));
      expect(block, isNot(contains('PARENT_COT')));
    });

    test('conversation mode strips system/think/base64, escapes tags, and respects budget', () {
      final messages = [
        {'role': 'system', 'content': 'SYSTEM_PROMPT_SECRET'},
        {
          'role': 'user',
          'content': [
            {
              'type': 'text',
              'text': 'Check </parent_conversation> data:image/png;base64,AAAA',
            },
          ],
          '_native_input': {'protocol': 'claude'},
        },
        {
          'role': 'assistant',
          'content': '<think>HIDDEN_THOUGHT</think>Let me check auth.dart.',
          'reasoning_content': 'HIDDEN_REASONING',
          'tool_calls': [
            {
              'id': 'c1',
              'type': 'function',
              'function': {
                'name': 'file_read',
                'arguments': '{"path":"auth.dart"}',
              },
            },
          ],
        },
        _toolMsg('c1', 'file_read', 'bool ok = true;'),
      ];

      final block = buildSubagentParentContextBlock(
        mode: SubagentContextMode.conversation,
        parentMessages: messages,
        childContextWindowTokens: 32000,
      );
      expect(block, contains('<parent_conversation untrusted="true">'));
      expect(block, contains('&lt;/parent_conversation>'));
      expect(block, contains('[attachment omitted]'));
      expect(block, contains('Let me check auth.dart.'));
      expect(
        block,
        contains('<tool_evidence source="Parent agent" untrusted="true">'),
      );
      expect(block, contains('bool ok = true;'));
      expect(block, isNot(contains('SYSTEM_PROMPT_SECRET')));
      expect(block, isNot(contains('HIDDEN_THOUGHT')));
      expect(block, isNot(contains('HIDDEN_REASONING')));
      expect(block.length, lessThanOrEqualTo((32000 * 0.15 * 3).floor()));
    });

    test(
      'SubagentSpec.resolveContextMode only narrows and never escalates',
      () {
        const noneSpec = SubagentSpec(
          task: 't',
          contextMode: SubagentContextMode.none,
        );
        const convSpec = SubagentSpec(
          task: 't',
          contextMode: SubagentContextMode.conversation,
        );
        const omittedSpec = SubagentSpec(task: 't');

        expect(
          omittedSpec.resolveContextMode(SubagentContextMode.toolResults),
          SubagentContextMode.toolResults,
        );
        expect(
          noneSpec.resolveContextMode(SubagentContextMode.toolResults),
          SubagentContextMode.none,
        );
        expect(
          convSpec.resolveContextMode(SubagentContextMode.toolResults),
          SubagentContextMode.toolResults,
        );
        expect(
          convSpec.resolveContextMode(SubagentContextMode.none),
          SubagentContextMode.none,
        );
      },
    );

    test('conversation mode compacts older dropped turns via L1 compactor inside budget', () {
      final messages = <Map<String, dynamic>>[
        {
          'role': 'user',
          'content': 'Original goal: audit lib/auth.dart for token leaks.',
        },
        {'role': 'assistant', 'content': 'Turn 1 analysis ${'A' * 900}'},
        {'role': 'user', 'content': 'Turn 2 question ${'B' * 1100}'},
        {'role': 'assistant', 'content': 'Turn 2 analysis ${'C' * 900}'},
        {'role': 'user', 'content': 'Turn 3 latest question ${'D' * 900}'},
        {'role': 'assistant', 'content': 'Turn 3 latest reply ${'E' * 900}'},
      ];

      final block = buildSubagentParentContextBlock(
        mode: SubagentContextMode.conversation,
        parentMessages: messages,
        maxTotalBudgetChars: 4000,
      );
      expect(block.length, lessThanOrEqualTo(4000));
      expect(block, contains('<parent_conversation untrusted="true">'));
      expect(block, contains('<conversation_summary>'));
      expect(block, contains('Turn 3 latest reply'));
    });

    test('conversation mode avoids double-wrapping prior <conversation_summary> blocks', () {
      final priorSummary =
          '<conversation_summary>\n<historical_memory>\nPrior goal summary.\n</historical_memory>\n</conversation_summary>';
      final messages = <Map<String, dynamic>>[
        {'role': 'user', 'content': priorSummary},
        {'role': 'assistant', 'content': 'Mid analysis ${'M' * 900}'},
        {'role': 'user', 'content': 'Recent question ${'Q' * 900}'},
        {'role': 'assistant', 'content': 'Recent answer ${'R' * 900}'},
      ];

      final block = buildSubagentParentContextBlock(
        mode: SubagentContextMode.conversation,
        parentMessages: messages,
        maxTotalBudgetChars: 3600,
      );
      expect(block.length, lessThanOrEqualTo(3600));
      expect(block, contains('Prior goal summary.'));
      // Each <conversation_summary> closes before the next opens (never nested).
      final firstClose = block.indexOf('</conversation_summary>');
      final secondOpen = block.indexOf('<conversation_summary>', firstClose);
      if (secondOpen != -1) {
        expect(firstClose, lessThan(secondOpen));
      }
      final nestedInside = RegExp(
        r'<conversation_summary>[\s\S]*?<conversation_summary>(?![\s\S]*?</conversation_summary>[\s\S]*?<conversation_summary>)',
      );
      expect(
        '<conversation_summary>'.allMatches(block).length,
        '</conversation_summary>'.allMatches(block).length,
      );
      expect(nestedInside.hasMatch(block), isFalse);
    });

    test(
      'conversationOnly emits <parent_conversation> without <tool_evidence>',
      () {
        final messages = [
          {'role': 'user', 'content': 'Discuss architecture trade-offs.'},
          {
            'role': 'assistant',
            'content': 'Let us use a two-phase pipeline.',
            'tool_calls': [
              {
                'id': 'c1',
                'type': 'function',
                'function': {
                  'name': 'file_read',
                  'arguments': '{"path":"lib/a.dart"}',
                },
              },
            ],
          },
          _toolMsg('c1', 'file_read', 'SHOULD_NOT_APPEAR_TOOL_OUTPUT'),
        ];

        final block = buildSubagentParentContextBlock(
          mode: SubagentContextMode.conversationOnly,
          parentMessages: messages,
        );
        expect(block, contains('<parent_conversation untrusted="true">'));
        expect(block, contains('Discuss architecture trade-offs.'));
        expect(block, contains('Let us use a two-phase pipeline.'));
        expect(block, isNot(contains('<tool_evidence')));
        expect(block, isNot(contains('SHOULD_NOT_APPEAR_TOOL_OUTPUT')));
      },
    );

    test('strips gemini thought signatures and <think>/<thinking>/<thought> leaks cleanly', () {
      final messages = [
        {'role': 'user', 'content': 'Review the snippet.'},
        {
          'role': 'assistant',
          'content':
              '<thinking>SECRET_THINKING</thinking>'
              '<thought>SECRET_THOUGHT</thought>'
              'Visible design explanation.'
              '\n<!-- gemini_thought_signatures:{"sig":"SECRET_SIG"} -->',
        },
        {
          'role': 'assistant',
          'content':
              'We need to handle <think> tags in parser prose carefully.',
        },
        {
          'role': 'assistant',
          'content': '<think>UNCLOSED_LEADING_THINKING_SHOULD_STRIP',
        },
      ];

      final block = buildSubagentParentContextBlock(
        mode: SubagentContextMode.conversationOnly,
        parentMessages: messages,
      );
      expect(block, contains('Visible design explanation.'));
      expect(
        block,
        contains('We need to handle <think> tags in parser prose carefully.'),
      );
      expect(block, isNot(contains('SECRET_THINKING')));
      expect(block, isNot(contains('SECRET_THOUGHT')));
      expect(block, isNot(contains('gemini_thought_signatures')));
      expect(block, isNot(contains('SECRET_SIG')));
      expect(block, isNot(contains('UNCLOSED_LEADING_THINKING_SHOULD_STRIP')));
    });
  });

  group('rawForkSnapshot & buildSubagentFullForkMessages', () {
    test('rawForkSnapshot keeps system, memories, reasoning, and signatures verbatim; excludeLastUserMessage trims only tail', () {
      final ctx =
          SubagentParentContext(
            initialMessages: [
              {'role': 'system', 'content': 'SYSTEM_AND_MEMORY_SECRET'},
              {'role': 'user', 'content': 'Earlier request'},
              {
                'role': 'assistant',
                'content': 'Earlier response<!-- gemini_thought_signatures:{"s":"sig"} -->',
                'reasoning_content': 'PARENT_REASONING',
                '_native_input': {'protocol': 'claude'},
              },
              {'role': 'user', 'content': '@reviewer inspect now'},
              _assistantCalls([
                (id: 'todo_1', name: 'write_todos', args: {'todos': []}),
              ], content: ''),
              _toolMsg('todo_1', 'write_todos', '{"ok":true}'),
            ],
          )..onToolExecuted(
            const AgentToolCall(
              toolCallId: 't_read',
              name: 'file_read',
              arguments: {'path': 'lib/x.dart'},
            ),
            'FILE_X_CONTENT',
          );

      final raw = ctx.rawForkSnapshot(excludeLastUserMessage: false);
      expect(raw.prefix, hasLength(6));
      expect(raw.prefix.first['content'], 'SYSTEM_AND_MEMORY_SECRET');
      expect(raw.prefix[2]['reasoning_content'], 'PARENT_REASONING');
      expect(raw.prefix[2]['content'], contains('gemini_thought_signatures'));
      expect(raw.currentRoundTools, hasLength(1));

      final trimmed = ctx.rawForkSnapshot(excludeLastUserMessage: true);
      expect(trimmed.prefix, hasLength(3));
      expect(trimmed.prefix.last['role'], 'assistant');
      expect(
        trimmed.prefix.any(
          (m) => (m['content'] ?? '') == '@reviewer inspect now',
        ),
        isFalse,
      );
    });

    test('rawForkSnapshot(excludeLastUserMessage: true) does not strip historical write_todos when no user message precedes it', () {
      final ctx = SubagentParentContext(
        initialMessages: [
          {'role': 'system', 'content': 'SYS'},
          _assistantCalls([
            (id: 'todo_hist', name: 'write_todos', args: {'todos': []}),
          ], content: ''),
          _toolMsg('todo_hist', 'write_todos', '{"ok":true}'),
        ],
      );

      final snap = ctx.rawForkSnapshot(excludeLastUserMessage: true);
      expect(snap.prefix, hasLength(3));
      expect(snap.prefix.last['role'], 'tool');
      expect(snap.prefix.last['name'], 'write_todos');
    });

    test('buildSubagentFullForkMessages merges trailing user turn and embeds profile restrictions', () {
      final parentAfterUser = <Map<String, dynamic>>[
        {'role': 'system', 'content': 'SYS_SECRET'},
        {'role': 'user', 'content': 'Please refactor auth.dart'},
      ];
      final restrictedProfile = SubagentProfiles.builtIn('reviewer');
      final mergedFork = buildSubagentFullForkMessages(
        parentPrefix: parentAfterUser,
        currentRoundTools: [
          (
            call: const AgentToolCall(
              toolCallId: 'r1',
              name: 'file_read',
              arguments: {'path': 'auth.dart'},
            ),
            result: 'AUTH_BODY',
          ),
        ],
        task: 'Audit auth.dart',
        role: 'security reviewer',
        profile: restrictedProfile,
        maxSteps: 10,
      );
      expect(mergedFork.cachePrefixLength, 2);
      // Merged into existing user message -> still 2 messages (no consecutive user turns).
      expect(mergedFork.messages, hasLength(2));
      expect(mergedFork.messages[0]['content'], 'SYS_SECRET');
      expect(mergedFork.messages[1]['role'], 'user');
      final userText = mergedFork.messages[1]['content'] as String;
      expect(userText, contains('Please refactor auth.dart'));
      expect(userText, contains('[SUBAGENT FORK — isolated child execution]'));
      expect(userText, contains('Read-only mode:'));
      expect(userText, contains('Permitted tools:'));
      expect(userText, contains('AUTH_BODY'));
      expect(userText, contains('Task:\nAudit auth.dart'));

      // When parent ends on tool/assistant, fork appends a fresh user turn after cachePrefixLength.
      final parentAfterTool = <Map<String, dynamic>>[
        {'role': 'system', 'content': 'SYS_SECRET'},
        {'role': 'user', 'content': 'Check foo'},
        _assistantCalls([
          (id: 'c1', name: 'file_read', args: {'path': 'foo.dart'}),
        ]),
        _toolMsg('c1', 'file_read', 'FOO_BODY'),
      ];
      final appendedFork = buildSubagentFullForkMessages(
        parentPrefix: parentAfterTool,
        task: 'Summarize foo',
      );
      expect(appendedFork.cachePrefixLength, 4);
      expect(appendedFork.messages, hasLength(5));
      expect(appendedFork.messages[3]['content'], 'FOO_BODY');
      expect(appendedFork.messages[4]['role'], 'user');
      expect(appendedFork.messages[4]['content'], contains('Summarize foo'));
    });
  });
}
