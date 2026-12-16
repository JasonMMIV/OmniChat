import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:OmniChat/core/models/backup.dart';
import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/models/conversation.dart';
import 'package:OmniChat/core/models/file_record.dart';
import 'package:OmniChat/core/models/message_usage.dart';
import 'package:OmniChat/core/models/workspace_config.dart';
import 'package:OmniChat/core/providers/backup_provider.dart';
import 'package:OmniChat/core/services/backup/backup_encryption.dart';
import 'package:OmniChat/core/services/backup/backup_preflight.dart';
import 'package:OmniChat/core/services/backup/data_sync.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/storage/chat_backup_restorer.dart';
import 'package:OmniChat/core/services/chat/storage/hive_chat_storage.dart';
import 'package:OmniChat/core/services/chat/storage/sqlite_chat_storage.dart';

/// Temp files/directories that a restore must not leave behind: downloaded
/// cloud archives (`backup_restore_*`) and legacy merge extraction dirs
/// (`restore_*`). Fixture files like `restore.zip` do not match either prefix.
List<FileSystemEntity> _restoreTempLeftovers(Directory tempDir) {
  return tempDir.listSync().where((entity) {
    final name = p.basename(entity.path);
    return name.startsWith('backup_restore_') || name.startsWith('restore_');
  }).toList();
}

