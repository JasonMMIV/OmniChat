/// Lifecycle of a manual context checkpoint (docs/manual_compression_plan.md).
///
/// A conversation has at most one `active` checkpoint. Re-compressing either
/// supersedes the previous snapshot (`progressive`) or replaces a rejected one
/// (`recompress`); revoking restores the transcript and keeps an auditable
/// `revoked` row so the user can undo the revocation.
enum ContextCheckpointStatus {
  active('active'),
  revoked('revoked'),
  superseded('superseded');

  const ContextCheckpointStatus(this.dbValue);

  final String dbValue;

  static ContextCheckpointStatus fromDbValue(String? value) {
    switch (value) {
      case 'active':
        return ContextCheckpointStatus.active;
      case 'superseded':
        return ContextCheckpointStatus.superseded;
      case 'revoked':
      default:
        return ContextCheckpointStatus.revoked;
    }
  }
}

/// Why an `active` checkpoint stopped being active. Stored on the *old*
/// checkpoint so the revocation path knows whether restoring it is safe.
///
/// * [progressive] — a newer manual summary extended this one. Revoking the
///   newer checkpoint restores this one so compression can be undone layer by
///   layer.
/// * [recompress] — the user deliberately re-compressed the same range
///   because the summary was unsatisfactory. Revoking the newer checkpoint
///   must NOT resurrect the rejected summary; it falls back to raw history.
enum ContextCheckpointSupersedeReason {
  progressive('progressive'),
  recompress('recompress');

  const ContextCheckpointSupersedeReason(this.dbValue);

  final String dbValue;

  static ContextCheckpointSupersedeReason? fromDbValue(String? value) {
    switch (value) {
      case 'progressive':
        return ContextCheckpointSupersedeReason.progressive;
      case 'recompress':
        return ContextCheckpointSupersedeReason.recompress;
      default:
        return null;
    }
  }
}

/// A durable, editable summary of a contiguous range of a conversation.
///
/// Anchors are stable `groupId`s, never message ids: editing a message or
/// regenerating a version keeps the same group id, so the checkpoint keeps
/// applying. [sourceFingerprint] covers the collapsed message groups in
/// `[sourceStartGroupId..sourceEndGroupId]` (selected versions and content)
/// and is used only to detect a changed range at apply time — it never
/// locates the range.
class ContextCheckpoint {
  const ContextCheckpoint({
    required this.id,
    required this.conversationId,
    required this.summary,
    required this.originalSummary,
    required this.sourceStartGroupId,
    required this.sourceEndGroupId,
    required this.sourceFingerprint,
    required this.templateId,
    required this.createdAt,
    required this.updatedAt,
    this.keepFromGroupId,
    this.focus,
    this.modelProvider,
    this.modelId,
    this.sourceTokens = 0,
    this.summaryTokens = 0,
    this.status = ContextCheckpointStatus.active,
    this.supersedesId,
    this.supersedeReason,
  });

  final String id;
  final String conversationId;

  /// Currently effective / displayed summary. May have been edited by hand.
  final String summary;

  /// The model's first output, kept so the card can offer "restore original".
  final String originalSummary;

  /// Stable group id of the first message in the compressed range.
  final String sourceStartGroupId;

  /// Stable group id of the last message in the compressed range. This is the
  /// card's primary timeline anchor.
  final String sourceEndGroupId;

  /// Stable group id of the first retained (live) message; null when the whole
  /// visible history was compressed (`keepTurns == 0`).
  final String? keepFromGroupId;

  /// Hash of the collapsed groups/versions/content in the compressed range.
  final String sourceFingerprint;

  /// `general` / `code_agent` / `custom`.
  final String templateId;

  /// Optional per-run focus instruction supplied by the user.
  final String? focus;

  final String? modelProvider;
  final String? modelId;

  /// Estimated prompt tokens before/after compression.
  final int sourceTokens;
  final int summaryTokens;

  final ContextCheckpointStatus status;

  /// Id of the checkpoint this row superseded (if any).
  final String? supersedesId;

  /// Only meaningful for `superseded` rows. See
  /// [ContextCheckpointSupersedeReason].
  final ContextCheckpointSupersedeReason? supersedeReason;

  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isEdited => summary != originalSummary;

  bool get isActive => status == ContextCheckpointStatus.active;

  /// Whether the management UI should show this row.
  ///
  /// Superseded rows are retained for audit/restore-chain bookkeeping but are
  /// not directly manageable; active and revoked rows are.
  bool get isManageable =>
      isActive || status == ContextCheckpointStatus.revoked;

