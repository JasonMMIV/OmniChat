import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:OmniChat/core/services/chat/storage/message_part_codec.dart';
import 'package:OmniChat/core/services/video/video_backup_codec.dart';
import 'package:OmniChat/core/services/video/video_model_capabilities.dart';

Map<String, dynamic> _entry(
  VideoJobState state, {
  String? content,
  String userMessageId = 'u1',
}) {
  final meta = VideoGenerationJobMetadata(
    jobId: 'j1',
    jobState: state,
    providerKey: 'ark',
    modelId: 'seedance-2-5',
    userMessageId: userMessageId,
    createdAtMs: 1000,
    updatedAtMs: 2000,
    taskId: 't-1',
    resultPath: '/videos/vid_1.mp4',
    posterPath: '/videos/vid_1.poster.jpg',
  );
  return <String, dynamic>{
    'status': videoPartStatusForState(state),
    'argumentsJson': jsonEncode(<String, dynamic>{
      'prompt': 'a cat',
      'providerKey': 'ark',
      'modelId': 'seedance-2-5',
    }),
    'metadataJson': jsonEncode(meta.toJson()),
    'content': content,
    'createdAtMs': 1000,
    'updatedAtMs': 2000,
  };
}

void main() {
  test(
    'non-terminal pending job becomes interrupted with restored_interrupted',
    () {
      final out = normalizeVideoGenerationBackupEntry(
        messageId: 'a1',
        raw: _entry(VideoJobState.running),
        nowMs: 5000,
      );
      expect(out, isNotNull);
      expect(out!['status'], kPartStatusInterrupted);
      final meta = VideoGenerationJobMetadata.fromJson(
        decodeJsonMap(out['metadataJson']),
        fallbackMessageId: 'a1',
        fallbackJobId: 'j1',
      );
      expect(meta.jobState, VideoJobState.interrupted);
      expect(meta.error?.code, 'restored_interrupted');
      expect(meta.taskId, 't-1');
      expect(out['content'], isNull);
    },
  );

  test('completed entry keeps result content', () {
    final result = jsonEncode(<String, dynamic>{
      'path': '/videos/vid_1.mp4',
      'posterPath': '/videos/vid_1.poster.jpg',
    });
    final out = normalizeVideoGenerationBackupEntry(
      messageId: 'a1',
      raw: _entry(VideoJobState.succeeded, content: result),
      nowMs: 5000,
    );
    expect(out!['status'], kPartStatusCompleted);
    expect(out['content'], result);
  });

  test('completed entry with empty content degrades to interrupted', () {
    final out = normalizeVideoGenerationBackupEntry(
      messageId: 'a1',
      raw: _entry(VideoJobState.succeeded),
      nowMs: 5000,
    );
    expect(out!['status'], kPartStatusInterrupted);
    final meta = VideoGenerationJobMetadata.fromJson(
      decodeJsonMap(out['metadataJson']),
      fallbackMessageId: 'a1',
      fallbackJobId: 'j1',
    );
    expect(meta.jobState, VideoJobState.interrupted);
    expect(meta.error?.code, 'restored_interrupted');
  });

  test('malformed non-map entry is discarded', () {
    expect(
      normalizeVideoGenerationBackupEntry(messageId: 'a1', raw: 'oops'),
      isNull,
    );
  });

  test('extracts userMessageId and referenced local paths', () {
    final entry = normalizeVideoGenerationBackupEntry(
      messageId: 'a1',
      raw: _entry(VideoJobState.running, userMessageId: 'u9'),
    )!;
    expect(userMessageIdOfVideoEntry(entry), 'u9');
    final paths = videoResultPathsFromEntry(entry);
    expect(paths, contains('/videos/vid_1.mp4'));
    expect(paths, contains('/videos/vid_1.poster.jpg'));
  });
}