Future<File> _writeRestoreZip(
  Directory directory, {
  String? uploadName,
  String? uploadContent,
  bool emptyUploadDirectory = false,
  MessageUsage? usage,
  String role = 'user',
  Map<String, dynamic>? settings,
  String? settingsPassword,
  String? rawSettingsEntryName,
  List<int>? rawSettingsBytes,
}) async {
  final conversation = Conversation(
    id: 'restore-chat',
    title: 'Restored chat',
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 2),
  );
  final message = ChatMessage(
    id: 'restore-message',
    role: role,
    content: 'hello from backup',
    conversationId: conversation.id,
    timestamp: DateTime.utc(2026, 1, 1),
    usageMetaJson: usage == null ? null : jsonEncode(usage.toJson()),
  );
  final chats = <String, dynamic>{
    'version': 3,
    'conversations': <dynamic>[conversation.toJson()],
    'messages': <dynamic>[message.toJson()],
    'toolEvents': <String, dynamic>{},
    'geminiThoughtSigs': <String, dynamic>{},
    'fileRecords': <String, dynamic>{},
    'workspaces': <String, dynamic>{},
    'workspaceBindings': <String, dynamic>{},
  };
  final chatsBytes = utf8.encode(jsonEncode(chats));
  final archive = Archive()
    ..addFile(ArchiveFile('chats.json', chatsBytes.length, chatsBytes));
  if (settings != null) {
    final settingsJson = jsonEncode(settings);
    final encrypt = settingsPassword != null && settingsPassword.isNotEmpty;
    final settingsBytes = encrypt
        ? BackupCipher.encryptSettings(settingsJson, settingsPassword)
        : utf8.encode(settingsJson);
    final entryName = encrypt
        ? BackupCipher.encryptedSettingsEntry
        : BackupCipher.plainSettingsEntry;
    archive.addFile(
      ArchiveFile(entryName, settingsBytes.length, settingsBytes),
    );
  }
  if (rawSettingsEntryName != null && rawSettingsBytes != null) {
    archive.addFile(
      ArchiveFile(
        rawSettingsEntryName,
        rawSettingsBytes.length,
        rawSettingsBytes,
      ),
    );
  }
  if (uploadName != null && uploadContent != null) {
    final uploadBytes = utf8.encode(uploadContent);
    archive.addFile(
      ArchiveFile('upload/$uploadName', uploadBytes.length, uploadBytes),
    );
  } else if (emptyUploadDirectory) {
    archive.addFile(ArchiveFile('upload/', 0, <int>[])..isFile = false);
  }
  final backup = File(p.join(directory.path, 'restore.zip'));
  await backup.writeAsBytes(ZipEncoder().encode(archive));
  return backup;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory appDir;
  late Directory tempDir;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() async {
    await Hive.close();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    appDir = await Directory.systemTemp.createTemp('omnichat_data_sync_app_');
    tempDir = await Directory.systemTemp.createTemp('omnichat_data_sync_tmp_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
          switch (call.method) {
            case 'getTemporaryDirectory':
              return tempDir.path;
            case 'getApplicationSupportDirectory':
            case 'getApplicationDocumentsDirectory':
              return appDir.path;
          }
          return null;
        });
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(ChatMessageAdapter());
    }
    if (!Hive.isAdapterRegistered(1)) {
      Hive.registerAdapter(ConversationAdapter());
    }
    Hive.init(appDir.path);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    await Hive.close();
    for (final dir in <Directory>[appDir, tempDir]) {
      if (await dir.exists()) await dir.delete(recursive: true);
    }
  });

  test('prepareBackupFile streams the v3 chats shape into the zip', () async {
    final conversations = await Hive.openBox<Conversation>(
      'conversations',
      path: appDir.path,
    );
    final messages = await Hive.openBox<ChatMessage>(
      'messages',
      path: appDir.path,
    );
    final toolEvents = await Hive.openBox('tool_events_v1', path: appDir.path);
    final fileRecords = await Hive.openBox(
      'message_file_records_v1',
      path: appDir.path,
    );
    final workspaceBindings = await Hive.openBox(
      'conversation_workspace_bindings_v2',
      path: appDir.path,
    );

    final conversation = Conversation(
      id: 'chat-1',
      title: 'Streamed backup',
      messageIds: const ['u', 'a'],
    );
    final user = ChatMessage(
      id: 'u',
      role: 'user',
      content: 'hello',
      conversationId: 'chat-1',
    );
    final assistant = ChatMessage(
      id: 'a',
      role: 'assistant',
      content: 'world',
      conversationId: 'chat-1',
      reasoningText: 'think',
      usageMetaJson: jsonEncode(
        const MessageUsage(costUsd: 0.0041, billingSource: 'balance').toJson(),
      ),
    );
    await conversations.put(conversation.id, conversation);
    await messages.putAll(<String, ChatMessage>{
      user.id: user,
      assistant.id: assistant,
    });
    await toolEvents.put('a', <dynamic>[
      <String, dynamic>{
        'id': 'call-1',
        'name': 'file_read',
        'arguments': <String, dynamic>{'path': 'a.txt'},
        'content': 'body',
      },
    ]);
    await fileRecords.put('a', <dynamic>[
      FileRecord(
        path: '/tmp/a.txt',
        fileName: 'a.txt',
        sizeBytes: 4,
        createdAt: DateTime.utc(2026, 1, 1),
      ).toJson(),
    ]);
    await workspaceBindings.put(
      'chat-1',
      WorkspaceConfig.custom('/tmp/workspace').toJson(),
    );
    await Hive.close();

    final service = ChatService(storage: HiveChatStorage(directory: appDir));
    addTearDown(service.close);
    await service.init();
    await service.setGeminiThoughtSignature('a', 'thought-signature');

    final sync = DataSync(chatService: service);
    final zipFile = await sync.prepareBackupFile(
      const WebDavConfig(includeChats: true, includeFiles: false),
    );

    final archive = ZipDecoder().decodeBytes(await zipFile.readAsBytes());
    final names = archive.files.map((f) => f.name).toSet();
    expect(names, contains('settings.json'));
    expect(names, contains('chats.json'));

    final chats = jsonDecode(
      utf8.decode(archive.find('chats.json')!.content),
    ) as Map<String, dynamic>;
    expect(chats['version'], 3);
    expect((chats['conversations'] as List).single['id'], 'chat-1');
    expect((chats['messages'] as List), hasLength(2));
    final exportedAssistant = (chats['messages'] as List).firstWhere(
      (message) => (message as Map)['id'] == 'a',
    ) as Map;
    expect(exportedAssistant['usageMeta']['costUsd'], 0.0041);
    expect(exportedAssistant['usageMeta']['billingSource'], 'balance');
    expect((chats['toolEvents'] as Map)['a'], hasLength(1));
    expect((chats['geminiThoughtSigs'] as Map)['a'], 'thought-signature');
    expect((chats['workspaces'] as Map)['chat-1'], '/tmp/workspace');
    expect((chats['workspaceBindings'] as Map)['chat-1']['mode'], 'custom');
    expect((chats['fileRecords'] as Map)['a'], hasLength(1));

    // The streamed chats temp file must not outlive the archive build.
    final leftovers = tempDir.listSync().whereType<File>().where(
      (f) => p.basename(f.path).startsWith('omnichat_chats_'),
    );
    expect(leftovers, isEmpty);
  });

  test('WebDAV backup streams a complete zip with Content-Length', () async {
    // flutter_test installs a mock HttpClient that answers every request with
    // 400. This test needs a real loopback server, so remove the override for
    // its duration and restore it afterwards.
    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousOverrides);

    final service = ChatService(storage: HiveChatStorage(directory: appDir));
    addTearDown(service.close);
    await service.init();

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var putBody = <int>[];
    var putContentLength = -1;
    server.listen((request) async {
      if (request.method == 'PROPFIND') {
        request.response.statusCode = 207;
        await request.response.close();
        return;
      }
      if (request.method == 'PUT') {
        putContentLength = request.contentLength;
        putBody = await request.fold<List<int>>(<int>[], (all, chunk) {
          all.addAll(chunk);
          return all;
        });
        request.response.statusCode = 201;
        await request.response.close();
        return;
      }
      request.response.statusCode = 405;
      await request.response.close();
    });

    final sync = DataSync(chatService: service);
    await sync.backupToWebDav(
      WebDavConfig(
        url: 'http://${server.address.address}:${server.port}',
        includeChats: false,
        includeFiles: false,
      ),
    );

    expect(putContentLength, putBody.length);
    final archive = ZipDecoder().decodeBytes(putBody);
    expect(archive.files.map((f) => f.name), contains('settings.json'));
  });

  test('includeChats false omits chats.json', () async {
    final service = ChatService(storage: HiveChatStorage(directory: appDir));
    addTearDown(service.close);
    await service.init();

    final sync = DataSync(chatService: service);
    final zipFile = await sync.prepareBackupFile(
      const WebDavConfig(includeChats: false, includeFiles: false),
    );
    final archive = ZipDecoder().decodeBytes(await zipFile.readAsBytes());
    final names = archive.files.map((f) => f.name).toSet();
    expect(names, contains('settings.json'));
    expect(names, isNot(contains('chats.json')));
  });

  test('restore with includeFiles false preserves local uploads', () async {
    final uploadDir = Directory(p.join(appDir.path, 'upload'));
    await uploadDir.create(recursive: true);
    final localUpload = File(p.join(uploadDir.path, 'keep.txt'));
    await localUpload.writeAsString('local-only');

    final backup = await _writeRestoreZip(tempDir);

    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    final result = await DataSync(chatService: service).restoreFromLocalFile(
      backup,
      const WebDavConfig(includeFiles: false),
      mode: RestoreMode.overwrite,
      restoreSettings: false,
    );

    expect(result, isNotNull);
    expect(result.settingsApplied, isTrue);
    expect(await localUpload.exists(), isTrue);
    expect(await localUpload.readAsString(), 'local-only');
    expect(service.getAllConversations().single.id, 'restore-chat');
    expect(
      service.getMessages('restore-chat').single.content,
      'hello from backup',
    );
  });

  test('restore preserves OpenCode usage metadata', () async {
    const usage = MessageUsage(
      costUsd: 0.0041,
      listCostUsd: 0.005,
      billingSource: 'balance',
      inputTokens: 13,
      outputTokens: 10,
    );
    final backup = await _writeRestoreZip(
      tempDir,
      usage: usage,
      role: 'assistant',
    );
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    await DataSync(chatService: service).restoreFromLocalFile(
      backup,
      const WebDavConfig(includeFiles: false),
      mode: RestoreMode.overwrite,
      restoreSettings: false,
    );

    final restored = service.getMessages('restore-chat').single;
    expect(restored.usageMeta?.costUsd, 0.0041);
    expect(restored.usageMeta?.billingSource, 'balance');
  });

  test('restore with files replaces uploads from the archive', () async {
    final uploadDir = Directory(p.join(appDir.path, 'upload'));
    await uploadDir.create(recursive: true);
    final staleUpload = File(p.join(uploadDir.path, 'stale.txt'));
    await staleUpload.writeAsString('delete me');

    final backup = await _writeRestoreZip(
      tempDir,
      uploadName: 'from-backup.txt',
      uploadContent: 'restored upload',
    );
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    await DataSync(chatService: service).restoreFromLocalFile(
      backup,
      const WebDavConfig(includeFiles: true),
      mode: RestoreMode.overwrite,
      restoreSettings: false,
    );

    expect(await staleUpload.exists(), isFalse);
    expect(
      await File(p.join(uploadDir.path, 'from-backup.txt')).readAsString(),
      'restored upload',
    );
  });

  test(
    'restore with files but no upload directory preserves uploads',
    () async {
      final uploadDir = Directory(p.join(appDir.path, 'upload'));
      await uploadDir.create(recursive: true);
      final localUpload = File(p.join(uploadDir.path, 'keep.txt'));
      await localUpload.writeAsString('keep me');

      final backup = await _writeRestoreZip(tempDir);
      final storage = SqliteChatStorage(
        directory: appDir,
        appVersion: 'test',
        background: false,
      );
      final service = ChatService(storage: storage);
      addTearDown(service.close);
      await service.init();

      await DataSync(chatService: service).restoreFromLocalFile(
        backup,
        const WebDavConfig(includeFiles: true),
        mode: RestoreMode.overwrite,
        restoreSettings: false,
      );

      expect(await localUpload.exists(), isTrue);
      expect(await localUpload.readAsString(), 'keep me');
    },
  );

  test(
    'restore with files but only an empty upload directory preserves uploads',
    () async {
      final uploadDir = Directory(p.join(appDir.path, 'upload'));
      await uploadDir.create(recursive: true);
      final localUpload = File(p.join(uploadDir.path, 'keep.txt'));
      await localUpload.writeAsString('keep me too');

      final backup = await _writeRestoreZip(
        tempDir,
        emptyUploadDirectory: true,
      );
      final storage = SqliteChatStorage(
        directory: appDir,
        appVersion: 'test',
        background: false,
      );
      final service = ChatService(storage: storage);
      addTearDown(service.close);
      await service.init();

      await DataSync(chatService: service).restoreFromLocalFile(
        backup,
        const WebDavConfig(includeFiles: true),
        mode: RestoreMode.overwrite,
        restoreSettings: false,
      );

      expect(await localUpload.exists(), isTrue);
      expect(await localUpload.readAsString(), 'keep me too');
    },
  );

  test('prepareBackupFile fails with a structured list when a referenced '
      'upload file is missing', () async {
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    final missingPath = p.join(appDir.path, 'upload', 'ghost.png');
    await service.restoreConversation(
      Conversation(id: 'chat-refs', title: 'Refs'),
      <ChatMessage>[
        ChatMessage(
          id: 'ref-message',
          role: 'user',
          content: 'look [image:$missingPath]',
          conversationId: 'chat-refs',
        ),
      ],
    );

    final sync = DataSync(chatService: service);
    await expectLater(
      sync.prepareBackupFile(
        const WebDavConfig(includeChats: true, includeFiles: true),
      ),
      throwsA(
        isA<BackupPreflightException>().having(
          (error) => error.toString(),
          'message',
          contains(missingPath),
        ),
      ),
    );

    // The failed backup must not leave a partial zip behind.
    final leftovers = tempDir.listSync().whereType<File>().where(
      (f) => p.basename(f.path).startsWith('omnichat_backup_'),
    );
    expect(leftovers, isEmpty);
  });

  test('prepareBackupFile succeeds when referenced uploads exist and outside '
      'references do not fail', () async {
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    final uploadDir = Directory(p.join(appDir.path, 'upload'));
    await uploadDir.create(recursive: true);
    final attached = File(p.join(uploadDir.path, 'present.png'));
    await attached.writeAsString('png-bytes');
    final outsidePath = p.join(p.dirname(appDir.path), 'outside.png');

    await service.restoreConversation(
      Conversation(id: 'chat-refs', title: 'Refs'),
      <ChatMessage>[
        ChatMessage(
          id: 'ref-message',
          role: 'user',
          content: 'a [image:${attached.path}] b ![x]($outsidePath)',
          conversationId: 'chat-refs',
        ),
      ],
    );

    final sync = DataSync(chatService: service);
    final zipFile = await sync.prepareBackupFile(
      const WebDavConfig(includeChats: true, includeFiles: true),
    );

    final archive = ZipDecoder().decodeBytes(await zipFile.readAsBytes());
    expect(archive.files.map((f) => f.name), contains('upload/present.png'));
  });

  test('prepareBackupFile encrypts settings when a password is set', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'provider_configs_v1': '{"openai":{"apiKey":"sk-secret"}}',
    });
    final service = ChatService(storage: HiveChatStorage(directory: appDir));
    addTearDown(service.close);
    await service.init();

    final zipFile = await DataSync(chatService: service).prepareBackupFile(
      const WebDavConfig(includeChats: false, includeFiles: false),
      password: 'correct horse battery',
    );
    final archive = ZipDecoder().decodeBytes(await zipFile.readAsBytes());
    final names = archive.files.map((f) => f.name).toSet();
    expect(names, contains(BackupCipher.encryptedSettingsEntry));
    expect(names, isNot(contains(BackupCipher.plainSettingsEntry)));

    final envelope = archive.find(BackupCipher.encryptedSettingsEntry)!;
    final settings = jsonDecode(
      BackupCipher.decryptSettings(envelope.content, 'correct horse battery'),
    ) as Map<String, dynamic>;
    expect(settings['provider_configs_v1'], contains('sk-secret'));
  });

  test('unencrypted exports keep the plaintext settings entry', () async {
    final service = ChatService(storage: HiveChatStorage(directory: appDir));
    addTearDown(service.close);
    await service.init();

    final zipFile = await DataSync(chatService: service).prepareBackupFile(
      const WebDavConfig(includeChats: false, includeFiles: false),
    );
    final archive = ZipDecoder().decodeBytes(await zipFile.readAsBytes());
    final names = archive.files.map((f) => f.name).toSet();
    expect(names, contains(BackupCipher.plainSettingsEntry));
    expect(names, isNot(contains(BackupCipher.encryptedSettingsEntry)));
  });

  test('restore requires the password for encrypted settings', () async {
    final backup = await _writeRestoreZip(
      tempDir,
      settings: <String, dynamic>{
        'provider_configs_v1': '{"openai":{"apiKey":"sk-restored"}}',
      },
      settingsPassword: 'restore-pass-1',
    );
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();
    final sync = DataSync(chatService: service);

    await expectLater(
      sync.restoreFromLocalFile(
        backup,
        const WebDavConfig(includeFiles: false),
        mode: RestoreMode.overwrite,
      ),
      throwsA(isA<BackupPasswordRequiredException>()),
    );
    await expectLater(
      sync.restoreFromLocalFile(
        backup,
        const WebDavConfig(includeFiles: false),
        mode: RestoreMode.overwrite,
        backupPassword: 'wrong-password',
      ),
      throwsA(isA<BackupWrongPasswordException>()),
    );
    // A failed decryption must not stage or commit any chat data.
    expect(service.getAllConversations(), isEmpty);

    final result = await sync.restoreFromLocalFile(
      backup,
      const WebDavConfig(includeFiles: false),
      mode: RestoreMode.overwrite,
      backupPassword: 'restore-pass-1',
    );
    expect(result, isNotNull);
    expect(result.settingsApplied, isTrue);
    expect(service.getAllConversations().single.id, 'restore-chat');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('provider_configs_v1'), contains('sk-restored'));
  });

  test('legacy plaintext settings still restore', () async {
    final backup = await _writeRestoreZip(
      tempDir,
      settings: <String, dynamic>{
        'provider_configs_v1': '{"openai":{"apiKey":"sk-legacy"}}',
      },
    );
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    final result = await DataSync(chatService: service).restoreFromLocalFile(
      backup,
      const WebDavConfig(includeFiles: false),
      mode: RestoreMode.overwrite,
    );
    expect(result, isNotNull);
    expect(result.settingsApplied, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('provider_configs_v1'), contains('sk-legacy'));
  });

  test('BackupProvider rethrows the password-required error', () async {
    final backup = await _writeRestoreZip(
      tempDir,
      settings: <String, dynamic>{
        'provider_configs_v1': '{"openai":{"apiKey":"sk-restored"}}',
      },
      settingsPassword: 'restore-pass-1',
    );
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    final provider = BackupProvider(chatService: service);
    await expectLater(
      provider.restoreFromLocalFile(backup),
      throwsA(isA<BackupPasswordRequiredException>()),
    );
  });

  test(
    'an envelope under the plaintext settings name still needs the password',
    () async {
      final settingsJson = jsonEncode(<String, dynamic>{
        'provider_configs_v1': '{"openai":{"apiKey":"sk-mislabeled"}}',
      });
      final envelope = BackupCipher.encryptSettings(
        settingsJson,
        'mislabeled-pass',
      );
      final backup = await _writeRestoreZip(
        tempDir,
        rawSettingsEntryName: BackupCipher.plainSettingsEntry,
        rawSettingsBytes: envelope,
      );
      final storage = SqliteChatStorage(
        directory: appDir,
        appVersion: 'test',
        background: false,
      );
      final service = ChatService(storage: storage);
      addTearDown(service.close);
      await service.init();
      final sync = DataSync(chatService: service);

      await expectLater(
        sync.restoreFromLocalFile(
          backup,
          const WebDavConfig(includeFiles: false),
          mode: RestoreMode.overwrite,
        ),
        throwsA(isA<BackupPasswordRequiredException>()),
      );

      final result = await sync.restoreFromLocalFile(
        backup,
        const WebDavConfig(includeFiles: false),
        mode: RestoreMode.overwrite,
        backupPassword: 'mislabeled-pass',
      );
      expect(result, isNotNull);
      expect(result.settingsApplied, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('provider_configs_v1'), contains('sk-mislabeled'));
    },
  );

  test('chats-only restore ignores encrypted settings without a password', () async {
    // Seed a sentinel so "settings were not touched" is actually observable.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'provider_configs_v1': '{"openai":{"apiKey":"sk-existing"}}',
    });
    final backup = await _writeRestoreZip(
      tempDir,
      settings: <String, dynamic>{
        'provider_configs_v1': '{"openai":{"apiKey":"sk-secret"}}',
      },
      settingsPassword: 'restore-pass-1',
    );
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    // The storage-recovery flow restores chats only; it must not be blocked by
    // settings it is going to discard (and cannot decrypt after a crash).
    final result = await service.restoreChatBackup(backup);
    expect(result.restoredConversations, 1);
    expect(result.restoredMessages, 1);
    expect(result.settingsApplied, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('provider_configs_v1'), contains('sk-existing'));
    expect(
      prefs.getString('provider_configs_v1'),
      isNot(contains('sk-secret')),
    );
  });

  test('BackupProvider rethrows damaged encrypted settings', () async {
    final backup = await _writeRestoreZip(
      tempDir,
      rawSettingsEntryName: BackupCipher.encryptedSettingsEntry,
      rawSettingsBytes: utf8.encode('{"format":"not-an-envelope"}'),
    );
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    final provider = BackupProvider(chatService: service);
    await expectLater(
      provider.restoreFromLocalFile(backup, backupPassword: 'whatever'),
      throwsA(isA<BackupEncryptionFormatException>()),
    );
  });

  test('merge restore returns a non-null result, notifies onRestored and cleans temp', () async {
    final backup = await _writeRestoreZip(
      tempDir,
      settings: <String, dynamic>{
        'provider_configs_v1': '{"openai":{"apiKey":"sk-merged"}}',
      },
      uploadName: 'merged.txt',
      uploadContent: 'merged upload',
    );
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();

    final sync = DataSync(chatService: service);
    final result = await sync.restoreFromLocalFile(
      backup,
      const WebDavConfig(includeChats: true, includeFiles: true),
      mode: RestoreMode.merge,
    );
    expect(result.restoredConversations, 1);
    expect(result.restoredMessages, 1);
    expect(result.filesRestored, isTrue);
    expect(result.settingsApplied, isTrue);
    expect(service.getAllConversations().single.id, 'restore-chat');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('provider_configs_v1'), contains('sk-merged'));
    expect(
      await File(p.join(appDir.path, 'upload', 'merged.txt')).readAsString(),
      'merged upload',
    );
    expect(_restoreTempLeftovers(tempDir), isEmpty);

    var restoredEvents = 0;
    final provider = BackupProvider(
      chatService: service,
      initialConfig: const WebDavConfig(
        includeChats: true,
        includeFiles: false,
      ),
      onRestored: () async {
        restoredEvents++;
      },
    );
    final merged = await provider.restoreFromLocalFile(
      backup,
      mode: RestoreMode.merge,
    );
    expect(merged, isNotNull);
    expect(merged!.settingsApplied, isTrue);
    expect(restoredEvents, 1);
    expect(provider.message, isNull);
    expect(_restoreTempLeftovers(tempDir), isEmpty);
  });

  test('merge restore cleans temp files after password failures', () async {
    final backup = await _writeRestoreZip(
      tempDir,
      settings: <String, dynamic>{
        'provider_configs_v1': '{"openai":{"apiKey":"sk-enc"}}',
      },
      settingsPassword: 'merge-pass-1',
    );
    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();
    final sync = DataSync(chatService: service);
    const cfg = WebDavConfig(includeChats: true, includeFiles: false);

    await expectLater(
      sync.restoreFromLocalFile(backup, cfg, mode: RestoreMode.merge),
      throwsA(isA<BackupPasswordRequiredException>()),
    );
    await expectLater(
      sync.restoreFromLocalFile(
        backup,
        cfg,
        mode: RestoreMode.merge,
        backupPassword: 'wrong-password',
      ),
      throwsA(isA<BackupWrongPasswordException>()),
    );
    expect(_restoreTempLeftovers(tempDir), isEmpty);
    expect(service.getAllConversations(), isEmpty);
  });

  test(
    'merge restore rejects oversized settings entries before extraction',
    () async {
      final chatsBytes = utf8.encode(
        jsonEncode(<String, dynamic>{
          'version': 3,
          'conversations': <dynamic>[
            Conversation(id: 'chat-1', title: 'Big').toJson(),
          ],
          'messages': <dynamic>[],
          'toolEvents': <String, dynamic>{},
          'geminiThoughtSigs': <String, dynamic>{},
          'workspaces': <String, dynamic>{},
          'workspaceBindings': <String, dynamic>{},
          'fileRecords': <String, dynamic>{},
        }),
      );
      final bigPlain = utf8.encode(
        jsonEncode(<String, dynamic>{'padding': 'x' * 2048}),
      );
      final bigEnvelope = utf8.encode(
        jsonEncode(<String, dynamic>{
          'format': 'omnichat-backup-settings',
          'padding': 'x' * 2048,
        }),
      );
      final plainArchive = Archive()
        ..addFile(ArchiveFile('chats.json', chatsBytes.length, chatsBytes))
        ..addFile(
          ArchiveFile(
            BackupCipher.plainSettingsEntry,
            bigPlain.length,
            bigPlain,
          ),
        );
      final encryptedArchive = Archive()
        ..addFile(ArchiveFile('chats.json', chatsBytes.length, chatsBytes))
        ..addFile(
          ArchiveFile(
            BackupCipher.encryptedSettingsEntry,
            bigEnvelope.length,
            bigEnvelope,
          ),
        );
      final plainFile = File(p.join(tempDir.path, 'big_plain.zip'));
      await plainFile.writeAsBytes(ZipEncoder().encode(plainArchive));
      final encryptedFile = File(p.join(tempDir.path, 'big_enc.zip'));
      await encryptedFile.writeAsBytes(ZipEncoder().encode(encryptedArchive));

      final storage = SqliteChatStorage(
        directory: appDir,
        appVersion: 'test',
        background: false,
      );
      final service = ChatService(storage: storage);
      addTearDown(service.close);
      await service.init();
      final sync = DataSync(chatService: service);
      const cfg = WebDavConfig(includeChats: true, includeFiles: false);

      await expectLater(
        sync.restoreFromLocalFile(
          plainFile,
          cfg,
          mode: RestoreMode.merge,
          maxSettingsEntryBytes: 1024,
        ),
        throwsA(isA<ChatRestoreException>()),
      );
      await expectLater(
        sync.restoreFromLocalFile(
          encryptedFile,
          cfg,
          mode: RestoreMode.merge,
          maxSettingsEntryBytes: 1024,
        ),
        throwsA(isA<BackupEncryptionFormatException>()),
      );
      expect(_restoreTempLeftovers(tempDir), isEmpty);
      expect(service.getAllConversations(), isEmpty);
    },
  );

  test(
    'BackupProvider reports encryption status and cleans upload temp files',
    () async {
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = previousOverrides);

      final service = ChatService(storage: HiveChatStorage(directory: appDir));
      addTearDown(service.close);
      await service.init();

      final uploads = <List<int>>[];
      var failUploads = false;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        if (request.method == 'PROPFIND') {
          request.response.statusCode = 207;
          await request.response.close();
          return;
        }
        if (request.method == 'PUT') {
          final body = await request.fold<List<int>>(<int>[], (all, chunk) {
            all.addAll(chunk);
            return all;
          });
          if (failUploads) {
            request.response.statusCode = 500;
            await request.response.close();
            return;
          }
          uploads.add(body);
          request.response.statusCode = 201;
          await request.response.close();
          return;
        }
        request.response.statusCode = 405;
        await request.response.close();
      });

      final provider = BackupProvider(
        chatService: service,
        initialConfig: WebDavConfig(
          url: 'http://${server.address.address}:${server.port}',
          includeChats: false,
          includeFiles: false,
        ),
      );

      final plain = await provider.backup(password: '');
      expect(plain.success, isTrue);
      expect(plain.encrypted, isFalse);
      expect(provider.message, isNull);
      expect(
        ZipDecoder().decodeBytes(uploads.single).files.map((f) => f.name),
        contains(BackupCipher.plainSettingsEntry),
      );

      final encrypted = await provider.backup(password: 'backup-pass-1');
      expect(encrypted.success, isTrue);
      expect(encrypted.encrypted, isTrue);
      final encryptedNames = ZipDecoder()
          .decodeBytes(uploads.last)
          .files
          .map((f) => f.name);
      expect(encryptedNames, contains(BackupCipher.encryptedSettingsEntry));
      expect(encryptedNames, isNot(contains(BackupCipher.plainSettingsEntry)));

      failUploads = true;
      final failed = await provider.backup(password: 'backup-pass-1');
      expect(failed.success, isFalse);
      expect(failed.encrypted, isTrue);
      expect(failed.error, isNotNull);
      expect(provider.message, isNotNull);

      final leftovers = tempDir.listSync().whereType<File>().where(
        (f) => p.basename(f.path).startsWith('omnichat_backup_'),
      );
      expect(leftovers, isEmpty);
    },
  );

  test(
    'WebDAV restore cleans temp files after wrong and correct passwords',
    () async {
      final previousOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      addTearDown(() => HttpOverrides.global = previousOverrides);

      final backup = await _writeRestoreZip(
        tempDir,
        settings: <String, dynamic>{
          'provider_configs_v1': '{"openai":{"apiKey":"sk-remote"}}',
        },
        settingsPassword: 'restore-pass-1',
      );
      final zipBytes = await backup.readAsBytes();
      await backup.delete();

      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        if (request.method == 'GET') {
          request.response.statusCode = 200;
          request.response.add(zipBytes);
          await request.response.close();
          return;
        }
        request.response.statusCode = 405;
        await request.response.close();
      });

      final storage = SqliteChatStorage(
        directory: appDir,
        appVersion: 'test',
        background: false,
      );
      final service = ChatService(storage: storage);
      addTearDown(service.close);
      await service.init();
      final sync = DataSync(chatService: service);
      final base = 'http://${server.address.address}:${server.port}';
      final cfg = WebDavConfig(
        url: base,
        includeChats: true,
        includeFiles: false,
      );
      final item = BackupFileItem(
        href: Uri.parse('$base/omnichat_backups/backup.zip'),
        displayName: 'backup.zip',
        size: zipBytes.length,
        lastModified: DateTime.utc(2026, 1, 1),
      );

      await expectLater(
        sync.restoreFromWebDav(
          cfg,
          item,
          mode: RestoreMode.overwrite,
          backupPassword: 'wrong-password',
        ),
        throwsA(isA<BackupWrongPasswordException>()),
      );
      expect(service.getAllConversations(), isEmpty);
      expect(_restoreTempLeftovers(tempDir), isEmpty);

      final result = await sync.restoreFromWebDav(
        cfg,
        item,
        mode: RestoreMode.overwrite,
        backupPassword: 'restore-pass-1',
      );
      expect(result.settingsApplied, isTrue);
      expect(service.getAllConversations().single.id, 'restore-chat');
      expect(_restoreTempLeftovers(tempDir), isEmpty);
    },
  );

  test('downloaded cloud backup restores without downloading again', () async {
    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousOverrides);

    final backup = await _writeRestoreZip(
      tempDir,
      settings: <String, dynamic>{
        'provider_configs_v1': '{"openai":{"apiKey":"sk-once"}}',
      },
      settingsPassword: 'restore-pass-1',
    );
    final zipBytes = await backup.readAsBytes();
    await backup.delete();

    var getCount = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      if (request.method == 'GET') {
        getCount++;
        request.response.statusCode = 200;
        request.response.add(zipBytes);
        await request.response.close();
        return;
      }
      request.response.statusCode = 405;
      await request.response.close();
    });

    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();
    var restoredEvents = 0;
    final base = 'http://${server.address.address}:${server.port}';
    final provider = BackupProvider(
      chatService: service,
      initialConfig: WebDavConfig(
        url: base,
        includeChats: true,
        includeFiles: false,
      ),
      onRestored: () async {
        restoredEvents++;
      },
    );
    final item = BackupFileItem(
      href: Uri.parse('$base/omnichat_backups/backup.zip'),
      displayName: 'backup.zip',
      size: zipBytes.length,
      lastModified: DateTime.utc(2026, 1, 1),
    );

    final downloaded = await provider.downloadFromItem(item);
    expect(downloaded, isNotNull);
    final file = downloaded!;
    expect(getCount, 1);
    expect(p.basename(file.path), startsWith('backup_restore_'));
    try {
      await expectLater(
        provider.restoreFromDownloadedFile(
          file,
          provider.config,
          backupPassword: 'wrong-password',
        ),
        throwsA(isA<BackupWrongPasswordException>()),
      );
      expect(getCount, 1);
      expect(provider.message, isNull);
      expect(service.getAllConversations(), isEmpty);

      final result = await provider.restoreFromDownloadedFile(
        file,
        provider.config,
        backupPassword: 'restore-pass-1',
      );
      expect(result, isNotNull);
      final restored = result!;
      expect(restored.settingsApplied, isTrue);
      expect(restored.restoredConversations, 1);
      expect(restored.restoredMessages, 1);
      expect(restoredEvents, 1);
      expect(provider.message, isNull);
      expect(getCount, 1);
      expect(service.getAllConversations().single.id, 'restore-chat');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('provider_configs_v1'), contains('sk-once'));
    } finally {
      try {
        await file.delete();
      } catch (_) {}
    }
    expect(await file.exists(), isFalse);
    expect(getCount, 1);
    expect(_restoreTempLeftovers(tempDir), isEmpty);
  });

  test('cloud download failure returns null and stores a message', () async {
    final previousOverrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = previousOverrides);

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.statusCode = 500;
      await request.response.close();
    });

    final storage = SqliteChatStorage(
      directory: appDir,
      appVersion: 'test',
      background: false,
    );
    final service = ChatService(storage: storage);
    addTearDown(service.close);
    await service.init();
    final base = 'http://${server.address.address}:${server.port}';
    final provider = BackupProvider(
      chatService: service,
      initialConfig: WebDavConfig(
        url: base,
        includeChats: true,
        includeFiles: false,
      ),
    );
    final item = BackupFileItem(
      href: Uri.parse('$base/omnichat_backups/backup.zip'),
      displayName: 'backup.zip',
      size: 0,
      lastModified: DateTime.utc(2026, 1, 1),
    );

    final file = await provider.downloadFromItem(item);
    expect(file, isNull);
    expect(provider.message, isNotNull);
    expect(provider.busy, isFalse);
    expect(_restoreTempLeftovers(tempDir), isEmpty);
  });
  test(
    'restoreFromDownloadedFile honors the per-source include flags',
    () async {
      final backup = await _writeRestoreZip(
        tempDir,
        settings: <String, dynamic>{
          'provider_configs_v1': '{"openai":{"apiKey":"sk-flags"}}',
        },
      );
      final storage = SqliteChatStorage(
        directory: appDir,
        appVersion: 'test',
        background: false,
      );
      final service = ChatService(storage: storage);
      addTearDown(service.close);
      await service.init();
      // The provider's own config wants chats, but the Dropbox-derived config
      // passed to restoreFromDownloadedFile asks for settings only.
      final provider = BackupProvider(
        chatService: service,
        initialConfig: const WebDavConfig(
          includeChats: true,
          includeFiles: true,
        ),
      );

      final result = await provider.restoreFromDownloadedFile(
        backup,
        const WebDavConfig(includeChats: false, includeFiles: false),
      );
      expect(result, isNotNull);
      expect(result!.settingsApplied, isTrue);
      expect(result.restoredConversations, 0);
      expect(result.restoredMessages, 0);
      expect(service.getAllConversations(), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('provider_configs_v1'), contains('sk-flags'));
    },
  );

  test(
    'Dropbox upload failure returns a failed result with encryption flag',
    () async {
      final service = ChatService(storage: HiveChatStorage(directory: appDir));
      addTearDown(service.close);
      await service.init();
      final provider = BackupProvider(chatService: service);

      final result = await provider.backupDropbox(
        const DropboxConfig(),
        password: 'dropbox-pass-1',
      );
      expect(result.success, isFalse);
      expect(result.encrypted, isTrue);
      expect(result.remotePath, isNull);
      expect(result.error, isNotNull);
      expect(provider.message, isNotNull);
      expect(provider.busy, isFalse);
    },
  );
}
