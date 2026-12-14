import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/agent/subagent.dart';
import 'package:OmniChat/core/services/agent/subagent_profiles.dart';
import 'package:OmniChat/core/services/web/web_fetch_tool.dart';

void main() {
  group('SubagentProfiles (P1-1)', () {
    test('built-ins are present with stable ids', () {
      expect(SubagentProfiles.builtInIds, {
        'general',
        'explore',
        'reviewer',
        'researcher',
        'coder',
        'browser_use',
      });
      for (final profile in SubagentProfiles.builtIns) {
        expect(profile.builtIn, isTrue);
        expect(profile.name.trim(), isNotEmpty);
      }
    });

    test('resolve maps empty ids to general and unknown ids to null', () {
      expect(
        SubagentProfiles.resolve('', SubagentProfiles.builtIns)?.id,
        'general',
      );
      expect(
        SubagentProfiles.resolve('explore', SubagentProfiles.builtIns)?.id,
        'explore',
      );
      expect(SubagentProfiles.resolve('nope', const []), isNull);
    });

    test('merge keeps built-ins, appends customs and dedupes', () {
      final merged = SubagentProfiles.mergeWithBuiltIns([
        const SubagentProfile(id: 'custom', name: 'Custom', description: 'd'),
        const SubagentProfile(id: 'custom', name: 'Custom 2', description: 'd'),
        const SubagentProfile(id: 'Bad Id', name: 'Bad', description: 'd'),
      ]);
      expect(
        merged.map((p) => p.id).take(SubagentProfiles.builtIns.length).toList(),
        SubagentProfiles.builtIns.map((p) => p.id).toList(),
      );
      expect(merged.where((p) => p.id == 'custom'), hasLength(1));
      expect(merged.firstWhere((p) => p.id == 'custom').name, 'Custom 2');
      expect(merged.any((p) => p.id == 'Bad Id'), isFalse);
      expect(merged.length, lessThanOrEqualTo(SubagentProfiles.maxProfiles));
    });

    test('a stored built-in override keeps its builtIn flag', () {
      final merged = SubagentProfiles.mergeWithBuiltIns([
        const SubagentProfile(
          id: 'explore',
          name: 'Explore (edited)',
          description: 'd',
        ),
      ]);
      final explore = merged.firstWhere((p) => p.id == 'explore');
      expect(explore.name, 'Explore (edited)');
      expect(explore.builtIn, isTrue);
    });

    test('read-only profiles refuse write tools but allow reads', () {
      const profile = SubagentProfile(
        id: 'ro',
        name: 'RO',
        description: 'd',
        readOnly: true,
      );
      expect(profile.permits('file_read'), isTrue);
      expect(profile.permits('file_write'), isFalse);
      expect(profile.permits('shell_run'), isFalse);
    });

    test('an allowlist limits the child tools', () {
      const profile = SubagentProfile(
        id: 'list',
        name: 'List',
        description: 'd',
        allowedTools: {'file_read', 'file_grep'},
      );
      expect(profile.permits('file_read'), isTrue);
      expect(profile.permits('file_write'), isFalse);
    });

    test('validate rejects half a model pair and bad budgets', () {
      const base = SubagentProfile(
        id: 'x',
        name: 'X',
        description: 'd',
        providerKey: 'openai',
      );
      expect(
        SubagentProfiles.validate(base, isNew: true),
        'model_pair_required',
      );
      expect(
        SubagentProfiles.validate(
          const SubagentProfile(
            id: 'x',
            name: 'X',
            description: 'd',
            maxSteps: 0,
          ),
          isNew: true,
        ),
        'max_steps_out_of_range',
      );
      expect(
        SubagentProfiles.validate(
          const SubagentProfile(
            id: 'x',
            name: 'X',
            description: 'd',
            maxSteps: 1000,
          ),
          isNew: true,
        ),
        isNull,
      );
      expect(
        SubagentProfiles.validate(
          const SubagentProfile(
            id: 'x',
            name: 'X',
            description: 'd',
            providerKey: 'openai',
            modelId: 'gpt-4o',
          ),
          isNew: true,
        ),
        isNull,
      );
    });

    test('tryFromJson preserves high maxSteps without clamping to 40', () {
      final profile = SubagentProfile.tryFromJson(<String, dynamic>{
        'id': 'deep',
        'name': 'Deep',
        'description': 'd',
        'maxSteps': 1000,
        'tokenBudget': 500000,
      });
      expect(profile, isNotNull);
      expect(profile!.maxSteps, 1000);
      expect(profile.tokenBudget, 500000);
    });

    test('followsConversationModel is true unless both fields are set', () {
      const follows = SubagentProfile(id: 'a', name: 'A', description: 'd');
      const bound = SubagentProfile(
        id: 'b',
        name: 'B',
        description: 'd',
        providerKey: 'openai',
        modelId: 'gpt-4o',
      );
      expect(follows.followsConversationModel, isTrue);
      expect(bound.followsConversationModel, isFalse);
    });

    test('read-only blocks every write tool, including append and mkdir', () {
      const profile = SubagentProfile(
        id: 'ro',
        name: 'RO',
        description: 'd',
        readOnly: true,
      );
      for (final tool in <String>[
        'file_write',
        'file_append',
        'file_edit',
        'file_patch',
        'file_delete',
        'file_move',
        'file_copy',
        'file_mkdir',
        'file_create_pdf',
        'file_extract_zip',
        'shell_run',
        'shell_exec',
        'memory_update',
        'memory_edit',
        'memory_delete',
        'create_memory',
        'edit_memory',
        'delete_memory',
        'write_todos',
      ]) {
        expect(profile.permits(tool), isFalse, reason: tool);
      }
      expect(profile.permits('file_read'), isTrue);
      expect(profile.permits('memory_read'), isTrue);
    });

    test('the read-only set covers every declared write tool', () {
      expect(
        subagentWriteToolNames,
        containsAll(<String>[
          'file_write',
          'file_append',
          'file_edit',
          'file_patch',
          'file_delete',
          'file_move',
          'file_copy',
          'file_mkdir',
          'file_create_pdf',
          'file_extract_zip',
          'shell_run',
          'shell_exec',
          'memory_update',
          'memory_edit',
          'memory_delete',
          'create_memory',
          'edit_memory',
          'delete_memory',
          'write_todos',
        ]),
      );
    });

    test('explore excludes MCP tools; coder keeps the full child list', () {
      final parent = <Map<String, dynamic>>[
        for (final name in <String>[
          'file_read',
          'file_write',
          'shell_run',
          'mcp_playwright_click',
          spawnSubagentToolName,
        ])
          {
            'type': 'function',
            'function': {'name': name},
          },
      ];
      final explore = SubagentProfiles.resolve(
        'explore',
        SubagentProfiles.builtIns,
      )!;
      final coder = SubagentProfiles.resolve(
        'coder',
        SubagentProfiles.builtIns,
      )!;
      List<String> names(SubagentProfile p) => subagentChildTools(
        parent,
        profile: p,
      ).map((d) => ((d['function'] as Map)['name']).toString()).toList();

      expect(names(explore), <String>['file_read']);
      expect(names(coder), <String>[
        'file_read',
        'file_write',
        'shell_run',
        'mcp_playwright_click',
      ]);
    });

    test('the system prompt carries profile instructions', () {
      final explore = SubagentProfiles.resolve(
        'explore',
        SubagentProfiles.builtIns,
      )!;
      final prompt = buildSubagentSystemPrompt(
        profile: explore,
        brief: 'workspace=/tmp',
      );
      expect(prompt, contains('[Profile: Explore]'));
      expect(prompt, contains(explore.instructions));
      expect(prompt, contains('[Workspace brief]'));
    });

    test('stored read-only profiles drop stale write tools on load', () {
      final profile = SubagentProfile.tryFromJson(<String, dynamic>{
        'id': 'ro',
        'name': 'RO',
        'description': 'd',
        'readOnly': true,
        'allowedTools': <String>['file_read', 'file_append', 'file_write'],
      });
      expect(profile, isNotNull);
      expect(profile!.allowedTools, contains('file_read'));
      expect(profile.allowedTools, isNot(contains('file_append')));
      expect(profile.allowedTools, isNot(contains('file_write')));
      expect(profile.permits('file_read'), isTrue);
      expect(profile.permits('file_append'), isFalse);
    });

    test('a new profile cannot claim a built-in id', () {
      expect(
        SubagentProfiles.validate(
          const SubagentProfile(
            id: 'general',
            name: 'General copy',
            description: 'd',
          ),
          isNew: true,
        ),
        'built_in_id',
      );
      expect(
        SubagentProfiles.validate(
          const SubagentProfile(
            id: 'general',
            name: 'General override',
            description: 'd',
          ),
          isNew: false,
        ),
        isNull,
      );
    });

    test('contextMode defaults to toolResults only for reviewer built-in', () {
      expect(
        SubagentProfiles.builtIn('reviewer').contextMode,
        SubagentContextMode.toolResults,
      );
      for (final id in <String>['general', 'explore', 'researcher', 'coder']) {
        expect(
          SubagentProfiles.builtIn(id).contextMode,
          SubagentContextMode.none,
        );
      }
    });

    test(
      'contextMode round-trips and migrates legacy built-in JSON safely',
      () {
        final explicitNone = SubagentProfile.tryFromJson(<String, dynamic>{
          'id': 'reviewer',
          'name': 'Reviewer',
          'description': 'd',
          'contextMode': 'none',
        });
        expect(explicitNone?.contextMode, SubagentContextMode.none);

        final legacyReviewer = SubagentProfile.tryFromJson(<String, dynamic>{
          'id': 'reviewer',
          'name': 'Reviewer',
          'description': 'd',
        });
        expect(legacyReviewer?.contextMode, SubagentContextMode.toolResults);

        final legacyCustom = SubagentProfile.tryFromJson(<String, dynamic>{
          'id': 'custom_helper',
          'name': 'Custom',
          'description': 'd',
        });
        expect(legacyCustom?.contextMode, SubagentContextMode.none);

        final unknownMode = SubagentProfile.tryFromJson(<String, dynamic>{
          'id': 'custom_helper',
          'name': 'Custom',
          'description': 'd',
          'contextMode': 'bogus_value',
        });
        expect(unknownMode?.contextMode, SubagentContextMode.none);

        final encoded = const SubagentProfile(
          id: 'conv',
          name: 'Conv',
          description: 'd',
          contextMode: SubagentContextMode.conversation,
        ).toJson();
        expect(encoded['contextMode'], 'conversation');
        expect(
          SubagentProfile.tryFromJson(encoded)?.contextMode,
          SubagentContextMode.conversation,
        );

        for (final mode in SubagentContextMode.values) {
          final json = SubagentProfile(
            id: 'mode_${mode.wireName}',
            name: mode.wireName,
            description: 'd',
            contextMode: mode,
          ).toJson();
          expect(json['contextMode'], mode.wireName);
          expect(SubagentProfile.tryFromJson(json)?.contextMode, mode);
          expect(SubagentContextMode.tryParse(mode.wireName), mode);
        }
      },
    );

    test('5-tier capability lattice clampTo narrows without cross-dimension escalation', () {
      const m = SubagentContextMode.values;
      for (final ceiling in m) {
        expect(SubagentContextMode.full.clampTo(ceiling), ceiling);
        expect(
          SubagentContextMode.none.clampTo(ceiling),
          SubagentContextMode.none,
        );
      }
      expect(
        SubagentContextMode.conversation.clampTo(
          SubagentContextMode.toolResults,
        ),
        SubagentContextMode.toolResults,
      );
      expect(
        SubagentContextMode.conversation.clampTo(
          SubagentContextMode.conversationOnly,
        ),
        SubagentContextMode.conversationOnly,
      );
      expect(
        SubagentContextMode.toolResults.clampTo(
          SubagentContextMode.conversationOnly,
        ),
        SubagentContextMode.none,
      );
      expect(
        SubagentContextMode.conversationOnly.clampTo(
          SubagentContextMode.toolResults,
        ),
        SubagentContextMode.none,
      );
      expect(
        SubagentContextMode.conversationOnly.clampTo(SubagentContextMode.full),
        SubagentContextMode.conversationOnly,
      );
      expect(
        SubagentContextMode.toolResults.clampTo(
          SubagentContextMode.conversation,
        ),
        SubagentContextMode.toolResults,
      );
    });
  });

  group('browser_use scoped authorization (Phase 2 §3.4)', () {
    test('built-in profile is desktop-only and owns the scoped preset', () {
      final browser = SubagentProfiles.builtIn('browser_use');
      expect(browser.hasScopedMcp, isTrue);
      expect(browser.scopedMcpPresetId, 'chrome_devtools');
      expect(browser.scopedToolPrefixes, <String>{'chrome_devtools__'});
      expect(browser.desktopOnly, isTrue);
      expect(browser.allowedTools, isEmpty);
      expect(browser.instructions.length, lessThanOrEqualTo(8000));
      // No profile ceiling: the global 50 default applies unless the caller
      // explicitly requests a different number.
      expect(browser.maxSteps, isNull);
    });

    test('permits() allows scoped tools while blocking parent tools', () {
      final browser = SubagentProfiles.builtIn('browser_use');
      expect(browser.permits('chrome_devtools__click'), isTrue);
      expect(browser.permits('chrome_devtools__take_snapshot'), isTrue);
      expect(browser.permits('file_write'), isFalse);
      expect(browser.permits('shell_run'), isFalse);
      expect(browser.permits('web_fetch'), isFalse);
    });

    test('read-only still refuses write tools even with a prefix', () {
      const profile = SubagentProfile(
        id: 'scoped_ro',
        name: 'Scoped RO',
        description: 'd',
        readOnly: true,
        allowedTools: <String>{},
        scopedMcpPresetId: 'chrome_devtools',
        scopedToolPrefixes: <String>{'chrome_devtools__'},
      );
      expect(profile.permits('chrome_devtools__click'), isTrue);
      expect(profile.permits('file_write'), isFalse);
    });

    test('copyWith preserves the scoped wiring (B6)', () {
      final browser = SubagentProfiles.builtIn('browser_use');
      final copy = browser.copyWith(name: 'Renamed', builtIn: true);
      expect(copy.scopedMcpPresetId, 'chrome_devtools');
      expect(copy.scopedToolPrefixes, <String>{'chrome_devtools__'});
      expect(copy.desktopOnly, isTrue);
    });

    test('mergeWithBuiltIns keeps scoped fields on a stored override', () {
      final merged = SubagentProfiles.mergeWithBuiltIns(<SubagentProfile>[
        const SubagentProfile(
          id: 'browser_use',
          name: 'Browser Use (edited)',
          description: 'edited',
        ),
      ]);
      final browser = merged.firstWhere((p) => p.id == 'browser_use');
      expect(browser.name, 'Browser Use (edited)');
      expect(browser.builtIn, isTrue);
      expect(browser.hasScopedMcp, isTrue);
      expect(browser.desktopOnly, isTrue);
    });

    test('tryFromJson restores scoped fields for a legacy stored built-in', () {
      final parsed = SubagentProfile.tryFromJson(<String, dynamic>{
        'id': 'browser_use',
        'name': 'Browser Use',
        'description': 'legacy JSON without new fields',
      });
      expect(parsed, isNotNull);
      expect(parsed!.hasScopedMcp, isTrue);
      expect(parsed.scopedToolPrefixes, <String>{'chrome_devtools__'});
      expect(parsed.desktopOnly, isTrue);
    });

    test('toJson round-trips scoped fields for custom profiles', () {
      const custom = SubagentProfile(
        id: 'custom_scoped',
        name: 'Custom Scoped',
        description: 'd',
        scopedMcpPresetId: 'chrome_devtools',
        scopedToolPrefixes: <String>{'chrome_devtools__'},
        desktopOnly: true,
      );
      final parsed = SubagentProfile.tryFromJson(custom.toJson())!;
      expect(parsed.scopedMcpPresetId, 'chrome_devtools');
      expect(parsed.scopedToolPrefixes, <String>{'chrome_devtools__'});
      expect(parsed.desktopOnly, isTrue);
    });

    test('visibleForPlatform hides desktop-only profiles on mobile', () {
      final desktop = SubagentProfiles.visibleForPlatform(
        SubagentProfiles.builtIns,
        isDesktop: true,
      );
      final mobile = SubagentProfiles.visibleForPlatform(
        SubagentProfiles.builtIns,
        isDesktop: false,
      );
      expect(desktop.any((p) => p.id == 'browser_use'), isTrue);
      expect(mobile.any((p) => p.id == 'browser_use'), isFalse);
      expect(mobile.any((p) => p.id == 'general'), isTrue);
    });
  });

  group('tool alias anti-drift', () {
    test('every WebFetchTool alias canonicalizes the same way', () {
      for (final entry in WebFetchTool.aliases.entries) {
        expect(
          canonicalSubagentToolName(entry.key),
          entry.value,
          reason: 'subagentToolAliases drifted for "${entry.key}"',
        );
        expect(
          canonicalSubagentToolName(entry.key),
          WebFetchTool.canonicalToolName(entry.key),
          reason: 'canonicalToolName drifted for "${entry.key}"',
        );
      }
    });
  });

  group('v1.31 browser_use prompt delivery', () {
    test('an untouched stored V1 prompt is upgraded to the contract', () {
      final builtin = SubagentProfiles.builtIn('browser_use');
      final legacy = builtin.copyWith(
        instructions: SubagentProfiles.browserUseInstructionsV1,
      );
      final merged = SubagentProfiles.mergeWithBuiltIns(<SubagentProfile>[
        legacy,
      ]);
      final upgraded = merged.firstWhere((p) => p.id == 'browser_use');
      expect(upgraded.instructions, builtin.instructions);
      expect(upgraded.instructions, contains('evaluate_script CONTRACT'));
    });

    test('a user-edited browser_use prompt is preserved verbatim', () {
      final builtin = SubagentProfiles.builtIn('browser_use');
      final edited = builtin.copyWith(instructions: 'MY CUSTOM BROWSER PROMPT');
      final merged = SubagentProfiles.mergeWithBuiltIns(<SubagentProfile>[
        edited,
      ]);
      expect(
        merged.firstWhere((p) => p.id == 'browser_use').instructions,
        'MY CUSTOM BROWSER PROMPT',
      );
    });

    test('the contract pins function and forbids sourcePath', () {
      final text = SubagentProfiles.builtIn('browser_use').instructions;
      expect(text, contains('`function` is the ONLY inline source'));
      expect(text, contains('NEVER use `sourcePath`'));
      expect(text, contains('Multi-line scripts are valid'));
    });
  });
}
