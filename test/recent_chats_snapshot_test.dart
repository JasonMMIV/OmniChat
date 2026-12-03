import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/services/chat/recent_chats_prompts.dart';
import 'package:OmniChat/core/services/chat/recent_chats_snapshot.dart';

RecentChatsEntry _entry(
  String id, {
  String? title,
  String digest = '',
  bool partial = false,
  int day = 1,
}) => RecentChatsEntry(
  id: id,
  title: title ?? 'Conversation $id',
  date: DateTime(2026, 12, day),
  digest: digest,
  partial: partial,
);

RecentChatsSnapshot _snapshot({
  String conversationId = 'c1',
  String? assistantId = 'a1',
  bool supportsTools = true,
}) => RecentChatsSnapshot(
  conversationId: conversationId,
  rendered: '<recent_chats>\nold\n</recent_chats>',
  sourceHash: 'hash',
  builtAt: DateTime(2026, 12, 1),
  assistantId: assistantId,
  supportsTools: supportsTools,
  entryCount: 1,
);

void main() {
  group('renderRecentChatsEntries', () {
    test(
      'advertises tools only when the model supports them (fail-closed)',
      () {
        final entries = <RecentChatsEntry>[_entry('c1', digest: 'decided X')];

        final withTools = renderRecentChatsEntries(
          entries: entries,
          supportsTools: true,
        );
        expect(withTools, contains(RecentChatsPrompts.toolsHint));
        expect(withTools, contains('recent_chats_search'));
        expect(withTools, isNot(contains(RecentChatsPrompts.noToolsHint)));

        final withoutTools = renderRecentChatsEntries(
          entries: entries,
          supportsTools: false,
        );
        expect(withoutTools, isNot(contains('recent_chats_search')));
        expect(withoutTools, isNot(contains('recent_chats_read')));
        expect(withoutTools, contains(RecentChatsPrompts.noToolsHint));
      },
    );

    test('renders id, date, title and digest in a stable XML shape', () {
      final rendered = renderRecentChatsEntries(
        entries: <RecentChatsEntry>[
          _entry('c_7f3a', title: 'Flutter refactor', digest: 'Decided A.'),
        ],
        supportsTools: true,
      );

      expect(
        rendered,
        contains('<conversation id="c_7f3a" date="2026-12-01">'),
      );
      expect(rendered, contains('<title>Flutter refactor</title>'));
      expect(rendered, contains('<digest>Decided A.</digest>'));
      expect(rendered, startsWith('<recent_chats>'));
      expect(rendered, endsWith('</recent_chats>'));
    });

    test('escapes XML metacharacters and omits an empty digest', () {
      final rendered = renderRecentChatsEntries(
        entries: <RecentChatsEntry>[
          _entry('c1', title: 'A & B <script>', digest: ''),
        ],
        supportsTools: false,
      );
      expect(rendered, contains('A &amp; B &lt;script&gt;'));
      expect(rendered, isNot(contains('<digest>')));
    });

    test('marks checkpoint-derived digests as partial', () {
      final rendered = renderRecentChatsEntries(
        entries: <RecentChatsEntry>[
          _entry('c1', digest: 'head only', partial: true),
        ],
        supportsTools: true,
      );
      expect(rendered, contains('partial="true"'));
    });
  });

  group('shouldRebuildRecentChatsSnapshot', () {
    const idle = Duration(minutes: 30);
    final now = DateTime(2026, 12, 3, 12);

    test('rebuilds on first assembly', () {
      expect(
        shouldRebuildRecentChatsSnapshot(
          cached: null,
          assistantId: 'a1',
          supportsTools: true,
          lastSuccessfulRequestAt: now,
          now: now,
          cacheExpiryIdleThreshold: idle,
        ),
        isTrue,
      );
    });

    test('keeps the frozen bytes within the cache window', () {
      expect(
        shouldRebuildRecentChatsSnapshot(
          cached: _snapshot(),
          assistantId: 'a1',
          supportsTools: true,
          lastSuccessfulRequestAt: now.subtract(const Duration(minutes: 5)),
          now: now,
          cacheExpiryIdleThreshold: idle,
        ),
        isFalse,
      );
    });

    test('rebuilds when the assistant changes', () {
      expect(
        shouldRebuildRecentChatsSnapshot(
          cached: _snapshot(),
          assistantId: 'a2',
          supportsTools: true,
          lastSuccessfulRequestAt: now,
          now: now,
          cacheExpiryIdleThreshold: idle,
        ),
        isTrue,
      );
    });

    test('rebuilds when tool support changes', () {
      expect(
        shouldRebuildRecentChatsSnapshot(
          cached: _snapshot(supportsTools: true),
          assistantId: 'a1',
          supportsTools: false,
          lastSuccessfulRequestAt: now,
          now: now,
          cacheExpiryIdleThreshold: idle,
        ),
        isTrue,
      );
    });

    test('rebuilds only once the provider prefix cache is cold', () {
      expect(
        shouldRebuildRecentChatsSnapshot(
          cached: _snapshot(),
          assistantId: 'a1',
          supportsTools: true,
          lastSuccessfulRequestAt: now.subtract(const Duration(minutes: 29)),
          now: now,
          cacheExpiryIdleThreshold: idle,
        ),
        isFalse,
      );
      expect(
        shouldRebuildRecentChatsSnapshot(
          cached: _snapshot(),
          assistantId: 'a1',
          supportsTools: true,
          lastSuccessfulRequestAt: now.subtract(const Duration(minutes: 30)),
          now: now,
          cacheExpiryIdleThreshold: idle,
        ),
        isTrue,
      );
    });
  });

  group('shouldSkipDigestForInsufficientMaterial', () {
    test('never digests tool-only rounds', () {
      expect(
        shouldSkipDigestForInsufficientMaterial(
          meaningfulNewCount: 0,
          hasPreviousDigest: true,
          manualEdited: false,
        ),
        isTrue,
      );
    });

    test('a first digest needs a full round', () {
      expect(
        shouldSkipDigestForInsufficientMaterial(
          meaningfulNewCount: 1,
          hasPreviousDigest: false,
          manualEdited: false,
        ),
        isTrue,
      );
      expect(
        shouldSkipDigestForInsufficientMaterial(
          meaningfulNewCount: 2,
          hasPreviousDigest: false,
          manualEdited: false,
        ),
        isFalse,
      );
    });

    test('a hand-edited digest waits for 6 new messages, once', () {
      for (var i = 1; i < 6; i++) {
        expect(
          shouldSkipDigestForInsufficientMaterial(
            meaningfulNewCount: i,
            hasPreviousDigest: true,
            manualEdited: true,
          ),
          isTrue,
          reason: '$i messages must not overwrite a manual edit',
        );
      }
      expect(
        shouldSkipDigestForInsufficientMaterial(
          meaningfulNewCount: 6,
          hasPreviousDigest: true,
          manualEdited: true,
        ),
        isFalse,
      );
    });

    test('normal incremental updates need one new message', () {
      expect(
        shouldSkipDigestForInsufficientMaterial(
          meaningfulNewCount: 1,
          hasPreviousDigest: true,
          manualEdited: false,
        ),
        isFalse,
      );
    });
  });

  group('resolveDigestStartIndex', () {
    test('resumes after the anchored group instead of counting messages', () {
      final groups = <String>['g1', 'g2', 'g3', 'g4'];
      expect(
        resolveDigestStartIndex(
          orderedGroupIds: groups,
          lastCoveredGroupId: 'g2',
          lastSummarizedMessageCount: 99,
        ),
        2,
      );
    });

    test('does not repeat when a middle message was deleted', () {
      // g2 was covered, then deleted; the anchor falls back to a full rebuild
      // rather than guessing an index and skipping g3.
      expect(
        resolveDigestStartIndex(
          orderedGroupIds: <String>['g1', 'g3', 'g4'],
          lastCoveredGroupId: 'g2',
          lastSummarizedMessageCount: 1,
        ),
        0,
      );
    });

    test('re-digests when the anchored group selected a new version', () {
      final groups = <String>['g1', 'g2', 'g3'];
      // The last covered group was regenerated (version 1 -> 2): start at the
      // group again so the new answer enters the digest.
      expect(
        resolveDigestStartIndex(
          orderedGroupIds: groups,
          orderedVersions: <int>[0, 2, 0],
          lastCoveredGroupId: 'g2',
          lastCoveredVersion: 1,
          lastSummarizedMessageCount: 3,
        ),
        1,
      );
      // Same version -> resume after it.
      expect(
        resolveDigestStartIndex(
          orderedGroupIds: groups,
          orderedVersions: <int>[0, 2, 0],
          lastCoveredGroupId: 'g2',
          lastCoveredVersion: 2,
          lastSummarizedMessageCount: 3,
        ),
        2,
      );
    });

    test('legacy count fallback maps 1:1 when no versions were collapsed', () {
      expect(
        resolveDigestStartIndex(
          orderedGroupIds: <String>['g1', 'g2', 'g3'],
          lastCoveredGroupId: null,
          lastSummarizedMessageCount: 2,
        ),
        2,
      );
    });

    test(
      'unmappable legacy count rebuilds instead of starting past the tail',
      () {
        expect(
          resolveDigestStartIndex(
            orderedGroupIds: <String>['g1', 'g2'],
            lastCoveredGroupId: null,
            lastSummarizedMessageCount: 7,
          ),
          0,
        );
      },
    );
  });

  group('shouldDiscardDigestWrite', () {
    final editedAt = DateTime(2026, 12, 3, 10);

    test('keeps a digest written against unchanged state', () {
      expect(
        shouldDiscardDigestWrite(
          previousDigest: 'OLD',
          previousManualEditedAt: null,
          hadAnchor: true,
          latestSummary: 'OLD',
          latestAnchorExists: true,
          latestManualEditedAt: null,
        ),
        isFalse,
      );
    });

    test('discards a digest when the summary changed mid-flight', () {
      expect(
        shouldDiscardDigestWrite(
          previousDigest: 'OLD',
          previousManualEditedAt: null,
          hadAnchor: true,
          latestSummary: 'MANUAL',
          latestAnchorExists: true,
          latestManualEditedAt: editedAt,
        ),
        isTrue,
      );
    });

    test('discards a digest when the anchor was cleared mid-flight', () {
      expect(
        shouldDiscardDigestWrite(
          previousDigest: 'OLD',
          previousManualEditedAt: null,
          hadAnchor: true,
          latestSummary: 'OLD',
          latestAnchorExists: false,
          latestManualEditedAt: null,
        ),
        isTrue,
      );
    });

    test('discards a digest when only the manual-edit marker changed', () {
      expect(
        shouldDiscardDigestWrite(
          previousDigest: 'OLD',
          previousManualEditedAt: null,
          hadAnchor: true,
          latestSummary: 'OLD',
          latestAnchorExists: true,
          latestManualEditedAt: editedAt,
        ),
        isTrue,
      );
    });
  });

  group('snapshot serialisation', () {
    test('round-trips every field', () {
      final original = _snapshot();
      final decoded = RecentChatsSnapshot.tryDecode(original.encodeToString());
      expect(decoded, isNotNull);
      expect(decoded!.conversationId, original.conversationId);
      expect(decoded.rendered, original.rendered);
      expect(decoded.assistantId, original.assistantId);
      expect(decoded.supportsTools, original.supportsTools);
      expect(decoded.entryCount, original.entryCount);
      expect(decoded.builtAt, original.builtAt);
    });

    test('rejects corrupt or empty rows', () {
      expect(RecentChatsSnapshot.tryDecode('not json'), isNull);
      expect(
        RecentChatsSnapshot.tryDecode('{"conversationId":"c1","rendered":""}'),
        isNull,
      );
    });
  });

  group('renderDigestPrompt', () {
    test('fills legacy and canonical placeholders', () {
      final legacy = RecentChatsPrompts.renderDigestPrompt(
        'prev={previous_summary}; new={user_messages}',
        previousDigest: 'OLD',
        transcript: 'NEW',
      );
      expect(legacy, 'prev=OLD; new=NEW');

      final canonical = RecentChatsPrompts.renderDigestPrompt(
        '{previous_digest}|{user_messages}',
        previousDigest: 'OLD',
        transcript: 'NEW',
      );
      expect(canonical, 'OLD|NEW');
    });

    test('does not re-expand placeholders inside inserted content', () {
      final prompt = RecentChatsPrompts.renderDigestPrompt(
        'prev={previous_digest}\nnew={user_messages}',
        previousDigest: 'literal {user_messages}',
        transcript: 'REAL TRANSCRIPT',
      );
      expect(prompt, 'prev=literal {user_messages}\nnew=REAL TRANSCRIPT');
    });

    test('appends data to a custom prompt without placeholders', () {
      final prompt = RecentChatsPrompts.renderDigestPrompt(
        'Just summarize this.',
        previousDigest: 'OLD',
        transcript: 'NEW',
      );
      expect(prompt, startsWith('Just summarize this.'));
      expect(prompt, contains('<previous_digest>\nOLD'));
      expect(prompt, contains('<new_messages>\nNEW'));
    });

    test('default prompt asks for conclusions and both roles', () {
      expect(
        RecentChatsPrompts.defaultDigestPrompt,
        contains('{previous_summary}'),
      );
      expect(
        RecentChatsPrompts.defaultDigestPrompt,
        contains('{user_messages}'),
      );
      expect(
        RecentChatsPrompts.defaultDigestPrompt,
        contains('conclusions reached'),
      );
      expect(RecentChatsPrompts.defaultDigestPrompt, contains('200-300'));
    });
  });

  group('source hash', () {
    test('is stable for identical entries and changes with a digest', () {
      final a = <RecentChatsEntry>[_entry('c1', digest: 'A')];
      final b = <RecentChatsEntry>[_entry('c1', digest: 'A')];
      final c = <RecentChatsEntry>[_entry('c1', digest: 'B')];
      expect(recentChatsSourceHash(a), recentChatsSourceHash(b));
      expect(recentChatsSourceHash(a), isNot(recentChatsSourceHash(c)));
    });
  });
}
