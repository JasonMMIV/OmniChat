// Backend-neutral row view of a `message_parts(kind='video_generation')` row
// joined with its message/conversation facts (used by startup resume and
// backup export without exposing Drift types).

class StoredVideoPart {
  const StoredVideoPart({
    required this.partId,
    required this.messageId,
    required this.conversationId,
    required this.messageRole,
    required this.messageOrdinal,
    required this.ordinal,
    required this.status,
    required this.argumentsJson,
    required this.metadataJson,
    required this.content,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final int partId;
  final String messageId;
  final String conversationId;
  final String messageRole;
  final int messageOrdinal;
  final int ordinal;
  final String status;
  final String? argumentsJson;
  final String? metadataJson;
  final String? content;
  final int createdAtMs;
  final int updatedAtMs;
}
