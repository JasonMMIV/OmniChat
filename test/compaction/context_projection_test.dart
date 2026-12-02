import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/context_checkpoint.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/services/chat/compression/context_projection.dart';

ChatMessage _m({
  required String id,
  required String role,
  required String content,
  required String groupId,
  int version = 0,
  int? promptTokens,
}) {
  return ChatMessage(
    id: id,
    role: role,
    content: content,
    groupId: groupId,
    version: version,
    conversationId: 'c1',
    timestamp: DateTime(2026, 1, 1),
    promptTokens: promptTokens,
  );
}

ContextCheckpoint _checkpoint({
  String id = 'cp1',
  String start = 'g1',
  String end = 'g2',
  String? keep = 'g3',
  String summary = '- objective: test',
  ContextCheckpointStatus status = ContextCheckpointStatus.active,
  DateTime? createdAt,
}) {
  final now = createdAt ?? DateTime(2026, 1, 2);
  return ContextCheckpoint(
    id: id,
    conversationId: 'c1',
    summary: summary,
    originalSummary: summary,
    sourceStartGroupId: start,
    sourceEndGroupId: end,
    keepFromGroupId: keep,
    sourceFingerprint: 'fp',
    templateId: 'general',
    status: status,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  final messages = <ChatMessage>[
    _m(id: 'm1', role: 'user', content: 'u1', groupId: 'g1'),
    _m(id: 'm2', role: 'assistant', content: 'a1', groupId: 'g2'),
    _m(id: 'm3', role: 'user', content: 'u2', groupId: 'g3'),
    _m(id: 'm4', role: 'assistant', content: 'a2', groupId: 'g4'),
  ];

  test('collapses to the selected version per group', () {
    final versions = <String, int>{'g1': 0};
    final list = <ChatMessage>[
      _m(id: 'v0', role: 'user', content: 'old', groupId: 'g1', version: 0),
      _m(id: 'v1', role: 'user', content: 'new', groupId: 'g1', version: 1),
    ];
    expect(collapseMessageVersions(list, const {}).single.content, 'new');
    expect(collapseMessageVersions(list, versions).single.content, 'old');
  });

  test('applies the checkpoint and keeps the live tail verbatim', () {
    final result = projectContext(
      messages: messages,
      versionSelections: const {},
      conversation: Conversation(id: 'c1', title: 't'),
      checkpoints: <ContextCheckpoint>[_checkpoint()],
    );
    expect(result.hasAppliedCheckpoint, isTrue);
    expect(result.retained.map((m) => m.id), <String>['m3', 'm4']);
    expect(result.checkpointEnvelope, contains('<conversation_checkpoint>'));
    expect(result.checkpointEnvelope, contains('- objective: test'));
    expect(result.checkpointEnvelope, isNot(contains('<continuation_notice>')));
  });

  test('adds a continuation notice when the tail starts with an assistant', () {
    final result = projectContext(
      messages: <ChatMessage>[messages[0], messages[1], messages[3]],
      versionSelections: const {},
      conversation: Conversation(id: 'c1', title: 't'),
      checkpoints: <ContextCheckpoint>[_checkpoint(keep: null)],
    );
    expect(result.hasAppliedCheckpoint, isTrue);
    expect(result.retained.map((m) => m.id), <String>['m4']);
    expect(result.checkpointEnvelope, contains('<continuation_notice>'));
  });

  test('falls back to the keep anchor when the source end was deleted', () {
    final result = projectContext(
      messages: <ChatMessage>[messages[0], messages[2], messages[3]],
      versionSelections: const {},
      conversation: Conversation(id: 'c1', title: 't'),
      checkpoints: <ContextCheckpoint>[_checkpoint()],
    );
    expect(result.hasAppliedCheckpoint, isTrue);
    expect(result.sourceDeleted, isTrue);
    expect(result.retained.map((m) => m.id), <String>['m3', 'm4']);
  });

  test('never truncates when both anchors were deleted', () {
    final result = projectContext(
      messages: <ChatMessage>[messages[0], messages[3]],
      versionSelections: const {},
      conversation: Conversation(id: 'c1', title: 't'),
      checkpoints: <ContextCheckpoint>[_checkpoint()],
    );
    expect(result.hasAppliedCheckpoint, isFalse);
    expect(result.sourceDeleted, isTrue);
    expect(result.retained.length, 2);
  });

  test('skips a checkpoint covered by the isolation boundary', () {
    final result = projectContext(
      messages: messages,
      versionSelections: const {},
      conversation: Conversation(id: 'c1', title: 't', truncateIndex: 2),
      checkpoints: <ContextCheckpoint>[_checkpoint()],
    );
    expect(result.hasAppliedCheckpoint, isFalse);
    expect(result.checkpointCoveredByIsolation, isTrue);
    expect(result.retained.map((m) => m.id), <String>['m3', 'm4']);
  });

  test('keep anchor deleted falls forward to the next user boundary', () {
    final result = projectContext(
      messages: <ChatMessage>[
        messages[0],
        messages[1],
        messages[2],
        messages[3],
      ],
      versionSelections: const {},
      conversation: Conversation(id: 'c1', title: 't'),
      checkpoints: <ContextCheckpoint>[_checkpoint(keep: 'g3')],
    );
    // g3 still exists here; the deleted-anchor case is covered by the next
    // assertion set below.
    expect(result.hasAppliedCheckpoint, isTrue);
    expect(result.keepAnchorFallback, isFalse);

    final deletedKeep = projectContext(
      messages: <ChatMessage>[
        messages[0],
        messages[1],
        messages[3],
        _m(id: 'm5', role: 'user', content: 'u3', groupId: 'g5'),
      ],
      versionSelections: const {},
      conversation: Conversation(id: 'c1', title: 't'),
      checkpoints: <ContextCheckpoint>[_checkpoint(keep: 'g3')],
    );
    expect(deletedKeep.hasAppliedCheckpoint, isTrue);
    expect(deletedKeep.keepAnchorFallback, isTrue);
    expect(deletedKeep.retained.first.id, 'm5');
  });

  test('fingerprint ignores regenerated message ids (fork-stable)', () {
    final forked = <ChatMessage>[
      _m(id: 'new1', role: 'user', content: 'u1', groupId: 'g1'),
      _m(id: 'new2', role: 'assistant', content: 'a1', groupId: 'g2'),
    ];
    expect(
      buildContextFingerprint(forked, startGroupId: 'g1', endGroupId: 'g2'),
      buildContextFingerprint(
        <ChatMessage>[messages[0], messages[1]],
        startGroupId: 'g1',
        endGroupId: 'g2',
      ),
    );
  });

  test('fingerprint changes when the selected version content changes', () {
    final fp = buildContextFingerprint(
      messages,
      startGroupId: 'g1',
      endGroupId: 'g2',
    );
    final edited = <ChatMessage>[
      messages[0],
      _m(id: 'm2', role: 'assistant', content: 'edited', groupId: 'g2'),
      messages[2],
      messages[3],
    ];
    final fp2 = buildContextFingerprint(
      edited,
      startGroupId: 'g1',
      endGroupId: 'g2',
    );
    expect(fp, isNotEmpty);
    expect(fp2, isNotEmpty);
    expect(fp, isNot(fp2));
  });
}
