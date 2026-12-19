// Backup / restore for `videoGenerations`: DataSync logical export, overwrite
// and merge restore, ChatBackupRestorer staging, pending -> interrupted, orphan
// dropping and the post-restore orphan file sweep.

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
import 'package:OmniChat/core/services/backup/data_sync.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/storage/app_database.dart';
import 'package:OmniChat/core/services/chat/storage/chat_backup_restorer.dart';
import 'package:OmniChat/core/services/chat/storage/chat_database_files.dart';
import 'package:OmniChat/core/services/chat/storage/chat_repository.dart';
import 'package:OmniChat/core/services/chat/storage/message_part_codec.dart';
import 'package:OmniChat/core/services/chat/storage/sqlite_chat_storage.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';

const String _model = 'doubao-seedance-2-5-260628';

Map<String, dynamic> _videoEntry({
  required String userMessageId,
  required VideoJobState state,
  String? taskId,
  String? content,
  String prompt = 'video prompt',
  String? resultPath,
  String? posterPath,
}) {
  final meta = VideoGenerationJobMetadata(
    jobId: 'job-$userMessageId',
    jobState: state,
    providerKey: 'ark',
    modelId: _model,
    userMessageId: userMessageId,
    taskId: taskId,
    createdAtMs: 1000,
    updatedAtMs: 2000,
    submittedAtMs: taskId == null ? null : 1500,
    resultPath: resultPath,
    posterPath: posterPath,
  );
  return <String, dynamic>{
    'status': videoPartStatusForState(state),
    'argumentsJson': encodeVideoGenerationArguments(
      prompt: prompt,
      providerKey: 'ark',
      modelId: _model,
      options: const VideoGenerationOptions(
        aspectRatio: '16:9',
        durationSec: 5,
        resolution: '720p',
        mode: 'text',
      ),
    ),
    'metadataJson': jsonEncode(meta.toJson()),
    'content': content,
    'createdAtMs': 1000,
    'updatedAtMs': 2000,
  };
}

Map<String, dynamic> _chatsJson({
  required List<Conversation> conversations,
  required List<ChatMessage> messages,
  Map<String, dynamic>? videoGenerations,
  Map<String, List<Map<String, dynamic>>> toolEvents =
      const <String, List<Map<String, dynamic>>>{},
  Map<String, String> signatures = const <String, String>{},
  Map<String, List<Map<String, dynamic>>> fileRecords =
      const <String, List<Map<String, dynamic>>>{},
}) {
  return <String, dynamic>{
    'version': 3,
    'conversations': conversations.map((c) => c.toJson()).toList(),
    'messages': messages.map((m) => m.toJson()).toList(),
    'toolEvents': toolEvents,
    if (videoGenerations != null) 'videoGenerations': videoGenerations,
    'geminiThoughtSigs': signatures,
    'fileRecords': fileRecords,
  };
}

Future<File> _writeArchive(
  Directory directory,
  Map<String, dynamic> chats, {
  Map<String, dynamic>? settings,
}) async {
  final archive = Archive();
  final chatsBytes = utf8.encode(jsonEncode(chats));
  archive.addFile(ArchiveFile('chats.json', chatsBytes.length, chatsBytes));
  if (settings != null) {
    final settingsBytes = utf8.encode(jsonEncode(settings));
    archive.addFile(
      ArchiveFile('settings.json', settingsBytes.length, settingsBytes),
    );
  }
  final file = File(p.join(directory.path, 'video_backup.zip'));
  await file.writeAsBytes(ZipEncoder().encode(archive));
  return file;
}

