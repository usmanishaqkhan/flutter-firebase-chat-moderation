import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/message.dart';
import 'moderation_service.dart';

/// Outcome of attempting to send a message, for the UI to react to.
sealed class SendOutcome {
  const SendOutcome();
}

class Sent extends SendOutcome {
  const Sent();
}

class HeldForReview extends SendOutcome {
  const HeldForReview();
}

class Blocked extends SendOutcome {
  final ModerationResult result;
  const Blocked(this.result);
}

/// Sender should confirm first (warn action). Call [ChatService.send]
/// again with `confirmedAfterWarning: true` if they agree.
class NeedsConfirmation extends SendOutcome {
  final ModerationResult result;
  const NeedsConfirmation(this.result);
}

/// Firestore-backed chat with moderation enforced before delivery.
///
/// Firestore layout:
///   chats/{chatId}/messages/{messageId}
/// Held messages are written with status `pendingReview` and must be
/// filtered out of the recipient's view by security rules / queries;
/// only moderators (custom claim) should read them.
class ChatService {
  final FirebaseFirestore _firestore;
  final ModerationService _moderation;

  ChatService({
    required ModerationService moderation,
    FirebaseFirestore? firestore,
  })  : _moderation = moderation,
        _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _messages(String chatId) =>
      _firestore.collection('chats').doc(chatId).collection('messages');

  /// Messages visible to participants (excludes held/blocked ones).
  Stream<List<Message>> watchMessages(String chatId) {
    return _messages(chatId)
        .where('status', isEqualTo: MessageStatus.sent.name)
        .orderBy('sentAt')
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => Message.fromFirestore(doc.id, doc.data()))
            .toList());
  }

  Future<SendOutcome> send({
    required String chatId,
    required String senderId,
    required String text,
    bool confirmedAfterWarning = false,
  }) async {
    final result = await _moderation.check(text);

    switch (result.action) {
      case ModerationAction.block:
        // Not written to Firestore at all; sender is told why.
        return Blocked(result);
      case ModerationAction.warn:
        if (!confirmedAfterWarning) return NeedsConfirmation(result);
        break; // sender confirmed -> fall through and deliver
      case ModerationAction.review:
        await _write(chatId, senderId, text, result,
            status: MessageStatus.pendingReview);
        return const HeldForReview();
      case ModerationAction.allow:
        break;
    }

    await _write(chatId, senderId, text, result,
        status: MessageStatus.sent);
    return const Sent();
  }

  Future<void> _write(
    String chatId,
    String senderId,
    String text,
    ModerationResult result, {
    required MessageStatus status,
  }) async {
    final message = Message(
      id: '', // Firestore assigns the id
      senderId: senderId,
      text: text,
      sentAt: DateTime.now(),
      status: status,
      moderationLabel: result.label,
      moderationConfidence: result.confidence,
    );
    await _messages(chatId).add(message.toFirestore());
  }
}
