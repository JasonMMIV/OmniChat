import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/context_checkpoint.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/services/chat/compression/turn_range_planner.dart';

ChatMessage _m(
  String id,
  String role,
  String group,
  String content, {
  int version = 0,
}) {
  return ChatMessage(
    id: id,
    role: role,
    content: content,
    groupId: group,
    version: version,
    conversationId: 'c1',
  );
}

List<ChatMessage> _turns({int count = 4, int pad = 1}) {
  final out = <ChatMessage>[];
  for (var i = 0; i < count; i++) {
    final u = 'g${i * 2 + 1}';
    final a = 'g${i * 2 + 2}';
    out
      ..add(_m('u$i', 'user', u, 'u$i' * pad))
      ..add(_m('a$i', 'assistant', a, 'a$i' * pad));
  }
  return out;
}

ContextCheckpoint _checkpoint({
  required String start,
  required String end,
  String? keep,
  String summary = 'old summary',
  ContextCheckpointStatus status = ContextCheckpointStatus.active,
}) {
  final now = DateTime(2026, 1, 2);
  return ContextCheckpoint(
    id: 'old',
    conversationId: 'c1',
    summary: summary,
    originalSummary: summary,
    sourceStartGroupId: start,
    sourceEndGroupId: end,
    keepFromGroupId: keep,
    sourceFingerprint: 'ignored',
    templateId: 'general',
    status: status,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  final conversation = Conversation(id: 'c1', title: 't');

  TurnRangePlannerResult plan(
    List<ChatMessage> messages, {
    int keepTurns = 2,
    List<ContextCheckpoint> checkpoints = const <ContextCheckpoint>[],
    int windowTokens = 200000,
    ContextCheckpoint? recompress,
    Map<String, List<Map<String, dynamic>>> events =
        const <String, List<Map<String, dynamic>>>{},
  }) {
    return TurnRangePlanner.plan(
      rawMessages: messages,
      versionSelections: const {},
      conversation: conversation,
      checkpoints: checkpoints,
      keepTurns: keepTurns,
      windowTokens: windowTokens,
      estimateMessageTokens: (m) => m.content.length,
      hasToolEvents: (m) => (events[m.id] ?? const []).isNotEmpty,
      isPendingTool: (e) => (e['approvalState'] ?? '') == 'pending',
      readEvents: (id) => events[id] ?? const [],
      recompressTarget: recompress,
    );
  }

  test('keep 2 compresses the older turns and anchors on a user boundary', () {
    final result = plan(_turns(count: 4));
    final p = result.plan!;
    expect(p.sourceMessages.map((m) => m.id), <String>['u0', 'a0', 'u1', 'a1']);
    expect(p.retainedMessages.first.id, 'u2');
    expect(p.sourceStartGroupId, 'g1');
    expect(p.sourceEndGroupId, 'g4');
    expect(p.keepFromGroupId, 'g5');
    expect(p.retainedTailGroupIds, <String>['g5', 'g6', 'g7', 'g8']);
    expect(p.retainedTailGroupFingerprints, hasLength(4));
    expect(p.retainedTailGroupFingerprints.values, everyElement(isNotEmpty));
    expect(p.effectiveKeepTurns, 2);
    expect(p.adjustedByTokenCap, isFalse);
  });

  test('keep 0 compresses everything and leaves no keep anchor', () {
    final result = plan(_turns(count: 3), keepTurns: 0);
    final p = result.plan!;
    expect(p.sourceMessages.length, 6);
    expect(p.retainedMessages, isEmpty);
    expect(p.keepFromGroupId, isNull);
    expect(p.retainedTailGroupIds, isEmpty);
    expect(p.retainedTailGroupFingerprints, isEmpty);
    expect(p.sourceEndGroupId, 'g6');
  });

  test('30% window cap reduces the retained turns', () {
    final messages = _turns(count: 3, pad: 40);
    final result = plan(messages, keepTurns: 3, windowTokens: 300);
    final p = result.plan!;
    expect(p.adjustedByTokenCap, isTrue);
    expect(p.effectiveKeepTurns, lessThan(3));
    expect(p.retainedTokens, lessThanOrEqualTo((300 * 0.30).round()));
  });

  test('progressive update reuses the previous start and summary', () {
    final messages = <ChatMessage>[
      ..._turns(count: 4),
      _m('u4', 'user', 'g9', 'u4'),
      _m('a4', 'assistant', 'g10', 'a4'),
    ];
    final active = _checkpoint(start: 'g1', end: 'g4', keep: 'g5');
    final result = plan(
      messages,
      keepTurns: 2,
      checkpoints: <ContextCheckpoint>[active],
    );
    final p = result.plan!;
    expect(p.previousCheckpointId, 'old');
    expect(p.previousCheckpointSummary, 'old summary');
    expect(p.supersedeReason, ContextCheckpointSupersedeReason.progressive);
    expect(p.sourceStartGroupId, 'g1');
    // Already-condensed g1..g4 are not re-sent; only g5..g6 are new material.
    expect(p.sourceMessages.map((m) => m.id), <String>['u2', 'a2']);
    expect(p.sourceEndGroupId, 'g6');
  });

  test('recompress reads the original range and marks recompress', () {
    final active = _checkpoint(start: 'g1', end: 'g4', keep: 'g5');
    final result = plan(
      _turns(count: 3),
      checkpoints: <ContextCheckpoint>[active],
      recompress: active,
    );
    final p = result.plan!;
    expect(p.isRecompress, isTrue);
    expect(p.recompressTargetId, 'old');
    expect(p.supersedeReason, ContextCheckpointSupersedeReason.recompress);
    expect(p.sourceMessages.map((m) => m.id), <String>['u0', 'a0', 'u1', 'a1']);
    expect(p.retainedMessages.first.id, 'u2');
  });

  test('pending tools in the range block planning', () {
    final events = <String, List<Map<String, dynamic>>>{
      'a0': <Map<String, dynamic>>[
        <String, dynamic>{'name': 'file_read', 'approvalState': 'pending'},
      ],
    };
    final result = plan(_turns(count: 3), events: events);
    expect(result.plan, isNull);
    expect(result.error, 'pending_tools');
  });

  test('no user turns is an error', () {
    final result = plan(<ChatMessage>[_m('a', 'assistant', 'g1', 'answer')]);
    expect(result.error, 'no_turns');
  });

  test('empty user messages are skipped when counting turns', () {
    final messages = <ChatMessage>[
      _m('u0', 'user', 'g1', 'u0'),
      _m('a0', 'assistant', 'g2', 'a0'),
      _m('empty', 'user', 'g3', '   '),
      _m('a1', 'assistant', 'g4', 'a1'),
      _m('u1', 'user', 'g5', 'u1'),
      _m('a2', 'assistant', 'g6', 'a2'),
      _m('u2', 'user', 'g7', 'u2'),
      _m('a3', 'assistant', 'g8', 'a3'),
    ];
    final p = plan(messages, keepTurns: 2).plan!;
    expect(p.effectiveKeepTurns, 2);
    expect(p.retainedMessages.first.id, 'u1');
  });

  test(
    'progressive compression falls back when the previous start was deleted',
    () {
      final messages = _turns(count: 5)..removeAt(0);
      final active = _checkpoint(start: 'g1', end: 'g4', keep: 'g5');
      final result = plan(
        messages,
        keepTurns: 1,
        checkpoints: <ContextCheckpoint>[active],
      );
      final p = result.plan!;
      expect(p.previousCheckpointId, 'old');
      expect(p.sourceStartGroupId, 'g5');
      expect(p.sourceMessages.first.id, 'u2');
    },
  );
}
