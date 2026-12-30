/// Data models for chat messages and moderation decisions.

/// What the moderation layer decided about a message.
enum ModerationAction {
  /// Deliver normally.
  allow,

  /// Ask the sender to confirm before sending (e.g. likely abusive).
  warn,

  /// Do not deliver (e.g. threat class, high confidence).
  block,

  /// Hold for a human moderator (low model confidence, or API down).
  review,
}

/// Toxicity classes predicted by the MODCHAT DistilBERT classifier.
enum ToxicityLabel { normal, abusive, swear, threat, unknown }

ToxicityLabel toxicityLabelFromString(String? value) {
  switch (value) {
    case 'normal':
      return ToxicityLabel.normal;
    case 'abusive':
      return ToxicityLabel.abusive;
    case 'swear':
      return ToxicityLabel.swear;
    case 'threat':
      return ToxicityLabel.threat;
    default:
      return ToxicityLabel.unknown;
  }
}

class ModerationResult {
  final ToxicityLabel label;
  final double confidence; // 0.0 - 1.0
  final ModerationAction action;

  const ModerationResult({
    required this.label,
    required this.confidence,
    required this.action,
  });

  /// Fail-safe default used when the moderation API cannot be reached:
  /// hold the message for human review instead of delivering unchecked.
  const ModerationResult.unavailable()
      : label = ToxicityLabel.unknown,
        confidence = 0.0,
        action = ModerationAction.review;

  @override
  String toString() =>
      'ModerationResult(label: $label, confidence: $confidence, '
      'action: $action)';
}

enum MessageStatus { sent, pendingReview, blocked }

class Message {
  final String id;
  final String senderId;
  final String text;
  final DateTime sentAt;
  final MessageStatus status;
  final ToxicityLabel? moderationLabel;
  final double? moderationConfidence;

  const Message({
    required this.id,
    required this.senderId,
    required this.text,
    required this.sentAt,
    this.status = MessageStatus.sent,
    this.moderationLabel,
    this.moderationConfidence,
  });

  Map<String, dynamic> toFirestore() => {
        'senderId': senderId,
        'text': text,
        'sentAt': sentAt.toIso8601String(),
        'status': status.name,
        'moderationLabel': moderationLabel?.name,
        'moderationConfidence': moderationConfidence,
      };

  factory Message.fromFirestore(String id, Map<String, dynamic> data) {
    return Message(
      id: id,
      senderId: data['senderId'] as String? ?? '',
      text: data['text'] as String? ?? '',
      sentAt: DateTime.tryParse(data['sentAt'] as String? ?? '') ??
          DateTime.now(),
      status: MessageStatus.values.firstWhere(
        (s) => s.name == data['status'],
        orElse: () => MessageStatus.sent,
      ),
      moderationLabel:
          toxicityLabelFromString(data['moderationLabel'] as String?),
      moderationConfidence:
          (data['moderationConfidence'] as num?)?.toDouble(),
    );
  }
}