  bool get hasKeepRange => keepFromGroupId != null;

  ContextCheckpoint copyWith({
    String? id,
    String? conversationId,
    String? summary,
    String? originalSummary,
    String? sourceStartGroupId,
    String? sourceEndGroupId,
    String? sourceFingerprint,
    String? templateId,
    String? focus,
    String? modelProvider,
    String? modelId,
    int? sourceTokens,
    int? summaryTokens,
    ContextCheckpointStatus? status,
    String? supersedesId,
    ContextCheckpointSupersedeReason? supersedeReason,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool clearKeepFromGroupId = false,
    bool clearFocus = false,
    bool clearModel = false,
    bool clearSupersedes = false,
    bool clearSupersedeReason = false,
  }) {
    return ContextCheckpoint(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      summary: summary ?? this.summary,
      originalSummary: originalSummary ?? this.originalSummary,
      sourceStartGroupId: sourceStartGroupId ?? this.sourceStartGroupId,
      sourceEndGroupId: sourceEndGroupId ?? this.sourceEndGroupId,
      keepFromGroupId: clearKeepFromGroupId
          ? null
          : (keepFromGroupId ?? this.keepFromGroupId),
      sourceFingerprint: sourceFingerprint ?? this.sourceFingerprint,
      templateId: templateId ?? this.templateId,
      focus: clearFocus ? null : (focus ?? this.focus),
      modelProvider: clearModel ? null : (modelProvider ?? this.modelProvider),
      modelId: clearModel ? null : (modelId ?? this.modelId),
      sourceTokens: sourceTokens ?? this.sourceTokens,
      summaryTokens: summaryTokens ?? this.summaryTokens,
      status: status ?? this.status,
      supersedesId: clearSupersedes
          ? null
          : (supersedesId ?? this.supersedesId),
      supersedeReason: clearSupersedeReason
          ? null
          : (supersedeReason ?? this.supersedeReason),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'conversationId': conversationId,
    'summary': summary,
    'originalSummary': originalSummary,
    'sourceStartGroupId': sourceStartGroupId,
    'sourceEndGroupId': sourceEndGroupId,
    'keepFromGroupId': keepFromGroupId,
    'sourceFingerprint': sourceFingerprint,
    'templateId': templateId,
    'focus': focus,
    'modelProvider': modelProvider,
    'modelId': modelId,
    'sourceTokens': sourceTokens,
    'summaryTokens': summaryTokens,
    'status': status.dbValue,
    'supersedesId': supersedesId,
    'supersedeReason': supersedeReason?.dbValue,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'updatedAt': updatedAt.toUtc().toIso8601String(),
  };

  factory ContextCheckpoint.fromJson(Map<String, dynamic> json) {
    DateTime parseTime(Object? raw, DateTime fallback) {
      if (raw is String) {
        final parsed = DateTime.tryParse(raw);
        if (parsed != null) return parsed.toLocal();
      }
      if (raw is num) {
        return DateTime.fromMillisecondsSinceEpoch(raw.toInt());
      }
      return fallback;
    }

    final now = DateTime.now();
    final createdAt = parseTime(json['createdAt'], now);
    return ContextCheckpoint(
      id: (json['id'] ?? '').toString(),
      conversationId: (json['conversationId'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      originalSummary: (json['originalSummary'] ?? json['summary'] ?? '')
          .toString(),
      sourceStartGroupId: (json['sourceStartGroupId'] ?? '').toString(),
      sourceEndGroupId: (json['sourceEndGroupId'] ?? '').toString(),
      keepFromGroupId: _nonEmpty(json['keepFromGroupId']),
      sourceFingerprint: (json['sourceFingerprint'] ?? '').toString(),
      templateId: (json['templateId'] ?? 'general').toString(),
      focus: _nonEmpty(json['focus']),
      modelProvider: _nonEmpty(json['modelProvider']),
      modelId: _nonEmpty(json['modelId']),
      sourceTokens: _intValue(json['sourceTokens']),
      summaryTokens: _intValue(json['summaryTokens']),
      status: ContextCheckpointStatus.fromDbValue(json['status']?.toString()),
      supersedesId: _nonEmpty(json['supersedesId']),
      supersedeReason: ContextCheckpointSupersedeReason.fromDbValue(
        json['supersedeReason']?.toString(),
      ),
      createdAt: createdAt,
      updatedAt: parseTime(json['updatedAt'], createdAt),
    );
  }

  static String? _nonEmpty(Object? value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? null : text;
  }

  static int _intValue(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
