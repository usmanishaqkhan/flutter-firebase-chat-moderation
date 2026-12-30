import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/message.dart';

/// Client for the AI moderation API.
///
/// Expected backend contract (see the `modchat-toxicity-classifier` repo):
///   POST {baseUrl}/moderate   { "text": "..." }
///   -> 200 { "label": "normal|abusive|swear|threat",
///            "confidence": 0.0-1.0 }
///
/// The client maps label + confidence to an action itself, so thresholds
/// can be tuned without redeploying the model:
///
///   threat,  conf >= blockThreshold  -> block
///   abusive/swear, conf >= warnThreshold -> warn (sender confirms)
///   any label, conf < reviewThreshold    -> review (human moderator)
///   otherwise                            -> allow
///
/// Selective prediction in practice: the model only auto-acts when it is
/// confident; everything else defers to a human.
class ModerationService {
  final String baseUrl;
  final http.Client _client;
  final double blockThreshold;
  final double warnThreshold;
  final double reviewThreshold;

  ModerationService({
    required this.baseUrl,
    http.Client? client,
    this.blockThreshold = 0.80,
    this.warnThreshold = 0.70,
    this.reviewThreshold = 0.60,
  }) : _client = client ?? http.Client();

  /// Pure mapping, separated for unit testing.
  ModerationAction actionFor(ToxicityLabel label, double confidence) {
    if (confidence < reviewThreshold) return ModerationAction.review;
    switch (label) {
      case ToxicityLabel.threat:
        return confidence >= blockThreshold
            ? ModerationAction.block
            : ModerationAction.review;
      case ToxicityLabel.abusive:
      case ToxicityLabel.swear:
        return confidence >= warnThreshold
            ? ModerationAction.warn
            : ModerationAction.allow;
      case ToxicityLabel.normal:
        return ModerationAction.allow;
      case ToxicityLabel.unknown:
        return ModerationAction.review;
    }
  }

  /// Check a message. Never throws: on any failure the result is
  /// [ModerationResult.unavailable] (hold for human review), because a
  /// moderation outage must not silently become "deliver everything".
  Future<ModerationResult> check(String text) async {
    try {
      final response = await _client
          .post(
            Uri.parse('$baseUrl/moderate'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'text': text}),
          )
          .timeout(const Duration(seconds: 5));
      if (response.statusCode != 200) {
        return const ModerationResult.unavailable();
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final label = toxicityLabelFromString(data['label'] as String?);
      final confidence = (data['confidence'] as num?)?.toDouble() ?? 0.0;
      return ModerationResult(
        label: label,
        confidence: confidence,
        action: actionFor(label, confidence),
      );
    } catch (_) {
      return const ModerationResult.unavailable();
    }
  }
}
