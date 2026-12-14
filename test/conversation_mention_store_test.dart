import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:OmniChat/core/services/chat/conversation_mention_store.dart';
import 'package:OmniChat/core/services/chat/conversation_mentions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  var boxSeq = 0;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('omnichat_conv_mentions_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  ConversationMentionStore newStore() => ConversationMentionStore(
    boxName: 'conversation_mentions_test_${boxSeq++}',
  );

  test('round-trips id and label per message', () async {
    final store = newStore();
    await store.save('m1', const <FrozenConversationMention>[
      FrozenConversationMention(id: 'c1', label: 'Deploy script'),
      FrozenConversationMention(id: 'c2', label: '修正 login'),
    ]);

    final loaded = await store.load('m1');
    expect(loaded.map((r) => r.id), <String>['c1', 'c2']);
    expect(loaded.first.label, 'Deploy script');

    final many = await store.loadMany(<String>['m1', 'missing']);
    expect(many.keys, <String>['m1']);
    expect(many['m1'], hasLength(2));
  });

  test('missing and corrupt entries yield an empty list', () async {
    final store = newStore();
    expect(await store.load('nope'), isEmpty);

    // A hand-written bad record must be discarded, not thrown.
    final box = await Hive.openBox<dynamic>(store.boxName);
    await box.put('ref:bad', '{not json');
    await box.put('ref:shape', '{"id":"c1"}');
    expect(await store.load('bad'), isEmpty);
    expect(await store.load('shape'), isEmpty);
    expect(box.get('ref:bad'), isNull);
  });

  test('deletes one message and a batch', () async {
    final store = newStore();
    await store.save('a', const <FrozenConversationMention>[
      FrozenConversationMention(id: 'c1', label: 'One'),
    ]);
    await store.save('b', const <FrozenConversationMention>[
      FrozenConversationMention(id: 'c2', label: 'Two'),
    ]);

    await store.deleteForMessage('a');
    expect(await store.load('a'), isEmpty);
    expect(await store.load('b'), hasLength(1));

    await store.deleteForMessages(<String>['b', '']);
    expect(await store.load('b'), isEmpty);
  });

  test('clearAll empties the box', () async {
    final store = newStore();
    await store.save('a', const <FrozenConversationMention>[
      FrozenConversationMention(id: 'c1', label: 'One'),
    ]);
    await store.clearAll();
    expect(await store.load('a'), isEmpty);
  });
}
