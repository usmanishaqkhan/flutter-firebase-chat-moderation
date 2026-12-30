import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'screens/chat_screen.dart';
import 'services/chat_service.dart';
import 'services/moderation_service.dart';

// NOTE: `firebase_options.dart` is generated locally by
// `flutterfire configure` against YOUR Firebase project and is
// git-ignored. No real project keys are committed in this repo.
// import 'firebase_options.dart';

/// Moderation API base URL, injected at build/run time:
///   flutter run --dart-define=MODERATION_API_URL=https://your-api.example.com
const moderationApiUrl = String.fromEnvironment(
  'MODERATION_API_URL',
  defaultValue: 'http://localhost:8000',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    // options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const ModChatApp());
}

class ModChatApp extends StatelessWidget {
  const ModChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    final chatService = ChatService(
      moderation: ModerationService(baseUrl: moderationApiUrl),
    );
    return MaterialApp(
      title: 'MODCHAT',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      // Demo wiring: replace chatId/currentUserId with real auth state
      // (e.g. FirebaseAuth.instance.currentUser) in a full app.
      home: ChatScreen(
        chatId: 'demo-chat',
        currentUserId: 'demo-user',
        chatService: chatService,
      ),
    );
  }
}
