import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

enum ScreenScenario { normal, networkError, emptyState }

class EmptyErrorRecoveryScreen extends StatefulWidget {
  const EmptyErrorRecoveryScreen({super.key});

  @override
  State<EmptyErrorRecoveryScreen> createState() =>
      _EmptyErrorRecoveryScreenState();
}

class _EmptyErrorRecoveryScreenState extends State<EmptyErrorRecoveryScreen> {
  final RefreshController _refreshController = RefreshController();
  ScreenScenario _scenario = ScreenScenario.normal;

  List<String> _notifications = [
    'Order #8942 has been dispatched',
    'New device sign-in from Safari on macOS',
    'Weekly analytics report is ready to view',
    'Payment method Visa ending in 4242 updated',
    'Security alert: Two-factor authentication enabled',
  ];

  @override
  void dispose() {
    _refreshController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;

    if (_scenario == ScreenScenario.networkError) {
      // Simulate failure state
      _refreshController.refreshFailed();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Server connection timed out (HTTP 504)'),
          backgroundColor: Color(0xFFEF4444),
          duration: Duration(seconds: 2),
        ),
      );
    } else if (_scenario == ScreenScenario.emptyState) {
      setState(() {
        _notifications = [];
      });
      _refreshController.refreshCompleted();
    } else {
      setState(() {
        _notifications = [
          'Order #8942 has been dispatched',
          'New device sign-in from Safari on macOS',
          'Weekly analytics report is ready to view',
          'Payment method Visa ending in 4242 updated',
          'Security alert: Two-factor authentication enabled',
          'Fresh notification: Welcome to SmartScroll v1.1.0',
        ];
      });
      _refreshController.refreshCompleted();
    }
  }

  Future<void> _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;

    if (_scenario == ScreenScenario.networkError) {
      _refreshController.loadFailed();
    } else {
      setState(() {
        _notifications.addAll([
          'Older notification #${_notifications.length + 1}',
          'Older notification #${_notifications.length + 2}',
        ]);
      });
      _refreshController.loadComplete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF141417) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF27272A) : const Color(0xFFE2E8F0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Failure & Empty Recovery'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Scenario Controller
            Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'SIMULATION SCENARIO',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: isDark ? Colors.grey : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildScenarioButton(
                          'Normal',
                          ScreenScenario.normal,
                          Icons.check_circle_outline,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildScenarioButton(
                          'Error 500',
                          ScreenScenario.networkError,
                          Icons.error_outline,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildScenarioButton(
                          'Empty',
                          ScreenScenario.emptyState,
                          Icons.inbox_outlined,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // SmartScroll Body
            Expanded(
              child: SmartScroll(
                controller: _refreshController,
                enablePullDown: true,
                enablePullUp: _notifications.isNotEmpty,
                header: PlatformHeader(),
                footer: ClassicFooter(
                  failedText: 'Failed to load older data. Tap to retry.',
                  onClick: () {
                    _refreshController.requestLoading();
                  },
                ),
                onRefresh: _onRefresh,
                onLoading: _onLoading,
                isEmpty: _notifications.isEmpty,
                emptyBuilder: (_) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark
                              ? const Color(0xFF1E1E24)
                              : const Color(0xFFF1F5F9),
                        ),
                        child: const Icon(
                          Icons.notifications_none,
                          size: 48,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'All Caught Up',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'No new notifications at this time.\nPull down anytime to check for updates.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _notifications.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E1E24)
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.notifications_outlined,
                                size: 18),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _notifications[index],
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ),
                        ],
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

  Widget _buildScenarioButton(
      String title, ScreenScenario scenario, IconData icon) {
    final isSelected = _scenario == scenario;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () {
        setState(() {
          _scenario = scenario;
          if (scenario == ScreenScenario.emptyState) {
            _notifications = [];
          } else if (_notifications.isEmpty) {
            _notifications = [
              'Order #8942 has been dispatched',
              'New device sign-in from Safari on macOS',
              'Weekly analytics report is ready to view',
            ];
          }
        });
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? const Color(0xFF0369A1) : const Color(0xFFE0F2FE))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7))
                : Colors.transparent,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 16,
              color: isSelected
                  ? (isDark ? Colors.white : const Color(0xFF0284C7))
                  : Colors.grey,
            ),
            const SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected
                    ? (isDark ? Colors.white : const Color(0xFF0284C7))
                    : Colors.grey,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
