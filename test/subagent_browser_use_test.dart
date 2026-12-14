import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/core/services/agent/subagent_session_store.dart';
import 'package:OmniChat/features/home/services/tool_handler_service.dart';

List<Map<String, dynamic>> _parentTools() => <Map<String, dynamic>>[
  <String, dynamic>{
    'type': 'function',
    'function': <String, dynamic>{'name': 'file_read', 'parameters': {}},
  },
  <String, dynamic>{
    'type': 'function',
    'function': <String, dynamic>{'name': 'file_write', 'parameters': {}},
  },
  <String, dynamic>{
    'type': 'function',
    'function': <String, dynamic>{'name': 'spawn_subagent', 'parameters': {}},
  },
  <String, dynamic>{
    'type': 'function',
    'function': <String, dynamic>{'name': 'web_fetch', 'parameters': {}},
  },
];

SubagentLaunchConfig _launch() => SubagentLaunchConfig(
  providerKey: 'openai',
  modelId: 'gpt-test',
  tools: _parentTools(),
);

SubagentLaunchResolution _resolve({
  required Map<String, dynamic> args,
  SubagentProfile? profile,
  SubagentSession? session,
}) {
  final spec = SubagentSpec.fromArguments(args);
  return ToolHandlerService.resolveSubagentLaunchFrom(
    launch: _launch(),
    spec: spec,
    namedProfile: profile,
    session: session,
  );
}

void main() {
  group('scoped browser session retention', () {
    SubagentOutcome outcome({
      String summary = 'done',
      bool cancelled = false,
      String? error,
      bool timedOut = false,
      bool partial = false,
    }) => SubagentOutcome(
      summary: summary,
      cancelled: cancelled,
      error: error,
      timedOut: timedOut,
      partial: partial,
    );

    test('only a healthy non-partial completion keeps the browser', () {
      expect(subagentOutcomeKeepsBrowserSession(outcome()), isTrue);
      expect(
        subagentOutcomeKeepsBrowserSession(outcome(cancelled: true)),
        isFalse,
      );
      expect(
        subagentOutcomeKeepsBrowserSession(outcome(error: 'provider 500')),
        isFalse,
      );
      expect(
        subagentOutcomeKeepsBrowserSession(outcome(timedOut: true)),
        isFalse,
      );
      expect(
        subagentOutcomeKeepsBrowserSession(outcome(partial: true)),
        isFalse,
      );
      expect(
        subagentOutcomeKeepsBrowserSession(outcome(summary: '   ')),
        isFalse,
      );
    });
  });

  group('browser_use launch resolution (Phase 2 §3.5)', () {
    test('scoped profile gets no parent tools but stays serial', () {
      final resolved = _resolve(
        args: <String, dynamic>{
          'task': 'Open the local dev server and verify the form.',
          'agent': 'browser_use',
        },
        profile: SubagentProfiles.builtIn('browser_use'),
      );

      expect(resolved.available, isTrue);
      expect(resolved.childTools, isEmpty);
      // Even with an empty child list, the browser helper must never be
      // judged parallel-safe (kernel uses this verdict).
      expect(resolved.readOnlyEffective, isFalse);
      expect(resolved.profile!.permits('chrome_devtools__click'), isTrue);
      expect(
        resolved.profile!.permits('chrome_devtools__take_snapshot'),
        isTrue,
      );
      expect(resolved.profile!.permits('file_write'), isFalse);
      expect(resolved.profile!.permits('web_fetch'), isFalse);
      expect(resolved.contextMode, SubagentContextMode.none);
      // browser_use has no profile ceiling: it follows the global default.
      expect(resolved.maxSteps, SubagentSpec.defaultMaxSteps);
      expect(resolved.maxSteps, 50);
    });

    test('caller may request more than the 50-round default (no ceiling)', () {
      final resolved = _resolve(
        args: <String, dynamic>{
          'task': 'Walk a long checkout flow.',
          'agent': 'browser_use',
          'max_steps': 80,
        },
        profile: SubagentProfiles.builtIn('browser_use'),
      );

      expect(resolved.maxSteps, 80);
    });

    test('caller allowed_tools cannot escalate a scoped profile', () {
      final resolved = _resolve(
        args: <String, dynamic>{
          'task': 'verify',
          'agent': 'browser_use',
          'allowed_tools': <String>['file_write', 'shell_run'],
        },
        profile: SubagentProfiles.builtIn('browser_use'),
      );

      // browser_use's own allowlist is empty, so the intersection is empty;
      // the scoped tools are injected later by the handler, not here.
      expect(resolved.childTools, isEmpty);
      expect(resolved.profile!.permits('file_write'), isFalse);
    });

    test('a user-added read-only tool is kept beside the scoped family', () {
      final profile = SubagentProfiles.builtIn('browser_use')
          .copyWith(allowedTools: <String>{'file_read'});
      final resolved = _resolve(
        args: <String, dynamic>{'task': 'verify', 'agent': 'browser_use'},
        profile: profile,
      );

      expect(resolved.childTools, hasLength(1));
      expect(
        ((resolved.childTools.first['function'] as Map)['name']),
        'file_read',
      );
      expect(resolved.profile!.permits('chrome_devtools__click'), isTrue);
      expect(resolved.readOnlyEffective, isFalse);
    });

    test('context_mode full still clamps to the profile ceiling', () {
      final resolved = _resolve(
        args: <String, dynamic>{
          'task': 'verify',
          'agent': 'browser_use',
          'context_mode': 'full',
        },
        profile: SubagentProfiles.builtIn('browser_use'),
      );
      // browser_use's profile mode is `none`; full cannot escalate past it.
      expect(resolved.contextMode, SubagentContextMode.none);
    });

    test('a non-scoped profile still exposes parent tools', () {
      final resolved = _resolve(
        args: <String, dynamic>{'task': 'review', 'agent': 'reviewer'},
        profile: SubagentProfiles.builtIn('reviewer'),
      );
      final names = <String>{
        for (final def in resolved.childTools)
          ((def['function'] as Map)['name'] ?? '').toString(),
      };
      expect(names, contains('file_read'));
      // reviewer's allowlist does not include web_fetch; researcher does.
      expect(names, isNot(contains('web_fetch')));
      expect(names, isNot(contains('file_write')));
      expect(names, isNot(contains('spawn_subagent')));
      expect(resolved.readOnlyEffective, isTrue);
    });
  });
}
