import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:OmniChat/core/services/chat/recent_chats_snapshot.dart';
import 'package:OmniChat/core/services/chat/recent_chats_snapshot_store.dart';

RecentChatsSnapshot _snapshot(String id, {String? assistantId = 'a1'}) =>
    RecentChatsSnapshot(
      conversationId: id,
      rendered: '<recent_chats>$id</recent_chats>',
      sourceHash: 'hash-$id',
      builtAt: DateTime(2026, 12, 1),
      assistantId: assistantId,
      supportsTools: true,
      entryCount: 1,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  var boxSeq = 0;

  setUpAll(() {
    tempDir = Directory.systemTemp.createTempSync('omnichat_recent_chats_');
    Hive.init(tempDir.path);
  });

  tearDownAll(() async {
    await Hive.close();
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  RecentChatsSnapshotStore newStore() =>
      RecentChatsSnapshotStore(boxName: 'recent_chats_test_${boxSeq++}');

  test('round-trips snapshots and anchors', () async {
    final store = newStore();
    await store.saveSnapshot(_snapshot('c1'));
    await store.saveAnchor(
      RecentChatsDigestAnchor(
        conversationId: 'c1',
        lastCoveredGroupId: 'g9',
        lastCoveredVersion: 1,
        contentHash: 'abc',
        digestAt: DateTime(2026, 12, 2),
        manualEditedAt: DateTime(2026, 12, 3),
      ),
    );

    final snapshot = await store.loadSnapshot('c1');
    expect(snapshot?.rendered, contains('c1'));
    expect(snapshot?.supportsTools, isTrue);

    final anchor = await store.loadAnchor('c1');
    expect(anchor?.lastCoveredGroupId, 'g9');
    expect(anchor?.lastCoveredVersion, 1);
    expect(anchor?.manualEditedAt, DateTime(2026, 12, 3));
    await store.close();
  });

  test('deleteConversation removes both records', () async {
    final store = newStore();
    await store.saveSnapshot(_snapshot('c1'));
    await store.saveSnapshot(_snapshot('c2'));
    await store.saveAnchor(RecentChatsDigestAnchor(conversationId: 'c1'));

    await store.deleteConversation('c1');
    expect(await store.loadSnapshot('c1'), isNull);
    expect(await store.loadAnchor('c1'), isNull);
    expect(await store.loadSnapshot('c2'), isNotNull);
    await store.close();
  });

  test('assistant purge only touches that assistant snapshots', () async {
    final store = newStore();
    await store.saveSnapshot(_snapshot('a', assistantId: 'a1'));
    await store.saveSnapshot(_snapshot('b', assistantId: 'a1'));
    await store.saveSnapshot(_snapshot('c', assistantId: 'a2'));
    await store.saveAnchor(RecentChatsDigestAnchor(conversationId: 'a'));

    final removed = await store.deleteSnapshotsForAssistant('a1');
    expect(removed, 2);
    expect(await store.loadSnapshot('a'), isNull);
    expect(await store.loadSnapshot('b'), isNull);
    expect(await store.loadSnapshot('c'), isNotNull);
    // Anchors survive: they describe digest coverage, not the directory.
    expect(await store.loadAnchor('a'), isNotNull);
    await store.close();
  });

  test('clearAll wipes the box (reset / backup restore)', () async {
    final store = newStore();
    await store.saveSnapshot(_snapshot('c1'));
    await store.saveAnchor(RecentChatsDigestAnchor(conversationId: 'c1'));

    await store.clearAll();
    expect(await store.loadSnapshot('c1'), isNull);
    expect(await store.loadAnchor('c1'), isNull);
    await store.close();
  });

  test('discards corrupt rows instead of crashing', () async {
    final store = newStore();
    final box = await Hive.openBox<dynamic>(store.boxName);
    await box.put('snap:bad', 'not json');
    await box.put('anchor:bad', '{');
    await box.close();

    expect(await store.loadSnapshot('bad'), isNull);
    expect(await store.loadAnchor('bad'), isNull);
    await store.close();
  });
}
