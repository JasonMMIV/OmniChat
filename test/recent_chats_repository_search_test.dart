import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/services/chat/storage/app_database.dart';
import 'package:OmniChat/core/services/chat/storage/chat_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ChatRepository repo;

  setUp(() {
    db = AppDatabase.inMemory();
    repo = ChatRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<Conversation> conversation(String title) async {
    final convo = Conversation(
      title: title,
      createdAt: DateTime(2026, 1, 1),
      updatedAt: DateTime(2026, 1, 2),
    );
    await repo.upsertConversation(convo);
    return convo;
  }

  Future<ChatMessage> message(
    String conversationId,
    String content, {
    int minute = 0,
  }) => repo.appendMessage(
    ChatMessage(
      role: 'user',
      content: content,
      conversationId: conversationId,
      timestamp: DateTime(2026, 1, 1, 12, minute),
    ),
  );

  test('matches content literally (no LIKE wildcards)', () async {
    final a = await conversation('a');
    await message(a.id, 'progress is 100% done');
    await message(a.id, 'progress is 100x done');
    await message(a.id, 'under_score variable');
    await message(a.id, 'underXscore variable');

    final percent = await repo.searchMessagesForReference(
      conversationIds: <String>[a.id],
      query: '100%',
      limit: 20,
    );
    expect(percent.map((m) => m.content), <String>['progress is 100% done']);

    final underscore = await repo.searchMessagesForReference(
      conversationIds: <String>[a.id],
      query: 'under_',
      limit: 20,
    );
    expect(underscore.map((m) => m.content), <String>['under_score variable']);
  });

  test('never crosses the conversation scope', () async {
    final a = await conversation('a');
    final b = await conversation('b');
    await message(a.id, 'shared keyword alpha');
    await message(b.id, 'shared keyword beta');

    final hits = await repo.searchMessagesForReference(
      conversationIds: <String>[a.id],
      query: 'shared keyword',
      limit: 20,
    );
    expect(hits.map((m) => m.conversationId), <String>[a.id]);
  });

  test('orders newest first and honours the limit', () async {
    final a = await conversation('a');
    await message(a.id, 'topic one', minute: 1);
    await message(a.id, 'topic three', minute: 3);
    await message(a.id, 'topic two', minute: 2);

    final hits = await repo.searchMessagesForReference(
      conversationIds: <String>[a.id],
      query: 'topic',
      limit: 2,
    );
    expect(hits.map((m) => m.content), <String>['topic three', 'topic two']);
  });

  test('reference read matches the normal message read', () async {
    final a = await conversation('a');
    await message(a.id, 'hello');
    await message(a.id, 'world');

    final normal = await repo.getMessages(a.id);
    final reference = await repo.readMessagesForReference(a.id);
    expect(reference.map((m) => m.id), normal.map((m) => m.id));
    expect(reference.map((m) => m.content), <String>['hello', 'world']);
  });
}
