import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

import '../theme/glass_widgets.dart';

class ChatMessage {
  final int id;
  final String text;
  final bool isMe;
  final String time;

  ChatMessage({
    required this.id,
    required this.text,
    required this.isMe,
    required this.time,
  });
}

class ChatBidirectionalScreen extends StatefulWidget {
  const ChatBidirectionalScreen({super.key});

  @override
  State<ChatBidirectionalScreen> createState() =>
      _ChatBidirectionalScreenState();
}

class _ChatBidirectionalScreenState extends State<ChatBidirectionalScreen> {
  /// Older messages growing upward from the center anchor (0.0px jump on prepend!).
  final List<ChatMessage> _olderMessages = [];

  /// Initial & newer messages growing downward from the center anchor.
  final List<ChatMessage> _newerMessages = [
    ChatMessage(
      id: 1,
      text:
          'Hey team! Does SmartScroll 1.1 eliminate viewport jumps when prepending older messages?',
      isMe: false,
      time: '10:00',
    ),
    ChatMessage(
      id: 2,
      text:
          'Yes! SmartBidirectionalScroll uses Flutter\'s Dual-Sliver Center Anchor for an exact 0.0px shift.',
      isMe: true,
      time: '10:01',
    ),
    ChatMessage(
      id: 3,
      text:
          'Even with multi-line bubbles and dynamic heights, there\'s zero frame jitter?',
      isMe: false,
      time: '10:02',
    ),
    ChatMessage(
      id: 4,
      text:
          '100% accurate — no manual height measurement or jumpTo hacks required.',
      isMe: true,
      time: '10:03',
    ),
    ChatMessage(
      id: 5,
      text:
          'Pull down at the top to load OLDER history • Pull up at the bottom to load NEWER messages!',
      isMe: true,
      time: '10:04',
    ),
  ];

  int _oldestId = 1;
  int _newestId = 5;

  Future<void> _loadOlderMessages() async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return;
    setState(() {
      final int id1 = --_oldestId;
      final int id2 = --_oldestId;
      _olderMessages.addAll([
        ChatMessage(
          id: id1,
          text:
              'History message #$id1 (Zero-Jump Anchor preserves your exact reading position!)',
          isMe: id1.isEven,
          time: '09:${(59 + id1).clamp(10, 59)}',
        ),
        ChatMessage(
          id: id2,
          text:
              'Multi-line history message #$id2 demonstrating variable-height prepending with zero pixel shift.',
          isMe: id2.isEven,
          time: '09:${(58 + id2).clamp(10, 59)}',
        ),
      ]);
    });
  }

  Future<bool> _loadNewerMessages() async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    if (!mounted) return true;
    setState(() {
      final int id1 = ++_newestId;
      final int id2 = ++_newestId;
      _newerMessages.addAll([
        ChatMessage(
          id: id1,
          text: 'New message #$id1 arrived via the async pipeline',
          isMe: false,
          time: '10:${(id1).toString().padLeft(2, '0')}',
        ),
        ChatMessage(
          id: id2,
          text: 'New message #$id2 — smooth 120Hz append!',
          isMe: true,
          time: '10:${(id2).toString().padLeft(2, '0')}',
        ),
      ]);
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? const Color(0xFF949DAA) : const Color(0xFF5B6472);

    return GlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Bidirectional Chat'),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: GlassPanel(
                  borderRadius: 12,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pull top for older history (0.0px shift)  ·  Pull bottom for newer',
                          style: TextStyle(fontSize: 13.5, color: muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SmartBidirectionalScroll<ChatMessage>(
                  leadingItems: _olderMessages,
                  trailingItems: _newerMessages,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  footer: const PlatformFooter(
                    idleText: 'Pull up to load newer messages',
                    loadingText: 'Loading newer messages...',
                  ),
                  onAsyncLoadOlder: _loadOlderMessages,
                  onAsyncLoadNewer: _loadNewerMessages,
                  itemBuilder: (context, msg, _) => _buildChatBubble(msg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatBubble(ChatMessage msg) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0B0D12);
    final muted = isDark ? const Color(0xFF949DAA) : const Color(0xFF5B6472);

    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          child: GlassPanel(
            borderRadius: 16,
            elevated: msg.isMe,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment:
                  msg.isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Text(
                  msg.text,
                  style: TextStyle(
                    color: ink,
                    fontSize: 15.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  msg.time,
                  style: TextStyle(
                    color: muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
