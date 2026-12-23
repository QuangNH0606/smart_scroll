import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

import '../theme/glass_widgets.dart';

/// Demonstrates 120Hz custom indicators built with [BuilderHeader], [BuilderFooter],
/// and reactive drag tracking via [RefreshController.headerOffsetNotifier].
class CustomBuilderLinkScreen extends StatefulWidget {
  const CustomBuilderLinkScreen({super.key});

  @override
  State<CustomBuilderLinkScreen> createState() =>
      _CustomBuilderLinkScreenState();
}

class _CustomBuilderLinkScreenState extends State<CustomBuilderLinkScreen> {
  final RefreshController _controller = RefreshController();
  final List<String> _items =
      List.generate(14, (i) => 'Telemetry Frame #${i + 1}');
  int _refreshCount = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    setState(() {
      _refreshCount++;
      _items.insert(0, 'Live Sync Batch #$_refreshCount');
    });
    _controller.refreshCompleted();
  }

  Future<void> _onLoading() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      final start = _items.length;
      _items.addAll(
        List.generate(6, (i) => 'Telemetry Frame #${start + i + 1}'),
      );
    });
    _controller.loadComplete();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0B0D12);
    final muted = isDark ? const Color(0xFF949DAA) : const Color(0xFF5B6472);

    return GlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Builder & Offset Notifier'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(44),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: ValueListenableBuilder<double>(
                valueListenable: _controller.headerOffsetNotifier,
                builder: (context, offset, _) {
                  final progress = (offset / 80.0).clamp(0.0, 1.0);
                  return GlassPanel(
                    borderRadius: 12,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            'headerOffsetNotifier',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: muted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 4,
                              backgroundColor: ink.withValues(alpha: 0.12),
                              valueColor: AlwaysStoppedAnimation<Color>(ink),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${offset.toStringAsFixed(1)} px',
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: SmartScroll(
            controller: _controller,
            enablePullDown: true,
            enablePullUp: true,
            onRefresh: _onRefresh,
            onLoading: _onLoading,
            header: BuilderHeader(
              height: 76,
              builder: (context, data) {
                final clamped = data.dragProgress.clamp(0.0, 1.0);
                final isRefreshing = data.mode == RefreshStatus.refreshing;
                final isCompleted = data.mode == RefreshStatus.completed;

                String label = 'Pull down to scrub progress';
                if (isRefreshing) {
                  label = 'Refreshing stream...';
                } else if (isCompleted) {
                  label = 'Synced';
                } else if (data.triggered) {
                  label = 'Release to refresh';
                }

                return Container(
                  height: 76,
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: isRefreshing
                            ? CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: ink,
                              )
                            : isCompleted
                                ? Icon(Icons.check, color: ink, size: 22)
                                : Transform.rotate(
                                    angle: clamped * math.pi * 2,
                                    child: CircularProgressIndicator(
                                      value: clamped == 0 ? 0.05 : clamped,
                                      strokeWidth: 2.2,
                                      backgroundColor:
                                          ink.withValues(alpha: 0.14),
                                      color: ink,
                                    ),
                                  ),
                      ),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: ink,
                              ),
                            ),
                            Text(
                              'dragProgress ${(clamped * 100).toStringAsFixed(0)}%  ·  ${data.offset.toStringAsFixed(0)} px',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            footer: BuilderFooter(
              height: 54,
              builder: (context, data) {
                if (data.isActive) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: ink,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Loading more frames...',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: ink,
                        ),
                      ),
                    ],
                  );
                }
                return Center(
                  child: Text(
                    'Pull up to load more via BuilderFooter',
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                );
              },
            ),
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                return GlassPanel(
                  borderRadius: 14,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      const GlassIconWell(
                          icon: Icons.waves_outlined, size: 32, iconSize: 16),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _items[index],
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: ink,
                          ),
                        ),
                      ),
                      Text(
                        '120Hz',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
