// SQLite `video_generation` message part storage: round-trip, status mapping,
// pending query, tool exclusion, paired delete, reference paths and the
// `getVideoTurnMessageIds` cache.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'package:OmniChat/core/models/chat_message.dart';
import 'package:OmniChat/core/services/chat/chat_service.dart';
import 'package:OmniChat/core/services/chat/storage/message_part_codec.dart';
import 'package:OmniChat/core/services/chat/storage/sqlite_chat_storage.dart';
import 'package:OmniChat/core/services/chat/storage/video_part_row.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';

const String _model = 'doubao-seedance-2-5-260628';

Future<({String conversationId, String userId, String assistantId})> _addTurn(
  ChatService service, {
  String prompt = 'a cat',
}) async {
  final conversation = await service.createConversation(title: 'Chat');
  final user = await service.addMessage(
    conversationId: conversation.id,
    role: 'user',
    content: prompt,
  );
  final assistant = await service.addMessage(
    conversationId: conversation.id,
    role: 'assistant',
    content: '',
    modelId: _model,
    providerId: 'ark',
  );
  return (
    conversationId: conversation.id,
    userId: user.id,
    assistantId: assistant.id,
  );
}

Future<void> _upsertPart(
  ChatService service, {
  required String assistantId,
  required String userId,
  required VideoJobState state,
  String? content,
  String? taskId,
  int? progress,
  VideoGenerationError? error,
  String? resultPath,
  String? posterPath,
  String prompt = 'a cat',
  String modelId = _model,
}) async {
  final meta = VideoGenerationJobMetadata(
    jobId: 'job-$assistantId',
    jobState: state,
    providerKey: 'ark',
    modelId: modelId,
    userMessageId: userId,
    assistantMessageId: assistantId,
    taskId: taskId,
    createdAtMs: 1000,
    updatedAtMs: 2000,
    submittedAtMs: taskId == null ? null : 1500,
    progress: progress,
    error: error,
    resultPath: resultPath,
    posterPath: posterPath,
  );
  await service.upsertVideoGenerationPart(
    assistantMessageId: assistantId,
    argumentsJson: encodeVideoGenerationArguments(
      prompt: prompt,
      providerKey: 'ark',
      modelId: modelId,
      options: const VideoGenerationOptions(
        aspectRatio: '16:9',
        durationSec: 5,
        resolution: '720p',
        mode: 'frames',
      ),
      inputs: const <VideoGenerationInput>[
        VideoGenerationInput(
          role: VideoSourceRole.firstFrame,
          path: '/tmp/first.png',
          mime: 'image/png',
          sizeBytes: 123,
        ),
      ],
    ),
    metadataJson: jsonEncode(meta.toJson()),
    status: videoPartStatusForState(state),
    content: content,
    createdAtMs: 1000,
    updatedAtMs: 2000,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late SqliteChatStorage storage;
  late ChatService service;

  Future<void> openStorage() async {
    storage = SqliteChatStorage(
      directory: directory,
      appVersion: 'test',
      background: false,
    );
    await storage.initialize();
    service = ChatService(storage: storage);
    await service.init();
  }

  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'omnichat_video_storage_',
    );
    Hive.init(directory.path);
    await openStorage();
  });

  tearDown(() async {
    await service.close();
    await Hive.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  });

  test('video_generation part round-trips across a storage reopen', () async {
    final turn = await _addTurn(service);
    await _upsertPart(
      service,
      assistantId: turn.assistantId,
      userId: turn.userId,
      state: VideoJobState.running,
      taskId: 'task-1',
      progress: 42,
    );

    final live = service.getVideoGenerationPart(turn.assistantId)!;
    expect(live.prompt, 'a cat');
    expect(live.providerKey, 'ark');
    expect(live.modelId, _model);
    expect(live.modelName, isNull);
    expect(live.userMessageId, turn.userId);
    expect(live.jobId, 'job-${turn.assistantId}');
    expect(live.status, kPartStatusPending);
    expect(live.jobState, VideoJobState.running);
    expect(live.stage, VideoJobStage.generating);
    expect(live.taskId, 'task-1');
    expect(live.progress, 42);
    expect(live.options.aspectRatio, '16:9');
    expect(live.options.durationSec, 5);
    expect(live.options.resolution, '720p');
    expect(live.options.mode, 'frames');
    expect(live.inputRoles, hasLength(1));
    expect(live.inputRoles.single.role, VideoSourceRole.firstFrame);
    expect(live.inputRoles.single.path, '/tmp/first.png');
    expect(live.inputRoles.single.mime, 'image/png');
    expect(live.inputRoles.single.sizeBytes, 123);
    expect(live.createdAtMs, 1000);
    expect(live.updatedAtMs, 2000);

    // Reopen from disk: conversation preload loads the video part.
    await service.close();
    await openStorage();
    await service.ensureConversationLoaded(turn.conversationId);
    final restored = service.getVideoGenerationPart(turn.assistantId)!;
    expect(restored.prompt, 'a cat');
    expect(restored.jobState, VideoJobState.running);
    expect(restored.taskId, 'task-1');
    expect(restored.progress, 42);
    expect(restored.userMessageId, turn.userId);
    expect(restored.inputRoles.single.path, '/tmp/first.png');
    // Both side lookups work after load.
    expect(
      service.findVideoTurnPair(turn.assistantId)?.userMessageId,
      turn.userId,
    );
    expect(
      service.findVideoTurnPair(turn.userId)?.assistantMessageId,
      turn.assistantId,
    );
    final listed = await service.videoPartsForMessages(<String>[
      turn.assistantId,
    ]);
    expect(listed.single.messageId, turn.assistantId);
    expect(
      service.getConversationIdForMessage(turn.assistantId),
      turn.conversationId,
    );
  });

  test('upsert keeps a single row per assistant message', () async {
    final turn = await _addTurn(service);
    await _upsertPart(
      service,
      assistantId: turn.assistantId,
      userId: turn.userId,
      state: VideoJobState.localQueued,
    );
    await _upsertPart(
      service,
      assistantId: turn.assistantId,
      userId: turn.userId,
      state: VideoJobState.remoteQueued,
      taskId: 'task-2',
    );
    final rows = await service.videoGenerationPartsForConversation(
      turn.conversationId,
    );
    expect(rows, hasLength(1));
    expect(rows.single.status, kPartStatusPending);
    final part = service.getVideoGenerationPart(turn.assistantId)!;
    expect(part.taskId, 'task-2');
    expect(part.jobState, VideoJobState.remoteQueued);
  });

  test(
    'completed part stores result content; missing content degrades',
    () async {
      final turn = await _addTurn(service);
      final result = jsonEncode(<String, dynamic>{
        'path': '/videos/vid_1.mp4',
        'posterPath': '/videos/vid_1.poster.jpg',
        'mime': 'video/mp4',
        'durationSec': 5,
        'resolution': '720p',
        'ratio': '16:9',
        'bytes': 1024,
        'sha256': 'abc',
      });
      await _upsertPart(
        service,
        assistantId: turn.assistantId,
        userId: turn.userId,
        state: VideoJobState.succeeded,
        content: result,
        resultPath: '/videos/vid_1.mp4',
        posterPath: '/videos/vid_1.poster.jpg',
        taskId: 'task-3',
      );
      var part = service.getVideoGenerationPart(turn.assistantId)!;
      expect(part.status, kPartStatusCompleted);
      expect(part.jobState, VideoJobState.succeeded);
      expect(part.isTerminal, isTrue);
      expect(part.resultPath, '/videos/vid_1.mp4');
      expect(part.posterPath, '/videos/vid_1.poster.jpg');

      // A completed row without result JSON cannot satisfy the storage
      // constraint; the repository degrades it to interrupted.
      final turn2 = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: turn2.assistantId,
        userId: turn2.userId,
        state: VideoJobState.succeeded,
        content: null,
      );
      part = service.getVideoGenerationPart(turn2.assistantId)!;
      expect(part.status, kPartStatusInterrupted);
      expect(part.jobState, VideoJobState.succeeded);
    },
  );

  test(
    'failed, cancelled and interrupted use interrupted status + metadata state',
    () async {
      final failed = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: failed.assistantId,
        userId: failed.userId,
        state: VideoJobState.failed,
        error: const VideoGenerationError(
          code: 'video_timeout',
          message: 'slow',
          retryable: true,
        ),
        taskId: 'task-f',
      );
      final cancelled = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: cancelled.assistantId,
        userId: cancelled.userId,
        state: VideoJobState.cancelled,
        error: const VideoGenerationError(code: 'video_cancelled'),
      );
      final interrupted = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: interrupted.assistantId,
        userId: interrupted.userId,
        state: VideoJobState.interrupted,
        error: const VideoGenerationError(
          code: 'restored_interrupted',
          retryable: false,
        ),
      );

      final failedPart = service.getVideoGenerationPart(failed.assistantId)!;
      expect(failedPart.status, kPartStatusInterrupted);
      expect(failedPart.jobState, VideoJobState.failed);
      expect(failedPart.error?.code, 'video_timeout');
      expect(failedPart.error?.retryable, isTrue);
      expect(failedPart.taskId, 'task-f');

      final cancelledPart = service.getVideoGenerationPart(
        cancelled.assistantId,
      )!;
      expect(cancelledPart.status, kPartStatusInterrupted);
      expect(cancelledPart.jobState, VideoJobState.cancelled);
      expect(cancelledPart.error?.code, 'video_cancelled');

      final interruptedPart = service.getVideoGenerationPart(
        interrupted.assistantId,
      )!;
      expect(interruptedPart.status, kPartStatusInterrupted);
      expect(interruptedPart.jobState, VideoJobState.interrupted);
      expect(interruptedPart.error?.code, 'restored_interrupted');
    },
  );

  test(
    'pending query returns only pending rows with joined message facts',
    () async {
      final pending = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: pending.assistantId,
        userId: pending.userId,
        state: VideoJobState.remoteQueued,
        taskId: 'task-p',
      );
      final done = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: done.assistantId,
        userId: done.userId,
        state: VideoJobState.succeeded,
        content: jsonEncode(<String, dynamic>{'path': '/videos/x.mp4'}),
      );
      final stopped = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: stopped.assistantId,
        userId: stopped.userId,
        state: VideoJobState.cancelled,
        error: const VideoGenerationError(code: 'video_cancelled'),
      );

      final rows = await service.listPendingVideoGenerationParts();
      expect(rows, hasLength(1));
      final StoredVideoPart row = rows.single;
      expect(row.messageId, pending.assistantId);
      expect(row.conversationId, pending.conversationId);
      expect(row.messageRole, 'assistant');
      expect(row.status, kPartStatusPending);
      expect(row.argumentsJson, contains('a cat'));
      expect(row.metadataJson, contains('task-p'));
      expect(row.content, isNull);

      // Storage-level conversation read also only sees the pending row family.
      final convRows = await service.videoGenerationPartsForConversation(
        pending.conversationId,
      );
      expect(convRows.map((r) => r.messageId), <String>[pending.assistantId]);
    },
  );

  test(
    'video parts never appear as tool parts or tool events for any status',
    () async {
      final turn = await _addTurn(service);
      await storage.upsertToolEvent(
        turn.assistantId,
        id: 'call_1',
        name: 'file_read',
        arguments: const <String, dynamic>{'path': 'a.txt'},
        content: 'body',
      );
      for (final state in <VideoJobState>[
        VideoJobState.localQueued,
        VideoJobState.running,
        VideoJobState.failed,
        VideoJobState.succeeded,
      ]) {
        await _upsertPart(
          service,
          assistantId: turn.assistantId,
          userId: turn.userId,
          state: state,
          content: state == VideoJobState.succeeded
              ? jsonEncode(<String, dynamic>{'path': '/videos/v.mp4'})
              : null,
          error: state == VideoJobState.failed
              ? const VideoGenerationError(code: 'video_task_failed')
              : null,
        );
        await service.ensureToolEventsLoaded(<String>[turn.assistantId]);
        final events = service.getToolEvents(turn.assistantId);
        expect(events, hasLength(1));
        expect(events.single['name'], 'file_read');
        final summaries = storage.getToolPartSummaries(turn.assistantId);
        expect(summaries, hasLength(1));
        expect(summaries.single.toolName, 'file_read');
        expect(service.getVideoGenerationPart(turn.assistantId), isNotNull);
        // Pending list only includes non-terminal rows, never completed ones.
        final pending = await service.listPendingVideoGenerationParts();
        if (state.isTerminal) {
          expect(
            pending.any((p) => p.messageId == turn.assistantId),
            isFalse,
            reason: state.wire,
          );
        }
      }
    },
  );

  test(
    'deleteVideoTurnPair removes both messages, the part and file refs',
    () async {
      final turn = await _addTurn(service);
      final otherUser = await service.addMessage(
        conversationId: turn.conversationId,
        role: 'user',
        content: 'keep me',
      );
      await _upsertPart(
        service,
        assistantId: turn.assistantId,
        userId: turn.userId,
        state: VideoJobState.succeeded,
        content: jsonEncode(<String, dynamic>{
          'path': '/videos/vid_keep.mp4',
          'posterPath': '/videos/vid_keep.poster.jpg',
        }),
        resultPath: '/videos/vid_keep.mp4',
        posterPath: '/videos/vid_keep.poster.jpg',
      );
      expect(await service.referencedVideoPaths(), <String>{
        '/videos/vid_keep.mp4',
        '/videos/vid_keep.poster.jpg',
      });

      final pair = service.findVideoTurnPair(turn.userId)!;
      expect(pair.assistantMessageId, turn.assistantId);
      final deleted = await service.deleteVideoTurnPair(
        userMessageId: pair.userMessageId,
        assistantMessageId: pair.assistantMessageId,
      );
      expect(deleted, isTrue);
      final remaining = service
          .getMessages(turn.conversationId)
          .map((m) => m.id)
          .toList();
      expect(remaining, <String>[otherUser.id]);
      expect(service.getVideoGenerationPart(turn.assistantId), isNull);
      expect(
        await service.videoPartsForMessages(<String>[turn.assistantId]),
        isEmpty,
      );
      expect(service.findVideoTurnPair(turn.assistantId), isNull);
      expect(service.findVideoTurnPair(turn.userId), isNull);
      expect(await service.referencedVideoPaths(), isEmpty);
      // Second call has nothing left to delete.
      expect(
        await service.deleteVideoTurnPair(
          userMessageId: turn.userId,
          assistantMessageId: turn.assistantId,
        ),
        isFalse,
      );
    },
  );

  test(
    'getVideoTurnMessageIds is cached and invalidated on part changes',
    () async {
      final first = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: first.assistantId,
        userId: first.userId,
        state: VideoJobState.running,
        taskId: 't1',
      );
      await service.ensureConversationLoaded(first.conversationId);
      var ids = service.getVideoTurnMessageIds(first.conversationId);
      expect(ids.assistantMessageIds, <String>{first.assistantId});
      expect(ids.userMessageIds, <String>{first.userId});
      expect(ids.allIds, <String>{first.assistantId, first.userId});

      // Same cached object while nothing changes.
      expect(
        identical(ids, service.getVideoTurnMessageIds(first.conversationId)),
        isTrue,
      );

      // Adding a second turn's part invalidates the cache.
      final secondUser = await service.addMessage(
        conversationId: first.conversationId,
        role: 'user',
        content: 'second video',
      );
      final secondAssistant = await service.addMessage(
        conversationId: first.conversationId,
        role: 'assistant',
        content: '',
        modelId: _model,
        providerId: 'ark',
      );
      await _upsertPart(
        service,
        assistantId: secondAssistant.id,
        userId: secondUser.id,
        state: VideoJobState.localQueued,
      );
      ids = service.getVideoTurnMessageIds(first.conversationId);
      expect(ids.assistantMessageIds, <String>{
        first.assistantId,
        secondAssistant.id,
      });
      expect(ids.userMessageIds, <String>{first.userId, secondUser.id});

      // `videoTurnMessageIdsForMessages` resolves both sides from either id.
      final messages = service.getMessages(first.conversationId);
      final fromMessages = service.videoTurnMessageIdsForMessages(messages);
      expect(fromMessages.allIds, ids.allIds);

      // Deleting the part invalidates the cache again.
      await service.deleteVideoGenerationPart(secondAssistant.id);
      ids = service.getVideoTurnMessageIds(first.conversationId);
      expect(ids.assistantMessageIds, <String>{first.assistantId});
      expect(ids.userMessageIds, <String>{first.userId});

      // The storage-based (cross-conversation) variant matches.
      final fromStorage = await service.getVideoTurnMessageIdsFromStorage(
        first.conversationId,
      );
      expect(fromStorage.allIds, ids.allIds);
    },
  );

  test(
    'referencedVideoPaths collects metadata and result content paths',
    () async {
      final turn = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: turn.assistantId,
        userId: turn.userId,
        state: VideoJobState.succeeded,
        content: jsonEncode(<String, dynamic>{
          'path': '/videos/content.mp4',
          'posterPath': '/videos/content.poster.jpg',
        }),
        resultPath: '/videos/meta.mp4',
        posterPath: '/videos/meta.poster.jpg',
      );
      expect(await service.referencedVideoPaths(), <String>{
        '/videos/meta.mp4',
        '/videos/meta.poster.jpg',
        '/videos/content.mp4',
        '/videos/content.poster.jpg',
      });
    },
  );

  test('deleting the conversation removes its video parts', () async {
    final turn = await _addTurn(service);
    await _upsertPart(
      service,
      assistantId: turn.assistantId,
      userId: turn.userId,
      state: VideoJobState.running,
      taskId: 't1',
    );
    await service.deleteConversation(turn.conversationId);
    expect(await service.listPendingVideoGenerationParts(), isEmpty);
    expect(
      await service.videoGenerationPartsForConversation(turn.conversationId),
      isEmpty,
    );
  });

  test(
    'ChatMessage list from storage keeps empty assistant containers',
    () async {
      final turn = await _addTurn(service);
      await _upsertPart(
        service,
        assistantId: turn.assistantId,
        userId: turn.userId,
        state: VideoJobState.localQueued,
      );
      final messages = service.getMessages(turn.conversationId);
      expect(messages, hasLength(2));
      final assistant = messages.firstWhere((m) => m.role == 'assistant');
      expect(assistant.content, '');
      expect(assistant.id, turn.assistantId);
      final user = messages.firstWhere((m) => m.role == 'user');
      expect(user.content, 'a cat');
      expect(user, isA<ChatMessage>());
    },
  );
}
