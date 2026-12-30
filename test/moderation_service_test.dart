import 'package:flutter_firebase_chat_moderation/models/message.dart';
import 'package:flutter_firebase_chat_moderation/services/moderation_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = ModerationService(baseUrl: 'http://localhost:8000');

  group('actionFor', () {
    test('confident threat is blocked', () {
      expect(service.actionFor(ToxicityLabel.threat, 0.95),
          ModerationAction.block);
    });

    test('uncertain threat defers to human review', () {
      expect(service.actionFor(ToxicityLabel.threat, 0.65),
          ModerationAction.review);
    });

    test('confident abusive warns the sender', () {
      expect(service.actionFor(ToxicityLabel.abusive, 0.85),
          ModerationAction.warn);
    });

    test('confident normal is allowed', () {
      expect(service.actionFor(ToxicityLabel.normal, 0.99),
          ModerationAction.allow);
    });

    test('low confidence always defers, whatever the label', () {
      for (final label in ToxicityLabel.values) {
        expect(service.actionFor(label, 0.40), ModerationAction.review);
      }
    });

    test('unknown label defers to human review', () {
      expect(service.actionFor(ToxicityLabel.unknown, 0.99),
          ModerationAction.review);
    });
  });

  test('unavailable moderation fails safe to review', () {
    const result = ModerationResult.unavailable();
    expect(result.action, ModerationAction.review);
  });
}
