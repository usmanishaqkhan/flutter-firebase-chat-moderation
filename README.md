# Flutter + Firebase Chat with AI Moderation

A Flutter messaging app structure where every outgoing message is checked
by an AI moderation API before it is delivered — the client-side half of
my final-year project **MODCHAT**.

> **Portfolio note (honest labelling):** This is a **portfolio
> reconstruction** inspired by MODCHAT (Flutter / Firebase / Python
> AI-moderated messaging; my contribution was the DistilBERT four-class
> toxicity classifier — normal / abusive / swear / threat — at 94.86%
> accuracy, 0.88 macro F1, 0.95 threat recall). This repo contains clean,
> newly written client code showing the architecture and moderation
> integration points. It contains **no real credentials, no Firebase
> project keys, and no production data**, and it is not the original
> submitted project code. The moderation backend itself lives in the
> companion repo `modchat-toxicity-classifier`.

## How moderation works here

```
User types message
      │
      ▼
ModerationService.check(text) ──► POST /moderate { "text": ... }
      │                              returns { label, confidence,
      │                                        action: allow|warn|block|review }
      ├─ allow  ─► write to Firestore, message delivered
      ├─ warn   ─► sender sees "this may be abusive, send anyway?" dialog
      ├─ block  ─► message not sent, sender told why (threat class)
      └─ review ─► held with status `pendingReview` for a human moderator
                    (selective prediction: low-confidence cases defer)
```

Design choices worth noting:

- **Fail-safe, not fail-open:** if the moderation API is unreachable, the
  message is queued as `pendingReview` instead of being delivered
  unchecked (see `ModerationService`).
- **Confidence-aware:** the API returns a confidence score; low-confidence
  predictions defer to human review rather than auto-blocking — the same
  selective-prediction idea as my `ml-model-monitoring` repo.
- **No secrets in the repo:** Firebase config is generated locally with
  FlutterFire CLI (`firebase_options.dart` is git-ignored), and the
  moderation API base URL comes from `--dart-define`.

## Project structure

```
lib/
  main.dart                        # app entry, Firebase init placeholder
  models/
    message.dart                   # Message + ModerationResult models
  services/
    moderation_service.dart        # moderation API client (allow/warn/block/review)
    chat_service.dart              # Firestore chat read/write abstraction
  screens/
    chat_screen.dart               # chat UI wired to moderation flow
  widgets/
    message_bubble.dart            # bubble incl. held/flagged states
test/
  moderation_service_test.dart     # unit tests for action mapping
```

## Running it (your own Firebase project required)

```bash
flutter pub get
dart pub global activate flutterfire_cli
flutterfire configure            # generates lib/firebase_options.dart (git-ignored)
flutter run --dart-define=MODERATION_API_URL=https://your-api.example.com
```

Without a moderation backend, point `MODERATION_API_URL` at any endpoint
that accepts `POST {"text": "..."}` and returns
`{"label": "normal|abusive|swear|threat", "confidence": 0.0-1.0}` —
the client maps label + confidence to allow/warn/block/review itself.

## Tests

```bash
flutter test
```

## Author

Usman Ishaq — BS Computer Science, COMSATS Abbottabad (CGPA 3.93/4.00),
Silver Campus & Bronze Institute Medalist. Flutter/Dart, Firebase,
FastAPI/Laravel backends, PyTorch NLP.
LinkedIn: https://www.linkedin.com/in/usman-ishaq-43179b255/
