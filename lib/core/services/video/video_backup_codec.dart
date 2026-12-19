// Normalization rules for `videoGenerations` in `chats.json`.
//
// Shared by the logical DataSync export/import and the staging database
// restorer so both apply the same rule: any non-terminal job becomes
// `interrupted` with error `restored_interrupted`; terminal states are kept and
// `completed` keeps its result JSON. The remote taskId is retained for
// diagnostics only and never auto-queried after restore.

import 'dart:convert';

import '../chat/storage/message_part_codec.dart';
import 'video_model_capabilities.dart';

const String kVideoGenerationsBackupKey = 'videoGenerations';

int _intOf(Object? raw, int fallback) {
  if (raw is num) return raw.toInt();
  return int.tryParse('${raw ?? ''}') ?? fallback;
}

/// Normalizes one exported/imported video part entry. Returns null when the
/// entry is malformed enough to discard.
Map<String, dynamic>? normalizeVideoGenerationBackupEntry({
  required String messageId,
  required Object? raw,
  int? nowMs,
}) {
  if (raw is! Map) return null;
  final map = raw.map((k, v) => MapEntry(k.toString(), v));
  final argumentsRaw =
      map['argumentsJson'] ?? map['arguments_json'] ?? map['arguments'];
  final metadataRaw =
      map['metadataJson'] ?? map['metadata_json'] ?? map['metadata'];
  final contentRaw = map['content'];
  final createdAtMs = _intOf(map['createdAtMs'] ?? map['created_at_ms'], 0);
  final updatedAtMs = _intOf(map['updatedAtMs'] ?? map['updated_at_ms'], 0);
  final argumentsJson = argumentsRaw is String
      ? argumentsRaw
      : (argumentsRaw == null ? '{}' : jsonEncode(argumentsRaw));
  final metadataJson = metadataRaw is String
      ? metadataRaw
      : (metadataRaw == null ? '{}' : jsonEncode(metadataRaw));
  final metaMap = decodeJsonMap(metadataJson);
  final meta = VideoGenerationJobMetadata.fromJson(
    metaMap,
    fallbackMessageId: messageId,
    fallbackJobId: 'job_$messageId',
  );
  final state = meta.jobState;
  VideoJobState outState = state.isTerminal ? state : VideoJobState.interrupted;
  VideoGenerationJobMetadata outMeta = meta;
  int outUpdatedAt = updatedAtMs == 0 ? meta.updatedAtMs : updatedAtMs;
  int outCreatedAt = createdAtMs == 0 ? meta.createdAtMs : createdAtMs;
  if (outState == VideoJobState.interrupted &&
      state != VideoJobState.interrupted) {
    final stamp = nowMs ?? outUpdatedAt;
    outMeta = meta.copyWith(
      jobState: VideoJobState.interrupted,
      updatedAtMs: stamp,
      error: const VideoGenerationError(
        code: 'restored_interrupted',
        retryable: false,
      ),
    );
    if (outUpdatedAt == 0) outUpdatedAt = stamp;
  }
  String? outContent;
  if (outState == VideoJobState.succeeded) {
    final text = contentRaw is String
        ? contentRaw
        : (contentRaw == null ? null : jsonEncode(contentRaw));
    if (text == null || text.trim().isEmpty) {
      // A completed part without result JSON cannot satisfy the storage
      // constraint; degrade it to interrupted instead of losing the prompt.
      outState = VideoJobState.interrupted;
      outMeta = outMeta.copyWith(
        jobState: VideoJobState.interrupted,
        updatedAtMs: nowMs ?? outUpdatedAt,
        error: const VideoGenerationError(
          code: 'restored_interrupted',
          retryable: false,
        ),
      );
      outContent = null;
    } else {
      outContent = text;
    }
  }
  // meta.jobState is authoritative. A pending row can never be exported or
  // restored as pending; any interrupted row without a code gets the restore
  // code so the card shows "not submitted, regenerate".
  if (outState != VideoJobState.succeeded && outState.isActive) {
    outState = VideoJobState.interrupted;
    outMeta = outMeta.copyWith(
      jobState: VideoJobState.interrupted,
      error: const VideoGenerationError(
        code: 'restored_interrupted',
        retryable: false,
      ),
    );
  } else if (outState == VideoJobState.interrupted && outMeta.error == null) {
    outMeta = outMeta.copyWith(
      error: const VideoGenerationError(
        code: 'restored_interrupted',
        retryable: false,
      ),
    );
  }
  return <String, dynamic>{
    'status': outState == VideoJobState.succeeded
        ? kPartStatusCompleted
        : kPartStatusInterrupted,
    'argumentsJson': argumentsJson,
    'metadataJson': jsonEncode(outMeta.toJson()),
    'content': outContent,
    'createdAtMs': outCreatedAt,
    'updatedAtMs': outUpdatedAt,
  };
}

/// Reads the user message id recorded in a normalized entry's metadata.
String userMessageIdOfVideoEntry(Map<String, dynamic> entry) {
  final meta = VideoGenerationJobMetadata.fromJson(
    decodeJsonMap(entry['metadataJson']?.toString()),
    fallbackMessageId: '',
    fallbackJobId: '',
  );
  return meta.userMessageId;
}

/// Extracts local video/poster paths referenced by an entry's metadata and
/// result content (used for orphan sweeps after overwrite restore).
Set<String> videoResultPathsFromEntry(Map<String, dynamic> entry) {
  final out = <String>{};
  final meta = VideoGenerationJobMetadata.fromJson(
    decodeJsonMap(entry['metadataJson']?.toString()),
    fallbackMessageId: '',
    fallbackJobId: '',
  );
  if (meta.resultPath != null && meta.resultPath!.trim().isNotEmpty) {
    out.add(meta.resultPath!.trim());
  }
  if (meta.posterPath != null && meta.posterPath!.trim().isNotEmpty) {
    out.add(meta.posterPath!.trim());
  }
  final rawResult = decodeJsonValue(entry['content']);
  final result = VideoGenerationResult.tryFromJson(rawResult);
  if (result != null) {
    if (result.path.trim().isNotEmpty) out.add(result.path.trim());
    if (result.posterPath != null && result.posterPath!.trim().isNotEmpty) {
      out.add(result.posterPath!.trim());
    }
  }
  return out;
}
