// ChatService.toggleTruncateAtTail — the context boundary toggle behind
// 「隔離上下文 / 解除隔離」.
//
// Contract pinned here:
// - the boundary moves to the message tail (and back to -1) on each call;
// - the conversation title is NEVER rewritten — the old 2026-10 behavior that
//   renamed the chat to the localized "New Chat" default is gone;
// - the messages themselves survive the toggle (non-destructive).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:OmniChat/core/services/agent/checkpoint/agent_run_checkpoint_store.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/storage/sqlite_chat_storage.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late SqliteChatStorage storage;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('omnichat_truncate_');
    Hive.init(directory.path);
    await AgentRunCheckpointStore.instance.close();
    storage = SqliteChatStorage(
      directory: directory,
      appVersion: 'test',
      background: false,
    );
    await storage.initialize();
  });

  tearDown(() async {
    await AgentRunCheckpointStore.instance.close();
    await Hive.close();
    await storage.dispose();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test(
    'toggle moves the boundary to the tail without renaming the chat',
    () async {
      final service = ChatService(storage: storage);
      await service.init();
      addTearDown(service.close);

      final conversation = await service.createConversation(title: '舊標題');
      await service.addMessage(
        conversationId: conversation.id,
        role: 'user',
        content: 'first',
      );
      await service.addMessage(
        conversationId: conversation.id,
        role: 'assistant',
        content: 'answer',
      );

      final isolated = await service.toggleTruncateAtTail(conversation.id);

      expect(isolated, isNotNull);
      expect(isolated!.truncateIndex, 2);
      expect(
        isolated.title,
        '舊標題',
        reason: '隔離上下文 must not rewrite the conversation title',
      );
      expect(isolated.isContextIsolated, isTrue);
      expect(
        service.getMessages(conversation.id).map((m) => m.content),
        orderedEquals(['first', 'answer']),
        reason: 'the messages stay — only the API context boundary moves',
      );

      final restored = await service.toggleTruncateAtTail(conversation.id);

      expect(restored!.truncateIndex, -1);
      expect(restored.title, '舊標題');
      expect(restored.isContextIsolated, isFalse);
      expect(service.getMessages(conversation.id), hasLength(2));
    },
  );

  test('draft conversations toggle the same way', () async {
    final service = ChatService(storage: storage);
    await service.init();
    addTearDown(service.close);

    // A draft keeps its messages in-memory only, so the boundary stays at the
    // empty tail until the first message promotes it.
    final draft = await service.createDraftConversation(title: '草稿');

    final toggled = await service.toggleTruncateAtTail(draft.id);

    expect(toggled, isNotNull);
    expect(toggled!.title, '草稿');
    // The toggle stores the (empty) tail as the boundary; the predicate treats
    // that as isolated so the next tap is labelled as a restore.
    expect(toggled.truncateIndex, 0);
    expect(toggled.isContextIsolated, isTrue);

    final back = await service.toggleTruncateAtTail(draft.id);
    expect(back!.truncateIndex, -1);
    expect(back.isContextIsolated, isFalse);
  });
}
