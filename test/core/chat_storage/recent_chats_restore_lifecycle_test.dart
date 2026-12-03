// Transactional SQLite restore is an atomic database replacement; it does not
// run the Hive reset path (`_afterClearRows`). Both recent-chats sidecars are
// keyed by conversation id, so a restored conversation that reuses an id from
// this installation would otherwise inherit the old frozen directory and
// digest anchor. This test pins the restore-time purge (evaluation C′ §5.1).

import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/recent_chats_snapshot.dart';
import 'package:OmniChat/core/services/chat/recent_chats_snapshot_store.dart';
import 'package:OmniChat/core/services/chat/storage/chat_backup_restorer.dart';
import 'package:OmniChat/core/services/chat/storage/database_family_publisher.dart';
import 'package:OmniChat/core/services/chat/storage/file_restore_stager.dart';
import 'package:OmniChat/core/services/chat/storage/settings_snapshot.dart';

Future<File> _writeArchive(
  Directory directory,
  List<Conversation> conversations,
  List<ChatMessage> messages,
) async {
  final archive = Archive();
  final chatsBytes = utf8.encode(
    jsonEncode(<String, dynamic>{
      'version': 3,
      'conversations': conversations.map((c) => c.toJson()).toList(),
      'messages': messages.map((m) => m.toJson()).toList(),
      'toolEvents': <String, dynamic>{},
      'geminiThoughtSigs': <String, dynamic>{},
      'workspaceBindings': <String, dynamic>{},
      'fileRecords': <String, dynamic>{},
    }),
  );
  archive.addFile(ArchiveFile('chats.json', chatsBytes.length, chatsBytes));
  final bytes = ZipEncoder().encode(archive);
  final file = File('${directory.path}/restore_input.zip');
  await file.writeAsBytes(bytes);
  return file;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() async {
    ChatBackupRestorer.debugFailAfterConversations = 0;
    FileRestoreStager.debugFailOnFileCopy = false;
    SettingsSnapshot.debugFailOnApply = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Hive.close();
    directory = await Directory.systemTemp.createTemp(
      'omnichat_recent_chats_restore_',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          if (call.method == 'getApplicationSupportDirectory' ||
              call.method == 'getApplicationDocumentsDirectory') {
            return directory.path;
          }
          return null;
        });
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(ChatMessageAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(ConversationAdapter());
    }
    Hive.init(directory.path);
  });

  tearDown(() async {
    ChatBackupRestorer.debugFailAfterConversations = 0;
    ChatBackupRestorer.debugAfterPublishFailure = null;
    DatabaseFamilyPublisher.debugFailOnPublish = false;
    DatabaseFamilyPublisher.debugForceFailClosedRecovery = false;
    FileRestoreStager.debugFailOnFileCopy = false;
    SettingsSnapshot.debugFailOnApply = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    await Hive.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test('manual edit writes the new hash and notifies listeners', () async {
    final service = ChatService();
    addTearDown(service.close);
    await service.init();
    await service.restoreConversation(
      Conversation(id: 'c1', title: 'Summary test'),
      <ChatMessage>[
        ChatMessage(
          id: 'm1',
          role: 'user',
          content: 'hello',
          conversationId: 'c1',
        ),
      ],
    );

    var notifications = 0;
    service.addListener(() => notifications += 1);

    // The settings page suppresses the summary notification, then writes the
    // anchor. Exactly one notification must reach listeners, and it must see
    // both the new summary text and the new anchor.
    await service.updateConversationSummary(
      'c1',
      'NEW DIGEST',
      1,
      notify: false,
    );
    expect(notifications, 0);
    await service.markConversationSummaryEdited('c1');

    final anchor = await RecentChatsSnapshotStore.instance.loadAnchor('c1');
    expect(anchor, isNotNull);
    expect(
      anchor!.contentHash,
      sha256.convert(utf8.encode('NEW DIGEST')).toString(),
    );
    expect(anchor.manualEditedAt, isNotNull);
    expect(anchor.lastCoveredGroupId, 'm1');
    expect(notifications, 1);

    // Saving the same text and count still rewrites `digestAt`. The revision
    // token is what lets the settings badge notice this case.
    final revision = service.recentChatsAnchorRevision;
    await service.updateConversationSummary(
      'c1',
      'NEW DIGEST',
      1,
      notify: false,
    );
    expect(notifications, 1);
    await service.markConversationSummaryEdited('c1');
    expect(notifications, 2);
    expect(service.recentChatsAnchorRevision, greaterThan(revision));
  });

  test('backup restore clears every recent-chats sidecar', () async {
    final service = ChatService();
    addTearDown(service.close);
    await service.init();
    await service.restoreConversation(
      Conversation(id: 'keep', title: 'Keep me'),
      <ChatMessage>[
        ChatMessage(
          id: 'keep-message',
          role: 'user',
          content: 'existing content',
          conversationId: 'keep',
        ),
      ],
    );

    final store = RecentChatsSnapshotStore.instance;
    await store.saveSnapshot(
      RecentChatsSnapshot(
        conversationId: 'keep',
        rendered: '<recent_chats>old installation</recent_chats>',
        sourceHash: 'hash',
        builtAt: DateTime.now(),
        assistantId: 'assistant',
        supportsTools: true,
        entryCount: 1,
      ),
    );
    await store.saveAnchor(
      RecentChatsDigestAnchor(
        conversationId: 'keep',
        lastCoveredGroupId: 'keep-message',
        digestAt: DateTime.now(),
      ),
    );
    expect(await store.loadSnapshot('keep'), isNotNull);
    expect(await store.loadAnchor('keep'), isNotNull);

    final archive = await _writeArchive(
      directory,
      <Conversation>[Conversation(id: 'keep', title: 'Restored')],
      <ChatMessage>[
        ChatMessage(
          id: 'restored-message',
          role: 'user',
          content: 'restored content',
          conversationId: 'keep',
        ),
      ],
    );
    final result = await service.restoreChatBackup(archive);

    expect(result.restoredConversations, 1);
    expect(await store.loadSnapshot('keep'), isNull);
    expect(await store.loadAnchor('keep'), isNull);
  });
}