ChatMessage _msg(
  String id,
  String role,
  String content,
  String conversationId,
) => ChatMessage(
  id: id,
  role: role,
  content: content,
  conversationId: conversationId,
  timestamp: DateTime.utc(2026, 1, 1),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory appDir;
  late Directory tempDir;
  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

  setUp(() async {
    await Hive.close();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    appDir = await Directory.systemTemp.createTemp(
      'omnichat_video_backup_app_',
    );
    tempDir = await Directory.systemTemp.createTemp(
      'omnichat_video_backup_tmp_',
    );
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

  List<ChatMessage> buildMessages() => <ChatMessage>[
    _msg('u1', 'user', 'first video prompt', 'c1'),
    _msg('a1', 'assistant', '', 'c1'),
    _msg('u2', 'user', 'second video prompt', 'c1'),
    _msg('a2', 'assistant', '', 'c1'),
    _msg('u3', 'user', 'hello text', 'c1'),
    _msg('a3', 'assistant', 'hello reply', 'c1'),
    // Orphan video assistant container: its entry references a missing user.
    _msg('av', 'assistant', '', 'c1'),
  ];

  group('ChatBackupRestorer', () {
    test('parses, normalizes and drops orphan video entries', () async {
      final restorer = ChatBackupRestorer(
        directory: appDir,
        appVersion: 'test',
      );
      final archive = await _writeArchive(
        tempDir,
        _chatsJson(
          conversations: <Conversation>[Conversation(id: 'c1', title: 'Chat')],
          messages: buildMessages(),
          videoGenerations: <String, dynamic>{
            'a1': _videoEntry(
              userMessageId: 'u1',
              state: VideoJobState.running,
              taskId: 'task-1',
              prompt: 'first video prompt',
              resultPath: '/videos/vid_1.mp4',
            ),
            'a2': _videoEntry(
              userMessageId: 'u2',
              state: VideoJobState.succeeded,
              prompt: 'second video prompt',
              content: jsonEncode(<String, dynamic>{
                'path': '/videos/vid_2.mp4',
                'posterPath': '/videos/vid_2.poster.jpg',
              }),
              resultPath: '/videos/vid_2.mp4',
              posterPath: '/videos/vid_2.poster.jpg',
            ),
            'av': _videoEntry(
              userMessageId: 'missing-user',
              state: VideoJobState.localQueued,
            ),
          },
          toolEvents: <String, List<Map<String, dynamic>>>{
            'a3': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'call_1',
                'name': 'file_read',
                'arguments': <String, dynamic>{'path': 'a.txt'},
                'content': 'body',
              },
            ],
          },
          signatures: const <String, String>{'a3': 'sig'},
        ),
      );

      final payload = await restorer.parseAndValidate(archive);
      expect(payload.videoGenerations.keys, <String>['a1', 'a2']);
      expect(payload.videoGenerationCount, 2);

      final a1 = payload.videoGenerations['a1']!;
      expect(a1['status'], kPartStatusInterrupted);
      final a1Meta = VideoGenerationJobMetadata.fromJson(
        decodeJsonMap(a1['metadataJson']?.toString()),
        fallbackMessageId: 'a1',
        fallbackJobId: 'j',
      );
      expect(a1Meta.jobState, VideoJobState.interrupted);
      expect(a1Meta.error?.code, 'restored_interrupted');
      expect(a1Meta.taskId, 'task-1');
      expect(a1Meta.userMessageId, 'u1');
      expect(a1['content'], isNull);

      final a2 = payload.videoGenerations['a2']!;
      expect(a2['status'], kPartStatusCompleted);
      expect(
        (jsonDecode(a2['content'] as String) as Map)['path'],
        '/videos/vid_2.mp4',
      );

      // Orphan container dropped; unrelated parts/signatures untouched.
      final restoredIds = payload.messagesByConversation['c1']!
          .map((m) => m.id)
          .toList();
      expect(restoredIds, isNot(contains('av')));
      expect(restoredIds, containsAll(<String>['u1', 'a1', 'a2', 'a3']));
      expect(payload.toolEvents.keys, <String>['a3']);
      expect(payload.geminiThoughtSigs['a3'], 'sig');
      expect(payload.messageCount, 6);
    });

    test('an old backup without videoGenerations still parses', () async {
      final restorer = ChatBackupRestorer(
        directory: appDir,
        appVersion: 'test',
      );
      final archive = await _writeArchive(
        tempDir,
        _chatsJson(
          conversations: <Conversation>[Conversation(id: 'c1', title: 'Chat')],
          messages: <ChatMessage>[
            _msg('u1', 'user', 'hi', 'c1'),
            _msg('a1', 'assistant', 'hello', 'c1'),
          ],
        ),
      );
      final payload = await restorer.parseAndValidate(archive);
      expect(payload.videoGenerations, isEmpty);
      expect(payload.videoGenerationCount, 0);
      expect(payload.messageCount, 2);
    });

    test('staging database stores video parts and verifies counts', () async {
      final files = ChatDatabaseFiles(appDir);
      final restorer = ChatBackupRestorer(
        directory: appDir,
        appVersion: 'test',
      );
      final archive = await _writeArchive(
        tempDir,
        _chatsJson(
          conversations: <Conversation>[Conversation(id: 'c1', title: 'Chat')],
          messages: buildMessages()
              .where((m) => m.id != 'av')
              .toList(growable: false),
          videoGenerations: <String, dynamic>{
            'a1': _videoEntry(
              userMessageId: 'u1',
              state: VideoJobState.remoteQueued,
              taskId: 'task-1',
              prompt: 'first video prompt',
            ),
            'a2': _videoEntry(
              userMessageId: 'u2',
              state: VideoJobState.succeeded,
              prompt: 'second video prompt',
              content: jsonEncode(<String, dynamic>{
                'path': '/videos/vid_2.mp4',
              }),
              resultPath: '/videos/vid_2.mp4',
            ),
          },
        ),
      );
      final payload = await restorer.parseAndValidate(archive);
      final counts = await restorer.buildStagingDatabase(
        payload: payload,
        databaseId: 'db-stage-video',
        publishId: 'pub-stage-video',
      );
      expect(counts.messages, 6);
      expect(counts.parts, payload.partCount + payload.videoGenerationCount);
      expect(counts.parts, 2);

      final db = AppDatabase.open(
        files.restoring,
        background: false,
        synchronousFull: true,
      );
      try {
        final repo = ChatRepository(db);
        final rows = await repo.videoPartsForMessages(<String>['a1', 'a2']);
        expect(rows, hasLength(2));
        final a1 = rows.firstWhere((r) => r.messageId == 'a1');
        expect(a1.status, kPartStatusInterrupted);
        expect(a1.content, isNull);
        final a1Meta = VideoGenerationJobMetadata.fromJson(
          decodeJsonMap(a1.metadataJson),
          fallbackMessageId: 'a1',
          fallbackJobId: 'j',
        );
        expect(a1Meta.jobState, VideoJobState.interrupted);
        expect(a1Meta.error?.code, 'restored_interrupted');
        expect(a1Meta.taskId, 'task-1');
        final a2 = rows.firstWhere((r) => r.messageId == 'a2');
        expect(a2.status, kPartStatusCompleted);
        expect(a2.content, contains('/videos/vid_2.mp4'));
        // Video parts are not returned as tool parts.
        expect(await repo.toolPartsForMessages(<String>['a1', 'a2']), isEmpty);
      } finally {
        await db.close();
      }
    });
  });

  group('DataSync videoGenerations', () {
    Future<ChatService> openService() async {
      final storage = SqliteChatStorage(
        directory: appDir,
        appVersion: 'test',
        background: false,
      );
      final service = ChatService(storage: storage);
      await service.init();
      return service;
    }

    test(
      'export includes videoGenerations metadata without bytes or keys',
      () async {
        final service = await openService();
        addTearDown(service.close);

        final conversation = await service.createConversation(title: 'Chat');
        final user1 = await service.addMessage(
          conversationId: conversation.id,
          role: 'user',
          content: 'first video prompt',
        );
        final assistant1 = await service.addMessage(
          conversationId: conversation.id,
          role: 'assistant',
          content: '',
        );
        final user2 = await service.addMessage(
          conversationId: conversation.id,
          role: 'user',
          content: 'second video prompt',
        );
        final assistant2 = await service.addMessage(
          conversationId: conversation.id,
          role: 'assistant',
          content: '',
        );

        await service.upsertVideoGenerationPart(
          assistantMessageId: assistant1.id,
          argumentsJson: encodeVideoGenerationArguments(
            prompt: 'first video prompt',
            providerKey: 'ark',
            modelId: _model,
            options: const VideoGenerationOptions(
              aspectRatio: '16:9',
              durationSec: 5,
              resolution: '720p',
              mode: 'text',
            ),
          ),
          metadataJson: jsonEncode(
            VideoGenerationJobMetadata(
              jobId: 'job-1',
              jobState: VideoJobState.running,
              providerKey: 'ark',
              modelId: _model,
              userMessageId: user1.id,
              taskId: 'task-live',
              createdAtMs: 1000,
              updatedAtMs: 2000,
            ).toJson(),
          ),
          status: kPartStatusPending,
        );
        await service.upsertVideoGenerationPart(
          assistantMessageId: assistant2.id,
          argumentsJson: encodeVideoGenerationArguments(
            prompt: 'second video prompt',
            providerKey: 'ark',
            modelId: _model,
            options: const VideoGenerationOptions(
              aspectRatio: '9:16',
              durationSec: 10,
              resolution: '1080p',
              mode: 'text',
            ),
          ),
          metadataJson: jsonEncode(
            VideoGenerationJobMetadata(
              jobId: 'job-2',
              jobState: VideoJobState.succeeded,
              providerKey: 'ark',
              modelId: _model,
              userMessageId: user2.id,
              taskId: 'task-done',
              createdAtMs: 1000,
              updatedAtMs: 2000,
              resultPath: '${appDir.path}/videos/vid_done.mp4',
            ).toJson(),
          ),
          status: kPartStatusCompleted,
          content: jsonEncode(<String, dynamic>{
            'path': '${appDir.path}/videos/vid_done.mp4',
            'posterPath': '${appDir.path}/videos/vid_done.poster.jpg',
            'mime': 'video/mp4',
          }),
        );

        // Put a marker video file on disk; export must never embed its bytes.
        final videosDir = Directory(p.join(appDir.path, 'videos'));
        await videosDir.create(recursive: true);
        await File(p.join(videosDir.path, 'vid_done.mp4'))
            .writeAsString('VIDEO_BYTES_MARKER_1234567890');

        final sync = DataSync(chatService: service);
        final zip = await sync.prepareBackupFile(
          const WebDavConfig(includeChats: true, includeFiles: true),
        );
        final archive = ZipDecoder().decodeBytes(await zip.readAsBytes());
        final names = archive.files.map((f) => f.name).toList();
        expect(
          names.any((n) => n.contains('videos/') || n.contains('vid_done')),
          isFalse,
        );
        final chatsFile = archive.files.firstWhere(
          (f) => f.name == 'chats.json',
        );
        final chatsText = utf8.decode(chatsFile.content as List<int>);
        final chats = (jsonDecode(chatsText) as Map).cast<String, dynamic>();
        final videoGenerations = (chats['videoGenerations'] as Map)
            .cast<String, dynamic>();
        expect(videoGenerations.keys.toSet(), <String>{
          assistant1.id,
          assistant2.id,
        });

        final pending = (videoGenerations[assistant1.id] as Map)
            .cast<String, dynamic>();
        expect(pending['status'], kPartStatusInterrupted);
        final pendingMeta = VideoGenerationJobMetadata.fromJson(
          decodeJsonMap(pending['metadataJson']?.toString()),
          fallbackMessageId: assistant1.id,
          fallbackJobId: 'j',
        );
        expect(pendingMeta.jobState, VideoJobState.interrupted);
        expect(pendingMeta.error?.code, 'restored_interrupted');
        expect(pendingMeta.taskId, 'task-live');
        expect(pendingMeta.userMessageId, user1.id);
        expect(pending['content'], isNull);

        final completed = (videoGenerations[assistant2.id] as Map)
            .cast<String, dynamic>();
        expect(completed['status'], kPartStatusCompleted);
        expect(completed['content'], contains('vid_done.mp4'));

        // Never export bytes / base64 / API keys / remote URLs.
        expect(chatsText, isNot(contains('VIDEO_BYTES_MARKER')));
        expect(chatsText, isNot(contains('base64')));
        expect(chatsText, isNot(contains('https://')));
        expect(chatsText, isNot(contains('apiKey')));
        expect(chatsText, isNot(contains('data:video')));
      },
    );

    test('overwrite restore round-trips parts, normalizes pending and sweeps orphan files', () async {
      final videosDir = Directory(p.join(appDir.path, 'videos'));
      await videosDir.create(recursive: true);
      final referencedVideo = p.join(videosDir.path, 'vid_done.mp4');
      final referencedPoster = p.join(videosDir.path, 'vid_done.poster.jpg');
      final orphanVideo = p.join(videosDir.path, 'vid_orphan.mp4');
      final orphanPoster = p.join(videosDir.path, 'vid_orphan.poster.jpg');
      await File(referencedVideo).writeAsBytes(<int>[1, 2, 3]);
      await File(referencedPoster).writeAsBytes(<int>[4, 5, 6]);
      await File(orphanVideo).writeAsBytes(<int>[7, 8, 9]);
      await File(orphanPoster).writeAsBytes(<int>[10, 11, 12]);

      final backup = await _writeArchive(
        tempDir,
        _chatsJson(
          conversations: <Conversation>[
            Conversation(id: 'c1', title: 'Restored'),
          ],
          messages: buildMessages(),
          videoGenerations: <String, dynamic>{
            'a1': _videoEntry(
              userMessageId: 'u1',
              state: VideoJobState.running,
              taskId: 'task-1',
              prompt: 'first video prompt',
              resultPath: '/videos/old.mp4',
            ),
            'a2': _videoEntry(
              userMessageId: 'u2',
              state: VideoJobState.succeeded,
              prompt: 'second video prompt',
              content: jsonEncode(<String, dynamic>{
                'path': referencedVideo,
                'posterPath': referencedPoster,
                'mime': 'video/mp4',
              }),
              resultPath: referencedVideo,
              posterPath: referencedPoster,
            ),
            'av': _videoEntry(
              userMessageId: 'missing-user',
              state: VideoJobState.localQueued,
            ),
          },
          toolEvents: <String, List<Map<String, dynamic>>>{
            'a3': <Map<String, dynamic>>[
              <String, dynamic>{
                'id': 'call_1',
                'name': 'file_read',
                'arguments': <String, dynamic>{'path': 'a.txt'},
                'content': 'body',
              },
            ],
          },
          signatures: const <String, String>{'a3': 'sig'},
        ),
      );

      final service = await openService();
      addTearDown(service.close);

      final result = await DataSync(chatService: service).restoreFromLocalFile(
        backup,
        const WebDavConfig(includeFiles: false),
        mode: RestoreMode.overwrite,
        restoreSettings: false,
      );
      expect(result, isNotNull);

      final restoredConversation = service.getAllConversations().single;
      expect(restoredConversation.id, 'c1');
      final restoredMessages = service.getMessages('c1');
      final ids = restoredMessages.map((m) => m.id).toList();
      expect(ids, containsAll(<String>['u1', 'a1', 'u2', 'a2', 'a3']));
      expect(ids, isNot(contains('av')));

      await service.ensureConversationLoaded('c1');
      final a1 = service.getVideoGenerationPart('a1')!;
      expect(a1.status, kPartStatusInterrupted);
      expect(a1.jobState, VideoJobState.interrupted);
      expect(a1.error?.code, 'restored_interrupted');
      expect(a1.taskId, 'task-1');
      expect(a1.userMessageId, 'u1');
      expect(a1.prompt, 'first video prompt');

      final a2 = service.getVideoGenerationPart('a2')!;
      expect(a2.status, kPartStatusCompleted);
      expect(a2.jobState, VideoJobState.succeeded);
      expect(a2.resultPath, referencedVideo);
      expect(a2.posterPath, referencedPoster);
      expect(a2.userMessageId, 'u2');
      expect(service.getVideoGenerationPart('av'), isNull);

      // Context exclusion keeps working after restore.
      final excluded = service.getVideoTurnMessageIds('c1').allIds;
      expect(excluded, containsAll(<String>['u1', 'a1', 'u2', 'a2']));
      expect(excluded, isNot(contains('u3')));
      expect(excluded, isNot(contains('a3')));

      // Existing part families still restore.
      await service.ensureToolEventsLoaded(<String>['a3']);
      expect(service.getToolEvents('a3').single['name'], 'file_read');
      expect(service.getGeminiThoughtSignature('a3'), 'sig');

      // Orphan sweep ran after restore: referenced files stay, orphan pair
      // is removed.
      expect(await File(referencedVideo).exists(), isTrue);
      expect(await File(referencedPoster).exists(), isTrue);
      expect(await File(orphanVideo).exists(), isFalse);
      expect(await File(orphanPoster).exists(), isFalse);
    });

    test(
      'merge restore adds missing parts and never overwrites existing ones',
      () async {
        final service = await openService();
        addTearDown(service.close);

        await service.restoreConversation(
          Conversation(id: 'c1', title: 'Chat'),
          buildMessages().where((m) => m.id != 'av').toList(),
        );
        await service.upsertVideoGenerationPart(
          assistantMessageId: 'a1',
          argumentsJson: encodeVideoGenerationArguments(
            prompt: 'live prompt',
            providerKey: 'ark',
            modelId: _model,
            options: const VideoGenerationOptions(mode: 'text'),
          ),
          metadataJson: jsonEncode(
            VideoGenerationJobMetadata(
              jobId: 'live-job',
              jobState: VideoJobState.localQueued,
              providerKey: 'ark',
              modelId: _model,
              userMessageId: 'u1',
              createdAtMs: 1,
              updatedAtMs: 2,
            ).toJson(),
          ),
          status: kPartStatusPending,
        );

        final backup = await _writeArchive(
          tempDir,
          _chatsJson(
            conversations: <Conversation>[
              Conversation(id: 'c1', title: 'Chat'),
            ],
            messages: buildMessages().where((m) => m.id != 'av').toList(),
            videoGenerations: <String, dynamic>{
              'a1': _videoEntry(
                userMessageId: 'u1',
                state: VideoJobState.running,
                taskId: 'task-backup',
                prompt: 'backup prompt',
              ),
              'a2': _videoEntry(
                userMessageId: 'u2',
                state: VideoJobState.succeeded,
                prompt: 'second video prompt',
                content: jsonEncode(<String, dynamic>{
                  'path': '/videos/v2.mp4',
                }),
              ),
            },
          ),
        );

        await DataSync(chatService: service).restoreFromLocalFile(
          backup,
          const WebDavConfig(includeFiles: false),
          mode: RestoreMode.merge,
          restoreSettings: false,
        );

        await service.ensureConversationLoaded('c1');
        final a1 = service.getVideoGenerationPart('a1')!;
        expect(a1.jobState, VideoJobState.localQueued);
        expect(a1.taskId, isNull);
        expect(a1.prompt, 'live prompt');
        final a2 = service.getVideoGenerationPart('a2')!;
        expect(a2.status, kPartStatusCompleted);
        expect(a2.resultPath, '/videos/v2.mp4');
      },
    );
  });
}
