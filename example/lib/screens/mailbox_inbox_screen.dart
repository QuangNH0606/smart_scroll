import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

class EmailMessage {
  final String id;
  final String sender;
  final String subject;
  final String preview;
  final String time;
  final bool isUnread;
  final Color avatarColor;

  const EmailMessage({
    required this.id,
    required this.sender,
    required this.subject,
    required this.preview,
    required this.time,
    required this.isUnread,
    required this.avatarColor,
  });
}

class MailboxInboxScreen extends StatefulWidget {
  const MailboxInboxScreen({super.key});

  @override
  State<MailboxInboxScreen> createState() => _MailboxInboxScreenState();
}

class _MailboxInboxScreenState extends State<MailboxInboxScreen> {
  final RefreshController _refreshController = RefreshController();

  List<EmailMessage> _emails = [
    const EmailMessage(
      id: '1',
      sender: 'GitHub Security',
      subject: '[Security Alert] Personal access token expiration',
      preview:
          'Your personal access token "Mobile-CI-Deploy" will expire in 3 days. Please review...',
      time: '10:42 AM',
      isUnread: true,
      avatarColor: Color(0xFF334155),
    ),
    const EmailMessage(
      id: '2',
      sender: 'Stripe Payments',
      subject: 'Monthly payout transferred to your account',
      preview:
          'We have initiated a payout of \$14,250.00 USD to your nominated bank ending in 4128...',
      time: '09:15 AM',
      isUnread: true,
      avatarColor: Color(0xFF0284C7),
    ),
    const EmailMessage(
      id: '3',
      sender: 'Linear App',
      subject: 'Sarah commented on [FE-4092] Optimize scroll FPS',
      preview:
          'I verified the 1.1.0 release branch on iPhone 16 Pro Max. Frame times dropped below 8ms...',
      time: 'Yesterday',
      isUnread: false,
      avatarColor: Color(0xFF6366F1),
    ),
    const EmailMessage(
      id: '4',
      sender: 'App Store Connect',
      subject: 'Your build for SmartScroll Studio (1.1.0) is ready to test',
      preview:
          'TestFlight build 1.1.0 (42) has successfully completed processing and is available...',
      time: 'Yesterday',
      isUnread: false,
      avatarColor: Color(0xFF059669),
    ),
    const EmailMessage(
      id: '5',
      sender: 'AWS CloudWatch',
      subject: 'ALARM: "API-Latency-P99" returned to OK',
      preview:
          'CloudWatch Alarm State Change: State changed from ALARM to OK at 2026-09-03T08:12...',
      time: 'Sep 2',
      isUnread: false,
      avatarColor: Color(0xFFD97706),
    ),
  ];

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;

    setState(() {
      _emails.insert(
        0,
        EmailMessage(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          sender: 'Google DeepMind',
          subject: 'New release: Antigravity Autonomous Systems',
          preview:
              'Check out the breakthrough benchmarks and architectural workflows in version 2.4...',
          time: 'Just now',
          isUnread: true,
          avatarColor: const Color(0xFFE11D48),
        ),
      );
    });
    _refreshController.refreshCompleted();
  }

  Future<void> _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;

    final start = _emails.length;
    setState(() {
      _emails.addAll([
        EmailMessage(
          id: 'old_${start + 1}',
          sender: 'Figma Team',
          subject: 'Weekly design system digest for your workspace',
          preview:
              'Discover the new design token variables and micro-animation specs for Q3...',
          time: 'Aug 28',
          isUnread: false,
          avatarColor: const Color(0xFF8B5CF6),
        ),
        EmailMessage(
          id: 'old_${start + 2}',
          sender: 'Tailscale Admin',
          subject: 'New machine connected to your tailnet',
          preview:
              'A new node "mac-pro-studio" was authenticated to your private mesh VPN...',
          time: 'Aug 26',
          isUnread: false,
          avatarColor: const Color(0xFF475569),
        ),
      ]);
    });
    _refreshController.loadComplete();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF141417) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF27272A) : const Color(0xFFE2E8F0);
    final secondaryText =
        isDark ? const Color(0xFFA1A1AA) : const Color(0xFF64748B);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inbox (Swipe + Scroll)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.mark_email_read_outlined),
            tooltip: 'Mark All Read',
            onPressed: () {
              setState(() {
                _emails = _emails.map((e) {
                  return EmailMessage(
                    id: e.id,
                    sender: e.sender,
                    subject: e.subject,
                    preview: e.preview,
                    time: e.time,
                    isUnread: false,
                    avatarColor: e.avatarColor,
                  );
                }).toList();
              });
            },
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Gesture separation info banner
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFDBEAFE),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.touch_app_outlined,
                      size: 18, color: Color(0xFF0284C7)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Swipe left to DELETE or swipe right to ARCHIVE. SmartScroll cleanly isolates horizontal gestures from vertical pull-to-refresh.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: isDark
                            ? const Color(0xFFE2E8F0)
                            : const Color(0xFF1E3A8A),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // SmartScroll email list
            Expanded(
              child: SmartScroll(
                controller: _refreshController,
                enablePullDown: true,
                enablePullUp: _emails.isNotEmpty,
                isEmpty: _emails.isEmpty,
                emptyBuilder: (_) => Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.done_all_rounded,
                          size: 42, color: secondaryText),
                      const SizedBox(height: 10),
                      const Text(
                        'Inbox Zero',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pull down anytime to check for new messages.',
                        style: TextStyle(fontSize: 13, color: secondaryText),
                      ),
                    ],
                  ),
                ),
                header: PlatformHeader(),
                footer: const ClassicFooter(
                  loadingText: 'Loading archived messages...',
                ),
                onRefresh: _onRefresh,
                onLoading: _onLoading,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _emails.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final email = _emails[index];

                    return Dismissible(
                      key: Key(email.id),
                      direction: DismissDirection.horizontal,
                      background: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0284C7),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.centerLeft,
                        child: const Row(
                          children: [
                            Icon(Icons.archive_outlined,
                                color: Colors.white, size: 22),
                            SizedBox(width: 8),
                            Text('Archive',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                      secondaryBackground: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.centerRight,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text('Delete',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)),
                            SizedBox(width: 8),
                            Icon(Icons.delete_outline,
                                color: Colors.white, size: 22),
                          ],
                        ),
                      ),
                      onDismissed: (direction) {
                        final removed = _emails[index];
                        setState(() {
                          _emails.removeAt(index);
                        });
                        ScaffoldMessenger.of(context).clearSnackBars();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              direction == DismissDirection.startToEnd
                                  ? 'Archived "${removed.sender}"'
                                  : 'Deleted "${removed.sender}"',
                            ),
                            duration: const Duration(seconds: 2),
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: () {
                                if (!mounted) return;
                                setState(() {
                                  _emails.insert(
                                    index.clamp(0, _emails.length),
                                    removed,
                                  );
                                });
                              },
                            ),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color:
                                    email.avatarColor.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                email.sender[0],
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: email.avatarColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      if (email.isUnread) ...[
                                        Container(
                                          width: 8,
                                          height: 8,
                                          margin:
                                              const EdgeInsets.only(right: 6),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF0284C7),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ],
                                      Expanded(
                                        child: Text(
                                          email.sender,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: email.isUnread
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        email.time,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: email.isUnread
                                              ? const Color(0xFF0284C7)
                                              : secondaryText,
                                          fontWeight: email.isUnread
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    email.subject,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: email.isUnread
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    email.preview,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.3,
                                      color: secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
