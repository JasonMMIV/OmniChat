import 'package:flutter_test/flutter_test.dart';
import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/context_checkpoint.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/services/chat/storage/app_database.dart';
import 'package:OmniChat/core/services/chat/storage/chat_repository.dart';

ContextCheckpoint _cp(
  String id, {
  String conversationId = 'c1',
  String summary = 'summary',
  ContextCheckpointStatus status = ContextCheckpointStatus.active,
  String? supersedesId,
  ContextCheckpointSupersedeReason? reason,
  DateTime? createdAt,
  String sourceStartGroupId = 'g1',
  String sourceEndGroupId = 'g2',
  String? keepFromGroupId = 'g3',
}) {
  final now = createdAt ?? DateTime(2026, 1, 1);
  return ContextCheckpoint(
    id: id,
    conversationId: conversationId,
    summary: summary,
    originalSummary: 'original',
    sourceStartGroupId: sourceStartGroupId,
    sourceEndGroupId: sourceEndGroupId,
    keepFromGroupId: keepFromGroupId,
    sourceFingerprint: 'fp',
    templateId: 'general',
    status: status,
    supersedesId: supersedesId,
    supersedeReason: reason,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late AppDatabase db;
  late ChatRepository repo;

  setUp(() async {
    db = AppDatabase.inMemory(synchronousFull: true);
    repo = ChatRepository(db);
    await repo.upsertConversation(
      Conversation(id: 'c1', title: 'conversation'),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('upsert/list round-trips every field', () async {
    final cp = _cp('cp1');
    await repo.upsertContextCheckpoint(cp);
    final loaded = (await repo.listContextCheckpoints('c1')).single;
    expect(loaded.id, 'cp1');
    expect(loaded.summary, 'summary');
    expect(loaded.originalSummary, 'original');
    expect(loaded.sourceStartGroupId, 'g1');
    expect(loaded.sourceEndGroupId, 'g2');
    expect(loaded.keepFromGroupId, 'g3');
    expect(loaded.status, ContextCheckpointStatus.active);
    expect(loaded.isEdited, isTrue);
  });

  test(
    'applyNew supersedes the previous active row in one transaction',
    () async {
      await repo.upsertContextCheckpoint(_cp('cp1'));
      await repo.applyNewCheckpointSupersedingPrevious(
        _cp('cp2', supersedesId: 'cp1'),
        reason: ContextCheckpointSupersedeReason.progressive,
      );
      final rows = await repo.listContextCheckpoints('c1');
      expect(rows.map((c) => c.id), <String>['cp1', 'cp2']);
      expect(rows[0].status, ContextCheckpointStatus.superseded);
      expect(
        rows[0].supersedeReason,
        ContextCheckpointSupersedeReason.progressive,
      );
      expect(rows[1].status, ContextCheckpointStatus.active);
      expect((await repo.getActiveContextCheckpoint('c1'))!.id, 'cp2');
    },
  );

  test(
    'restore makes an older row active and supersedes the current one',
    () async {
      await repo.upsertContextCheckpoint(_cp('cp1'));
      await repo.applyNewCheckpointSupersedingPrevious(
        _cp('cp2', supersedesId: 'cp1'),
        reason: ContextCheckpointSupersedeReason.progressive,
      );
      await repo.restoreContextCheckpoint('cp1');
      final active = (await repo.getActiveContextCheckpoint('c1'))!;
      expect(active.id, 'cp1');
      final rows = await repo.listContextCheckpoints('c1');
      expect(
        rows.firstWhere((c) => c.id == 'cp2').supersedeReason,
        ContextCheckpointSupersedeReason.progressive,
      );
    },
  );

  test('counts and cascade deletion include checkpoints', () async {
    await repo.upsertContextCheckpoint(_cp('cp1'));
    expect((await repo.counts()).contextCheckpoints, 1);
    await repo.deleteConversation('c1');
    expect((await repo.counts()).contextCheckpoints, 0);
  });

  test('fork keeps checkpoint anchors for null-groupId messages', () async {
    final user = ChatMessage(
      role: 'user',
      content: 'old question',
      conversationId: 'c1',
    );
    final assistant = ChatMessage(
      role: 'assistant',
      content: 'old answer',
      conversationId: 'c1',
    );
    await repo.appendMessage(user);
    await repo.appendMessage(assistant);
    final checkpoint = _cp(
      'cp-fork',
      sourceStartGroupId: user.id,
      sourceEndGroupId: assistant.id,
      keepFromGroupId: null,
    );

    final fork = await repo.forkConversation(
      title: 'fork',
      assistantId: null,
      sourceMessages: <ChatMessage>[user, assistant],
      contextCheckpoints: <ContextCheckpoint>[checkpoint],
    );

    final messages = await repo.getMessages(fork.id);
    final clonedCheckpoint = (await repo.listContextCheckpoints(fork.id))
        .single;
    expect(messages.first.groupId, user.id);
    expect(messages.last.groupId, assistant.id);
    expect(clonedCheckpoint.sourceStartGroupId, messages.first.groupId);
    expect(clonedCheckpoint.sourceEndGroupId, messages.last.groupId);
  });

  test('clone with a filtered-out predecessor clears dangling links', () async {
    await repo.upsertConversation(Conversation(id: 'c2', title: 'fork'));
    await repo.upsertContextCheckpoint(_cp('cp1'));
    await repo.applyNewCheckpointSupersedingPrevious(
      _cp('cp2', supersedesId: 'cp1'),
      reason: ContextCheckpointSupersedeReason.progressive,
    );
    await repo.applyNewCheckpointSupersedingPrevious(
      _cp('cp3', supersedesId: 'cp2'),
      reason: ContextCheckpointSupersedeReason.progressive,
    );

    await repo.cloneContextCheckpoints(
      sourceConversationId: 'c1',
      targetConversationId: 'c2',
      include: (checkpoint) => checkpoint.id != 'cp1',
    );

    final cloned = await repo.listContextCheckpoints('c2');
    expect(cloned, hasLength(2));
    final cloned2 = cloned.first;
    final cloned3 = cloned.last;
    expect(cloned2.supersedesId, isNull);
    expect(
      cloned2.supersedeReason,
      ContextCheckpointSupersedeReason.progressive,
    );
    expect(cloned3.supersedesId, cloned2.id);
    expect(cloned3.supersedeReason, isNull);
  });

  test('clone keeps anchors and repoints supersede links', () async {
    await repo.upsertConversation(Conversation(id: 'c2', title: 'fork'));
    await repo.upsertContextCheckpoint(_cp('cp1'));
    await repo.applyNewCheckpointSupersedingPrevious(
      _cp('cp2', supersedesId: 'cp1'),
      reason: ContextCheckpointSupersedeReason.progressive,
    );
    await repo.cloneContextCheckpoints(
      sourceConversationId: 'c1',
      targetConversationId: 'c2',
    );
    final cloned = await repo.listContextCheckpoints('c2');
    expect(cloned.length, 2);
    expect(cloned.every((c) => c.conversationId == 'c2'), isTrue);
    expect(cloned.map((c) => c.sourceStartGroupId).toSet(), <String>{'g1'});
    final active = (await repo.getActiveContextCheckpoint('c2'))!;
    expect(active.supersedesId, isNotNull);
    expect(active.supersedesId, isNot('cp1'));
    expect(cloned.any((c) => c.id == active.supersedesId), isTrue);
  });
}
