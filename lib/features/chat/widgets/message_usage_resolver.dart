import '../../../core/models/chat_message.dart';
import '../../../core/models/message_usage.dart';

/// Shared usage-panel entry resolver used by the stats line and More sheet.
///
/// Returns the persisted usage metadata when present; otherwise, for legacy
/// assistant messages that only have token columns, returns a transient
/// `legacyMissingUsage` snapshot (never written back to storage).
MessageUsage? resolveMessageUsage(ChatMessage message) {
  final meta = message.usageMeta;
  if (meta != null) return meta;
  if (message.role != 'assistant') return null;
  return MessageUsage.legacyFromMessage(message);
}
