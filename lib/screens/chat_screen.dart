import 'package:flutter/material.dart';

import '../models/message.dart';
import '../services/chat_service.dart';
import '../widgets/message_bubble.dart';

/// Chat screen wired to the moderation flow:
/// allow -> delivered, warn -> confirm dialog, block -> explanation,
/// review -> "held for moderator" notice.
class ChatScreen extends StatefulWidget {
  final String chatId;
  final String currentUserId;
  final ChatService chatService;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.currentUserId,
    required this.chatService,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send({bool confirmedAfterWarning = false}) async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);

    final outcome = await widget.chatService.send(
      chatId: widget.chatId,
      senderId: widget.currentUserId,
      text: text,
      confirmedAfterWarning: confirmedAfterWarning,
    );

    if (!mounted) return;
    setState(() => _sending = false);

    switch (outcome) {
      case Sent():
        _controller.clear();
      case HeldForReview():
        _controller.clear();
        _showNotice('Message held for moderator review before delivery.');
      case Blocked():
        _showNotice(
          'This message was blocked because it was classified as a threat. '
          'Please rephrase it.',
        );
      case NeedsConfirmation():
        final sendAnyway = await _confirmSendAnyway();
        if (sendAnyway) {
          await _send(confirmedAfterWarning: true);
        }
    }
  }

  Future<bool> _confirmSendAnyway() async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Check your message'),
        content: const Text(
          'This message may contain abusive language. '
          'Are you sure you want to send it?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Edit message'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send anyway'),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  void _showNotice(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('MODCHAT')),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<Message>>(
              stream: widget.chatService.watchMessages(widget.chatId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(child: Text('Could not load messages.'));
                }
                final messages = snapshot.data ?? [];
                if (messages.isEmpty) {
                  return const Center(child: Text('No messages yet.'));
                }
                return ListView.builder(
                  itemCount: messages.length,
                  itemBuilder: (context, i) => MessageBubble(
                    message: messages[i],
                    isMine: messages[i].senderId == widget.currentUserId,
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: const InputDecoration(
                        hintText: 'Type a message…',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
