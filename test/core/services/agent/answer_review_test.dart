// Answer Review v1 — pure logic tests (docs/answer_review_plan.md §11.1).
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/models/answer_review.dart';
import 'package:OmniChat/core/models/message_usage.dart';
import 'package:OmniChat/core/models/token_usage.dart';
import 'package:OmniChat/core/services/agent/answer_review.dart';

Map<String, dynamic> _issue(
  String severity, {
  String location = 'p1',
  String problem = 'wrong',
  String fix = 'fix it',
}) => <String, dynamic>{
  'severity': severity,
  'location': location,
  'problem': problem,
  'fix': fix,
};

void main() {
  // ------------------------------------------------------------------
  // AnswerReviewModeCodec
  // ------------------------------------------------------------------
  group('AnswerReviewModeCodec', () {
    test('parses the three persisted values', () {
      expect(AnswerReviewModeCodec.fromValue('off'), AnswerReviewMode.off);
      expect(AnswerReviewModeCodec.fromValue('smart'), AnswerReviewMode.smart);
      expect(
        AnswerReviewModeCodec.fromValue('always'),
        AnswerReviewMode.always,
      );
    });

    test('null / unknown values fall back to off', () {
      expect(AnswerReviewModeCodec.fromValue(null), AnswerReviewMode.off);
      expect(AnswerReviewModeCodec.fromValue('bogus'), AnswerReviewMode.off);
      expect(AnswerReviewModeCodec.fromValue(''), AnswerReviewMode.off);
    });

    test('round-trips through value', () {
      for (final mode in AnswerReviewMode.values) {
        expect(AnswerReviewModeCodec.fromValue(mode.value), mode);
      }
    });
  });

  // ------------------------------------------------------------------
  // Smart gate
  // ------------------------------------------------------------------
  group('shouldReviewDraft', () {
    test('off never reviews', () {
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.off,
          draft: 'a' * 5000,
          executedCallCount: 5,
        ),
        isFalse,
      );
    });

    test('always reviews any non-empty draft, skips empty', () {
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.always,
          draft: 'ok',
          executedCallCount: 0,
        ),
        isTrue,
      );
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.always,
          draft: '   \n  ',
          executedCallCount: 3,
        ),
        isFalse,
      );
    });

    test('smart triggers on tool results', () {
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: 'ok',
          executedCallCount: 1,
        ),
        isTrue,
      );
    });

    test('smart triggers on long answers', () {
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: 'a' * 600,
          executedCallCount: 0,
        ),
        isTrue,
      );
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: 'a' * 599,
          executedCallCount: 0,
        ),
        isFalse,
      );
    });

    test('smart triggers on code fences, URLs and percentages', () {
      final prefix = 'a' * 200;
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: '```dart\nx\n```',
          executedCallCount: 0,
        ),
        isTrue,
      );
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: 'see https://example.com/docs',
          executedCallCount: 0,
        ),
        isTrue,
      );
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: '$prefix growth 50%',
          executedCallCount: 0,
        ),
        isTrue,
      );
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: '$prefix with 12 and 34 numbers',
          executedCallCount: 0,
        ),
        isTrue,
      );
    });

    test('smart skips short greetings and pure tone replies', () {
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: '好的！',
          executedCallCount: 0,
        ),
        isFalse,
      );
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: '哈哈，这真是太棒了！！！',
          executedCallCount: 0,
        ),
        isFalse,
      );
    });
  });

  // ------------------------------------------------------------------
  // Verdict parser
  // ------------------------------------------------------------------
  group('parseReviewVerdict', () {
    test('pure JSON pass', () {
      final v = parseReviewVerdict('{"verdict":"pass","issues":[]}');
      expect(v.verdict, 'pass');
      expect(v.issues, isEmpty);
      expect(v.parsed, isTrue);
    });

    test('pure JSON revise with blocker', () {
      final v = parseReviewVerdict(
        jsonEncode(<String, dynamic>{
          'verdict': 'revise',
          'issues': [_issue('blocker')],
        }),
      );
      expect(v.verdict, 'revise');
      expect(v.hasBlockingIssues, isTrue);
      expect(v.blockingIssuesJson(), contains('blocker'));
    });

    test('code-fenced JSON parses', () {
      final v = parseReviewVerdict(
        '```json\n{"verdict":"revise","issues":[{"severity":"major","location":"l","problem":"p","fix":"f"}]}\n```',
      );
      expect(v.verdict, 'revise');
      expect(v.issues.single.severity, 'major');
    });

    test('JSON embedded in prose parses', () {
      final v = parseReviewVerdict(
        'Here is my review:\n{"verdict":"pass","issues":[]}\nThanks.',
      );
      expect(v.verdict, 'pass');
      expect(v.parsed, isTrue);
    });

    test('severity gate: pass verdict with blocker revises', () {
      final v = parseReviewVerdict(
        jsonEncode(<String, dynamic>{
          'verdict': 'pass',
          'issues': [_issue('blocker')],
        }),
      );
      expect(v.verdict, 'revise');
    });

    test('severity gate: revise verdict with minor-only passes', () {
      final v = parseReviewVerdict(
        jsonEncode(<String, dynamic>{
          'verdict': 'revise',
          'issues': [_issue('minor')],
        }),
      );
      expect(v.verdict, 'pass');
      expect(v.issues, hasLength(1));
    });

    test('tool-dependent finding is kept (revision can call tools)', () {
      final v = parseReviewVerdict(
        jsonEncode(<String, dynamic>{
          'verdict': 'revise',
          'issues': [
            _issue(
              'major',
              problem: 'Draft has no image.',
              fix: 'Use image_search and insert the photo.',
            ),
          ],
        }),
      );
      expect(v.verdict, 'revise');
      expect(v.issues, hasLength(1));
      expect(v.issues.single.problem, 'Draft has no image.');
    });
    test('Chinese image_search finding is kept', () {
      final v = parseReviewVerdict(
        jsonEncode(<String, dynamic>{
          'verdict': 'revise',
          'issues': [
            _issue(
              'major',
              problem: '草稿全篇沒有任何圖片。',
              fix: '使用 image_search 取得照片並插入 1–2 張圖片。',
            ),
          ],
        }),
      );
      expect(v.verdict, 'revise');
      expect(v.issues, hasLength(1));
      expect(v.issues.single.problem, '草稿全篇沒有任何圖片。');
    });

    test('tool-dependent and text findings both survive parsing', () {
      final v = parseReviewVerdict(
        jsonEncode(<String, dynamic>{
          'verdict': 'revise',
          'issues': [
            _issue(
              'major',
              problem: 'Missing image.',
              fix: 'Call image_search.',
            ),
            _issue(
              'major',
              problem: 'Wrong date.',
              fix: 'Change 2020 to 2021.',
            ),
          ],
        }),
      );
      expect(v.verdict, 'revise');
      expect(v.issues, hasLength(2));
      expect(
        v.issues.map((i) => i.problem),
        containsAll(<String>['Missing image.', 'Wrong date.']),
      );
    });

    test('plain-text REVISE becomes a revise verdict with the explanation', () {
      final v = parseReviewVerdict(
        'REVISE: The answer says 12% but the tool result says 8%.',
      );
      expect(v.verdict, 'revise');
      expect(v.issues, hasLength(1));
      expect(v.issues.single.severity, 'major');
      expect(v.issues.single.problem, contains('12%'));
      expect(v.parsed, isTrue);
    });

    test('plain-text PASS is accepted without JSON', () {
      final v = parseReviewVerdict('PASS. The answer is correct and complete.');
      expect(v.verdict, 'pass');
      expect(v.issues, isEmpty);
      expect(v.parsed, isTrue);
    });

    test('plain-text verdict uses the first PASS / REVISE occurrence', () {
      expect(parseReviewVerdict('PASS; no need to REVISE.').verdict, 'pass');
      expect(
        parseReviewVerdict('REVISE; this is not PASS yet.').verdict,
        'revise',
      );
    });

    test('malformed text fails open as pass', () {
      final v = parseReviewVerdict(
        'I think the answer is mostly fine, but maybe check the numbers.',
      );
      expect(v.verdict, 'pass');
      expect(v.parsed, isFalse);
    });

    test('unknown severity parses conservative as major', () {
      final v = parseReviewVerdict(
        jsonEncode(<String, dynamic>{
          'verdict': 'revise',
          'issues': [_issue('catastrophic')],
        }),
      );
      expect(v.issues.single.severity, 'major');
      expect(v.verdict, 'revise');
    });

    test('issues are capped at 6 and fields truncated', () {
      final issues = List.generate(
        9,
        (i) => _issue('blocker', location: 'l' * 400, problem: 'p' * 400),
      );
      final v = parseReviewVerdict(
        jsonEncode(<String, dynamic>{'verdict': 'revise', 'issues': issues}),
      );
      expect(v.issues, hasLength(6));
      expect(v.issues.first.location.length, kAnswerReviewMaxLocationChars);
      expect(v.issues.first.problem.length, kAnswerReviewMaxProblemChars);
    });

    test('huge raw responses are truncated before parsing', () {
      final huge =
          '{"verdict":"pass","issues":[]}${'x' * (kAnswerReviewMaxRawChars + 500)}';
      final v = parseReviewVerdict(huge);
      // Truncation keeps the leading JSON object parseable.
      expect(v.verdict, 'pass');
      expect(v.parsed, isTrue);
    });
  });

  group('containsToolCallMarkup', () {
    test('detects DeepSeek DSML and tagged tool-call syntax', () {
      expect(
        containsToolCallMarkup(
          '<｜｜DSML｜｜ calls>\n<｜｜DSML｜｜ invoke name="image_search">',
        ),
        isTrue,
      );
      expect(
        containsToolCallMarkup('<tool_call>\n<function=image_search>'),
        isTrue,
      );
      expect(containsToolCallMarkup('regular answer text'), isFalse);
      expect(containsToolCallMarkup(''), isFalse);
    });
  });

  // ------------------------------------------------------------------
  // Turn builders
  // ------------------------------------------------------------------
  group('buildReviewTurn / buildRevisionTurn', () {
    test('review turn lists only the tools that are actually available', () {
      final withTools = buildReviewTurn(
        working: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': 'question'},
        ],
        draft: 'my draft',
        availableTools: const <String>['image_search', 'web_fetch'],
      );
      expect(
        jsonEncode(withTools),
        contains('Tools available to the assistant: image_search, web_fetch'),
      );

      final withoutTools = buildReviewTurn(
        working: <Map<String, dynamic>>[
          <String, dynamic>{'role': 'user', 'content': 'question'},
        ],
        draft: 'my draft',
      );
      expect(
        jsonEncode(withoutTools),
        contains('No tools were available in this conversation'),
      );
    });

    test(
      'review prompt is a plain review request without rubric/JSON limits',
      () {
        final instruction = reviewInstruction(
          'my draft',
          availableTools: const <String>['image_search'],
        );
        expect(instruction, contains('Review the draft answer below'));
        expect(instruction, contains('answer PASS'));
        expect(
          instruction,
          contains('REVISE and explain what should be fixed'),
        );
        expect(instruction, contains('image_search'));
        expect(instruction, isNot(contains('"verdict"')));
        expect(instruction, isNot(contains('blocker')));
        expect(instruction, isNot(contains('under 300 characters')));
      },
    );

    test('reviewToolNames reads OpenAI and flat tool definitions', () {
      expect(
        reviewToolNames(const <Map<String, dynamic>>[
          <String, dynamic>{
            'type': 'function',
            'function': <String, dynamic>{'name': 'image_search'},
          },
          <String, dynamic>{'name': 'web_fetch'},
        ]),
        <String>['image_search', 'web_fetch'],
      );
      expect(reviewToolNames(null), isEmpty);
    });

    test('merges into a trailing user message (String content)', () {
      final working = <Map<String, dynamic>>[
        <String, dynamic>{'role': 'system', 'content': 'sys'},
        <String, dynamic>{'role': 'user', 'content': 'question'},
      ];
      final turn = buildReviewTurn(working: working, draft: 'my draft');
      expect(turn, hasLength(2));
      // No consecutive user messages: instruction merged into the last one.
      expect(turn.last['role'], 'user');
      expect(turn.last['content'], contains('question'));
      expect(turn.last['content'], contains('[ANSWER REVIEW'));
      expect(turn.last['content'], contains('<draft>\nmy draft\n</draft>'));
      // The original working list is untouched.
      expect(working.last['content'], 'question');
    });

    test('merges into a trailing user message (List content)', () {
      final working = <Map<String, dynamic>>[
        <String, dynamic>{
          'role': 'user',
          'content': <Map<String, dynamic>>[
            <String, dynamic>{'type': 'text', 'text': 'look at this'},
            <String, dynamic>{
              'type': 'image_url',
              'image_url': <String, dynamic>{'url': 'file:///x.png'},
            },
          ],
        },
      ];
      final turn = buildReviewTurn(working: working, draft: 'draft');
      final content = turn.last['content'] as List;
      expect(content, hasLength(3));
      expect((content.last as Map)['type'], 'text');
      expect(
        ((content.last as Map)['text'] as String),
        contains('[ANSWER REVIEW'),
      );
      expect((content.first as Map)['type'], 'text');
    });

    test('appends a user message after a tool result', () {
      final working = <Map<String, dynamic>>[
        <String, dynamic>{'role': 'user', 'content': 'q'},
        <String, dynamic>{
          'role': 'tool',
          'tool_call_id': 'c1',
          'content': 'result',
        },
      ];
      final turn = buildReviewTurn(working: working, draft: 'd');
      expect(turn, hasLength(3));
      expect(turn.last['role'], 'user');
      expect(turn.last['content'], contains('[ANSWER REVIEW'));
    });

    test('empty working list gets a fresh user message', () {
      final turn = buildReviewTurn(
        working: <Map<String, dynamic>>[],
        draft: 'd',
      );
      expect(turn, hasLength(1));
      expect(turn.single['role'], 'user');
    });

    test('revision turn carries draft and issues JSON', () {
      final turn = buildRevisionTurn(
        working: <Map<String, dynamic>>[],
        draft: 'my draft',
        issuesJson: '[{"severity":"blocker"}]',
      );
      final text = turn.single['content'] as String;
      expect(text, contains('[ANSWER REVISION'));
      expect(text, contains('<draft>\nmy draft\n</draft>'));
      expect(text, contains('[{"severity":"blocker"}]'));
    });
  });

  // ------------------------------------------------------------------
  // Extra-body sanitizer
  // ------------------------------------------------------------------
  group('sanitizeReviewExtraBody', () {
    test('strips tool / stream / request-shape keys, keeps reasoning', () {
      final out = sanitizeReviewExtraBody(<String, dynamic>{
        'tools': <dynamic>[],
        'tool_choice': 'auto',
        'stream': true,
        'model': 'should-not-override',
        'messages': <dynamic>[],
        'input': 'x',
        'reasoning_effort': 'high',
        'custom_field': 42,
      });
      expect(out, isNotNull);
      expect(out!.keys, <String>{'reasoning_effort', 'custom_field'});
      expect(out['reasoning_effort'], 'high');
    });

    test('null stays null', () {
      expect(sanitizeReviewExtraBody(null), isNull);
    });

    test('fully-stripped body yields an empty map', () {
      final out = sanitizeReviewExtraBody(<String, dynamic>{'stream': true});
      expect(out, isNotNull);
      expect(out, isEmpty);
    });
  });

  // ------------------------------------------------------------------
  // TokenUsage.sum
  // ------------------------------------------------------------------
  group('TokenUsage.sum', () {
    test('adds every column and accumulates message usage costs', () {
      const a = TokenUsage(
        promptTokens: 100,
        completionTokens: 50,
        cachedTokens: 10,
        totalTokens: 150,
        messageUsage: MessageUsage(costUsd: 0.01, inputTokens: 100),
      );
      const b = TokenUsage(
        promptTokens: 30,
        completionTokens: 20,
        cachedTokens: 5,
        totalTokens: 50,
        messageUsage: MessageUsage(costUsd: 0.02, inputTokens: 30),
      );
      final s = a.sum(b);
      expect(s.promptTokens, 130);
      expect(s.completionTokens, 70);
      expect(s.cachedTokens, 15);
      expect(s.totalTokens, 200);
      expect(s.messageUsage!.costUsd, closeTo(0.03, 1e-9));
      expect(s.messageUsage!.inputTokens, 130);
    });

    test('zero total falls back to prompt + completion', () {
      const a = TokenUsage(promptTokens: 10, completionTokens: 5);
      const b = TokenUsage(promptTokens: 1, completionTokens: 2);
      expect(a.sum(b).totalTokens, 18);
    });

    test('zero + zero stays zero and keeps null messageUsage', () {
      const a = TokenUsage();
      const b = TokenUsage();
      final s = a.sum(b);
      expect(s.totalTokens, 0);
      expect(s.messageUsage, isNull);
    });
  });

  // ------------------------------------------------------------------
  // TokenUsage.withReviewUsage (Answer Review v2 promptTokens isolation)
  // ------------------------------------------------------------------
  group('TokenUsage.withReviewUsage', () {
    test(
      'keeps main promptTokens/cachedTokens, accumulates total/completion/cost',
      () {
        const main = TokenUsage(
          promptTokens: 36000,
          completionTokens: 3000,
          cachedTokens: 30000,
          totalTokens: 39000,
          subagentTokens: 500,
          messageUsage: MessageUsage(costUsd: 0.10, inputTokens: 36000),
        );
        const review = TokenUsage(
          promptTokens: 40000,
          completionTokens: 400,
          cachedTokens: 38000,
          totalTokens: 40400,
          messageUsage: MessageUsage(costUsd: 0.02, inputTokens: 40000),
        );
        final combined = main.withReviewUsage(review);
        expect(combined.promptTokens, 36000);
        expect(combined.cachedTokens, 30000);
        expect(combined.completionTokens, 3400);
        expect(combined.totalTokens, 79400);
        expect(combined.subagentTokens, 500);
        expect(combined.messageUsage!.costUsd, closeTo(0.12, 1e-9));
      },
    );
  });

  // ------------------------------------------------------------------
  // Answer Review v2: first-line verdict, custom prompts, 4B dedup, R2 patch
  // ------------------------------------------------------------------
  group('v2 parser & custom prompt & 4B dedup & R2 patch', () {
    test('first non-empty line verdict takes precedence over later prose', () {
      expect(
        parseReviewVerdict('**PASS**\nNo need to REVISE anything.').verdict,
        'pass',
      );
      expect(
        parseReviewVerdict(
          'Verdict: PASS\nEven if someone asked to REVISE, it is fine.',
        ).verdict,
        'pass',
      );
      final r = parseReviewVerdict('- **REVISE**: Not ready to PASS yet.');
      expect(r.verdict, 'revise');
      expect(r.rawFeedback, contains('Not ready to PASS yet.'));
      expect(r.revisionFeedback(), contains('Not ready to PASS yet.'));
    });

    test('custom prompt replaces placeholders or auto-attaches draft', () {
      final withPlaceholder = reviewInstruction(
        'BODY',
        availableTools: const <String>['web_fetch'],
        customPrompt: 'Check:\n{{draft}}\nAvail: {{tools}}',
        preserveToolsOnWire: true,
      );
      expect(withPlaceholder, contains('[ANSWER REVIEW'));
      expect(
        withPlaceholder,
        contains(
          'Check:\nBODY\nAvail: Tools available to the assistant: web_fetch.',
        ),
      );
      expect(withPlaceholder, contains('Do not call any tools'));

      final withoutPlaceholder = reviewInstruction(
        'BODY',
        customPrompt: '用繁體中文嚴格審查。',
        preserveToolsOnWire: false,
      );
      expect(withoutPlaceholder, contains('用繁體中文嚴格審查。'));
      expect(withoutPlaceholder, contains('<draft>\nBODY\n</draft>'));

      final sameModelDefault = reviewInstruction(
        'BODY',
        customPrompt: kDefaultAnswerReviewPrompt,
        preserveToolsOnWire: true,
        draftInPriorAssistantTurn: true,
      );
      expect(
        sameModelDefault,
        contains('Review your draft answer directly above'),
      );
      expect(sameModelDefault, isNot(contains('<draft>')));
      expect(
        sameModelDefault,
        isNot(contains('Review the draft answer below')),
      );
    });

    test('Option 4B dedup skips only smart mode and never always mode', () {
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.smart,
          draft: 'a' * 1000,
          executedCallCount: 2,
          auditSubagentCompleted: true,
        ),
        isFalse,
      );
      expect(
        answerReviewSkipReason(
          mode: AnswerReviewMode.smart,
          draft: 'a' * 1000,
          executedCallCount: 2,
          auditSubagentCompleted: true,
        ),
        'dedup_subagent',
      );
      expect(
        answerReviewSkipReason(
          mode: AnswerReviewMode.smart,
          draft: 'a' * 1000,
          executedCallCount: 2,
          skillDisablesSelfReview: true,
        ),
        'dedup_skill',
      );
      expect(
        shouldReviewDraft(
          mode: AnswerReviewMode.always,
          draft: 'a' * 1000,
          executedCallCount: 2,
          auditSubagentCompleted: true,
          skillDisablesSelfReview: true,
        ),
        isTrue,
      );
    });

    test('isAuditSubagentIdentifier matches reviewer/audit and rejects general/explore', () {
      expect(isAuditSubagentIdentifier(profileId: 'reviewer'), isTrue);
      expect(isAuditSubagentIdentifier(role: 'research-auditor'), isTrue);
      expect(isAuditSubagentIdentifier(role: '事後審查員'), isTrue);
      expect(isAuditSubagentIdentifier(profileId: 'explore'), isFalse);
      expect(isAuditSubagentIdentifier(profileId: 'researcher'), isFalse);
      expect(isAuditSubagentIdentifier(profileId: 'coder'), isFalse);
    });

    test('applyRevisionOutput: single & multi-block SEARCH/REPLACE + tolerant line_trimmed', () {
      const draft = 'Title\n  value = 10\nFooter\nNote: old.';
      const patch = '''
```
<<<<<<< SEARCH
value = 10
=======
value = 20
>>>>>>> REPLACE

<<<<<<< SEARCH
Note: old.
=======
Note: verified.
>>>>>>> REPLACE
```
''';
      final res = applyRevisionOutput(draft, patch);
      expect(res.ok, isTrue);
      expect(res.mode, 'patch');
      expect(res.appliedCount, 2);
      expect(res.text, 'Title\n  value = 20\nFooter\nNote: verified.');
    });

    test('applyRevisionOutput: block_anchor & uniqueness guard & malformed rejection', () {
      const draft = 'Start\nmiddle A\nEnd\n\nStart\nmiddle A\nEnd';
      // Duplicate match (count == 2) must fail-open.
      const ambiguousPatch = '''
<<<<<<< SEARCH
Start
middle A
End
=======
Start
middle B
End
>>>>>>> REPLACE
''';
      final ambig = applyRevisionOutput(draft, ambiguousPatch);
      expect(ambig.ok, isFalse);
      expect(ambig.failReason, 'revision_patch_failed');

      // Missing match fails.
      const missingPatch = '''
<<<<<<< SEARCH
does not exist
=======
new text
>>>>>>> REPLACE
''';
      expect(applyRevisionOutput(draft, missingPatch).ok, isFalse);

      // Unclosed marker fails.
      const unclosed = '<<<<<<< SEARCH\nStart\n=======\nX';
      expect(applyRevisionOutput(draft, unclosed).ok, isFalse);

      // Stray prose outside patch blocks fails.
      const proseOutside =
          'Here is the fix:\n<<<<<<< SEARCH\nStart\n=======\nX\n>>>>>>> REPLACE';
      expect(applyRevisionOutput(draft, proseOutside).ok, isFalse);

      // Empty search fails.
      const emptySearch = '<<<<<<< SEARCH\n   \n=======\nX\n>>>>>>> REPLACE';
      expect(applyRevisionOutput(draft, emptySearch).ok, isFalse);

      // Full-text rewrite (no markers, even with Setext `=======`) succeeds as rewrite.
      const rewrite = 'New Heading\n=======\nFull rewritten body.';
      final rw = applyRevisionOutput(draft, rewrite);
      expect(rw.ok, isTrue);
      expect(rw.mode, 'rewrite');
      expect(rw.text, rewrite);
    });

    test('applyRevisionOutput: #1 malformed variant markers & unified diffs fail-open without breaking prose tutorials', () {
      const draft = 'Alpha line\nBeta line\nGamma line';

      // Variant conflict markers with trailing label must NOT leak as full rewrite.
      const variantLabel = '''
<<<<<<< SEARCH: 標題
Alpha line
=======
Alpha updated
>>>>>>> REPLACE
''';
      final rVariant = applyRevisionOutput(draft, variantLabel);
      expect(rVariant.ok, isFalse);
      expect(rVariant.failReason, 'revision_patch_failed');

      const altConflict = '''
```
<<<<<<< ORIGINAL
Alpha line
=======
Alpha updated
>>>>>>> UPDATED
```
''';
      final rAlt = applyRevisionOutput(draft, altConflict);
      expect(rAlt.ok, isFalse);
      expect(rAlt.failReason, 'revision_patch_failed');

      // Unified diffs (bare or outer fenced) must NOT leak as rewrite.
      const bareDiff =
          '--- a/answer.md\n+++ b/answer.md\n@@ -1,2 +1,2 @@\n-Alpha line\n+Alpha 2';
      expect(
        applyRevisionOutput(draft, bareDiff).failReason,
        'revision_patch_failed',
      );

      const fencedDiff =
          '```diff\n--- a/answer.md\n+++ b/answer.md\n@@ -1,2 +1,2 @@\n-Alpha line\n+Alpha 2\n```';
      expect(
        applyRevisionOutput(draft, fencedDiff).failReason,
        'revision_patch_failed',
      );

      // Legitimate Markdown `---` horizontal rules and fenced tutorials MUST still pass as rewrite.
      const proseWithHr = 'Updated section\n\n---\n\nSecond section.';
      final rwHr = applyRevisionOutput(draft, proseWithHr);
      expect(rwHr.ok, isTrue);
      expect(rwHr.mode, 'rewrite');

      const proseWithDiffTutorial = '''
Here is how to read a unified diff:

```diff
--- a/example.txt
+++ b/example.txt
@@ -1,2 +1,2 @@
-old
+new
```

Hope that clarifies!
''';
      final rwTut = applyRevisionOutput(draft, proseWithDiffTutorial);
      expect(rwTut.ok, isTrue);
      expect(rwTut.mode, 'rewrite');

      const proseWithConflictTutorial = '''
When Git shows a merge conflict, it looks like this:

```
<<<<<<< HEAD
ours
=======
theirs
>>>>>>> feature
```

Resolve both markers before committing.
''';
      final rwConflictTut = applyRevisionOutput(
        draft,
        proseWithConflictTutorial,
      );
      expect(rwConflictTut.ok, isTrue);
      expect(rwConflictTut.mode, 'rewrite');
    });

    test('applyRevisionOutput: per-block code fences & fenced code inside SEARCH/REPLACE body', () {
      const draft = 'Intro text\n\n```dart\nfinal x = 1;\n```\n\nOutro text';
      const perBlockFenced = '''
```
<<<<<<< SEARCH
Intro text
=======
Updated intro
>>>>>>> REPLACE
```

```
<<<<<<< SEARCH
```dart
final x = 1;
```
=======
```dart
final x = 2;
```
>>>>>>> REPLACE
```
''';
      final res = applyRevisionOutput(draft, perBlockFenced);
      expect(res.ok, isTrue);
      expect(res.mode, 'patch');
      expect(res.appliedCount, 2);
      expect(
        res.text,
        'Updated intro\n\n```dart\nfinal x = 2;\n```\n\nOutro text',
      );
    });

    test('parseReviewVerdict: #2 negation guards, explicit verdict lines, and fail-open', () {
      final negatedRevise = parseReviewVerdict(
        'No issues found — no REVISE needed.',
      );
      expect(negatedRevise.verdict, 'pass');
      expect(negatedRevise.parsed, isFalse);

      final lowercaseNothing = parseReviewVerdict(
        'Looks good, nothing to revise.',
      );
      expect(lowercaseNothing.verdict, 'pass');
      expect(lowercaseNothing.parsed, isFalse);

      final negatedPass = parseReviewVerdict(
        'The draft does not PASS because step 2 is wrong.',
      );
      expect(negatedPass.verdict, 'pass');
      expect(negatedPass.parsed, isFalse);

      final standaloneSecondLine = parseReviewVerdict(
        'Checked calculations:\nREVISE\n1. Fix 12% to 8%.',
      );
      expect(standaloneSecondLine.verdict, 'revise');
      expect(standaloneSecondLine.parsed, isTrue);
      expect(standaloneSecondLine.rawFeedback, contains('Fix 12% to 8%.'));

      final trailingVerdictLabel = parseReviewVerdict(
        'Everything checks out.\nVerdict: PASS',
      );
      expect(trailingVerdictLabel.verdict, 'pass');
      expect(trailingVerdictLabel.parsed, isTrue);

      final trailingStandalonePass = parseReviewVerdict(
        'Summary: accurate.\nPASS',
      );
      expect(trailingStandalonePass.verdict, 'pass');
      expect(trailingStandalonePass.parsed, isTrue);

      final unnegatedUpperRevise = parseReviewVerdict(
        'Section 2 needs a fix — REVISE the table.',
      );
      expect(unnegatedUpperRevise.verdict, 'revise');
      expect(unnegatedUpperRevise.parsed, isTrue);
    });

    test('isAuditSubagentIdentifier: #6 word/camelCase boundaries exclude Previewer', () {
      expect(isAuditSubagentIdentifier(profileId: 'Previewer'), isFalse);
      expect(isAuditSubagentIdentifier(profileId: 'ui-preview'), isFalse);
      expect(isAuditSubagentIdentifier(profileName: 'PreviewAgent'), isFalse);
      expect(isAuditSubagentIdentifier(role: 'markdown_previewer'), isFalse);
      expect(isAuditSubagentIdentifier(role: 'auditorium'), isFalse);

      expect(isAuditSubagentIdentifier(profileId: 'code_reviewer'), isTrue);
      expect(isAuditSubagentIdentifier(profileName: 'CodeReviewer'), isTrue);
      expect(isAuditSubagentIdentifier(profileName: 'HTTPReviewer'), isTrue);
      expect(isAuditSubagentIdentifier(role: 'fact_verifier'), isTrue);
      expect(isAuditSubagentIdentifier(role: 'ReviewAgent'), isTrue);
    });

    test('buildDefaultAnswerReviewPrompt: #7 derives both above/below variants from shared tail', () {
      expect(
        buildDefaultAnswerReviewPrompt(draftAbove: false),
        kDefaultAnswerReviewPrompt,
      );
      final above = buildDefaultAnswerReviewPrompt(draftAbove: true);
      expect(above, contains('directly above'));
      expect(above, contains('answer PASS'));
      expect(above, contains('answer\nREVISE'));
    });
  });
}
