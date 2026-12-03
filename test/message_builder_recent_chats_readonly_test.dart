// Manual compression defaults to the same chat model and relies on a
// byte-identical system prefix for the Layer-1 cache. Its read-only mode must
// reuse the frozen `<recent_chats>` bytes and never rebuild or persist them
// under the compression model's verdict. This file exercises the real
// MessageBuilderService against an injected Hive store and a fake ChatService.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:OmniChat/core/models/assistant.dart';
import 'package:OmniChat/core/models/context_checkpoint.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/recent_chats_prompts.dart';
import 'package:OmniChat/core/services/chat/recent_chats_snapshot_store.dart';
import 'package:OmniChat/features/home/services/message_builder_service.dart';

class _FakeChatService extends ChatService {
  _FakeChatService(this.conversations);

  final List<Conversation> conversations;

  @override
  List<Conversation> getAllConversations() => conversations;

  @override
  List<ContextCheckpoint> getContextCheckpoints(String conversationId) =>
      const <ContextCheckpoint>[];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late RecentChatsSnapshotStore store;

  setUp(() async {
    await Hive.close();
    directory = await Directory.systemTemp.createTemp(
      'omnichat_recent_chats_readonly_',
    );
    Hive.init(directory.path);
    store = RecentChatsSnapshotStore(boxName: 'readonly_test');
  });

  tearDown(() async {
    await store.close();
    await Hive.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  testWidgets('readOnly returns frozen bytes without rebuilding the cache', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) {
            context = ctx;
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    // Hive opens boxes through real file IO; the widget-test fake async zone
    // would never complete those futures without runAsync.
    await tester.runAsync(() async {
      final now = DateTime.now();
      final conversations = <Conversation>[
        Conversation(
          id: 'current',
          title: 'Current',
          assistantId: 'a1',
          updatedAt: now,
        ),
        Conversation(
          id: 'other',
          title: 'Other talk',
          assistantId: 'a1',
          summary: 'We settled on the queue design.',
          updatedAt: now.subtract(const Duration(minutes: 5)),
        ),
      ];
      final service = _FakeChatService(conversations);
      final builder = MessageBuilderService(
        chatService: service,
        contextProvider: context,
        recentChatsStore: store,
      );
      const assistant = Assistant(
        id: 'a1',
        name: 'Assistant',
        enableRecentChatsReference: true,
      );

      final first = await builder.renderRecentChatsSnapshot(
        assistant,
        currentConversationId: 'current',
        supportsTools: true,
      );
      expect(first, isNotNull);
      expect(first, contains('Other talk'));
      final frozen = await store.loadSnapshot('current');
      expect(frozen, isNotNull);

      // A new conversation appears, but the frozen snapshot must not move
      // during manual compression.
      conversations.add(
        Conversation(
          id: 'newer',
          title: 'Newer talk',
          assistantId: 'a1',
          updatedAt: now.add(const Duration(minutes: 1)),
        ),
      );
      final reused = await builder.renderRecentChatsSnapshot(
        assistant,
        currentConversationId: 'current',
        supportsTools: true,
        readOnly: true,
      );
      expect(reused, first);
      final stillFrozen = await store.loadSnapshot('current');
      expect(stillFrozen!.sourceHash, frozen!.sourceHash);
      expect(stillFrozen.builtAt, frozen.builtAt);

      // A tool-support change is what forces a rebuild; read-only then refuses
      // the incompatible cache instead of injecting the wrong hint.
      final rebuilt = await builder.renderRecentChatsSnapshot(
        assistant,
        currentConversationId: 'current',
        supportsTools: false,
      );
      expect(rebuilt, isNot(first));
      expect(rebuilt, contains(RecentChatsPrompts.noToolsHint));
      final incompatible = await builder.renderRecentChatsSnapshot(
        assistant,
        currentConversationId: 'current',
        supportsTools: true,
        readOnly: true,
      );
      expect(incompatible, isNull);
    });
  });
}
