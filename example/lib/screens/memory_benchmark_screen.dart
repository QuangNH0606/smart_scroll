import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

import '../theme/glass_widgets.dart';

class BenchmarkFeedItem {
  const BenchmarkFeedItem({
    required this.id,
    required this.title,
    required this.metricTag,
    required this.accentHue,
  });

  final int id;
  final String title;
  final String metricTag;
  final double accentHue;
}

class MemoryBenchmarkScreen extends StatefulWidget {
  const MemoryBenchmarkScreen({super.key});

  @override
  State<MemoryBenchmarkScreen> createState() => _MemoryBenchmarkScreenState();
}

class _MemoryBenchmarkScreenState extends State<MemoryBenchmarkScreen> {
  static const int _kMaxWindowItems = 60;
  static const double _kCardExtent = 104.0;
  static const int _kBatchSize = 120;

  final RefreshController _refreshController = RefreshController();
  final ScrollController _scrollController = ScrollController();
  late final WindowedPaginationController<BenchmarkFeedItem> _windowController;
  final ValueNotifier<bool> _shieldEnabled = ValueNotifier<bool>(true);
  bool _syncScheduled = false;

  @override
  void initState() {
    super.initState();
    _windowController = WindowedPaginationController<BenchmarkFeedItem>(
      initialItems: _generateRange(0, _kMaxWindowItems),
      maxItemsInMemory: _kMaxWindowItems,
      estimatedItemExtent: _kCardExtent,
    );
    _windowController.setWindowAt(
      startVirtualIndex: 0,
      items: _generateRange(0, _kMaxWindowItems),
      totalCount: 240,
    );
  }

  /// Deterministic O(1) item synthesis for any virtual index `[startVirtualIndex, startVirtualIndex + count)`.
  List<BenchmarkFeedItem> _generateRange(int startVirtualIndex, int count) {
    return List<BenchmarkFeedItem>.generate(count, (int offset) {
      final int id = startVirtualIndex + offset + 1;
      return BenchmarkFeedItem(
        id: id,
        title: 'Stream Packet #$id • 120Hz Zero-Alloc Pipeline',
        metricTag: '${(id * 17) % 90 + 10}ms RTT',
        accentHue: (id * 29) % 360.0,
      );
    });
  }

  /// Centers the 80-item O(1) RAM window directly around the current viewport
  /// scroll offset so no matter how fast the user flings (even 20,000 px/s!)
  /// or presses `+500 Burst`, visible screen pixels are ALWAYS populated.
  void _syncWindowToViewport({int? overrideTotalCount}) {
    final int total = overrideTotalCount ?? _windowController.totalVirtualCount;
    if (total <= _kMaxWindowItems) {
      _windowController.setWindowAt(
        startVirtualIndex: 0,
        items: _generateRange(0, total),
        totalCount: total,
      );
      return;
    }

    final double currentPixels =
        _scrollController.hasClients ? _scrollController.offset : 0.0;
    final int centerVirtualIdx =
        (currentPixels / _kCardExtent).floor().clamp(0, total - 1);
    final int targetStart = (centerVirtualIdx - (_kMaxWindowItems ~/ 2))
        .clamp(0, total - _kMaxWindowItems);

    const int edgeMargin = _kMaxWindowItems ~/ 4;
    final int currentStart = _windowController.windowStartIndex;
    final int currentEnd = _windowController.windowEndIndex;
    final bool nearLeadingEdge =
        currentStart > 0 && centerVirtualIdx < currentStart + edgeMargin;
    final bool nearTrailingEdge =
        currentEnd < total && centerVirtualIdx > currentEnd - edgeMargin;
    final bool outsideWindow =
        centerVirtualIdx < currentStart || centerVirtualIdx >= currentEnd;

    if (overrideTotalCount != null ||
        outsideWindow ||
        nearLeadingEdge ||
        nearTrailingEdge) {
      final currentActive = _windowController.activeItems;
      final List<BenchmarkFeedItem> nextItems =
          List<BenchmarkFeedItem>.generate(_kMaxWindowItems, (int i) {
        final int vIdx = targetStart + i;
        final int existingOffset = vIdx - currentStart;
        if (existingOffset >= 0 && existingOffset < currentActive.length) {
          return currentActive[existingOffset];
        }
        final int id = vIdx + 1;
        return BenchmarkFeedItem(
          id: id,
          title: 'Stream Packet #$id • 120Hz Zero-Alloc Pipeline',
          metricTag: '${(id * 17) % 90 + 10}ms RTT',
          accentHue: (id * 29) % 360.0,
        );
      });
      _windowController.setWindowAt(
        startVirtualIndex: targetStart,
        items: nextItems,
        totalCount: total,
      );
    }
  }

  Future<void> _handleRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;
    _windowController.setWindowAt(
      startVirtualIndex: 0,
      items: _generateRange(0, _kMaxWindowItems),
      totalCount: 240,
    );
  }

  Future<bool> _handleLoadMore() async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return true;
    final int newTotal = _windowController.totalVirtualCount + _kBatchSize;
    _syncWindowToViewport(overrideTotalCount: newTotal);
    return newTotal < 100000;
  }

  void _burstSimulate500Items() {
    final int newTotal = _windowController.totalVirtualCount + 500;
    // Keep the RAM window anchored right where the user is currently looking!
    _syncWindowToViewport(overrideTotalCount: newTotal);
  }

  bool _handleWindowScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || _syncScheduled) return false;
    if (notification is! ScrollUpdateNotification) return false;

    final int total = _windowController.totalVirtualCount;
    if (total <= _kMaxWindowItems) return false;

    final int centerVirtualIdx =
        (math.max(0.0, notification.metrics.pixels) / _kCardExtent)
            .floor()
            .clamp(0, total - 1);
    final int currentStart = _windowController.windowStartIndex;
    final int currentEnd = _windowController.windowEndIndex;

    const int edgeMargin = _kMaxWindowItems ~/ 4;
    if (centerVirtualIdx < currentStart + edgeMargin ||
        centerVirtualIdx > currentEnd - edgeMargin) {
      _syncScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _syncScheduled = false;
        if (mounted) {
          _syncWindowToViewport();
        }
      });
    }
    return false;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _shieldEnabled.dispose();
    _windowController.dispose();
    _refreshController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return SmartScrollMemoryGovernor(
      maxCacheImages: 40,
      maxCacheBytes: 12 << 20,
      child: GlassBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: const Text('O(1) Memory Benchmark'),
            actions: [
              TextButton(
                onPressed: _burstSimulate500Items,
                child: const Text(
                  '+500 Items',
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                _LiveBenchmarkHud(
                  refreshController: _refreshController,
                  scrollController: _scrollController,
                  windowController: _windowController,
                  shieldEnabled: _shieldEnabled,
                  maxWindowItems: _kMaxWindowItems,
                ),
                Expanded(
                  child: NotificationListener<ScrollNotification>(
                    onNotification: _handleWindowScrollNotification,
                    child: ListenableBuilder(
                      listenable: Listenable.merge(
                          <Listenable>[_windowController, _shieldEnabled]),
                      builder: (context, _) {
                        final bool useShield = _shieldEnabled.value;
                        return RefreshConfiguration(
                          enablePredictiveLoading: true,
                          enableVelocityAdaptivePrefetch: true,
                          preloadThreshold: 900.0,
                          maxPredictiveThreshold: 4200.0,
                          child: SmartScroll(
                            controller: _refreshController,
                            scrollController: _scrollController,
                            enablePullDown: true,
                            enablePullUp: true,
                            header: PlatformHeader(),
                            footer: const PlatformFooter(),
                            onAsyncRefresh: _handleRefresh,
                            onAsyncLoading: _handleLoadMore,
                            slivers: WindowedSliverBuilder.buildSlivers<
                                BenchmarkFeedItem>(
                              controller: _windowController,
                              itemExtent: _kCardExtent,
                              keyOf: (item, _) => item.id,
                              itemBuilder: (context, item, _, windowIndex) {
                                return _buildMediaCard(
                                  item: item,
                                  windowIndex: windowIndex,
                                  isDark: isDark,
                                  useShield: useShield,
                                );
                              },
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
        ),
      ),
    );
  }

  Widget _buildMediaCard({
    required BenchmarkFeedItem item,
    required int windowIndex,
    required bool isDark,
    required bool useShield,
  }) {
    final Color ink =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0B0D12);
    final Color muted =
        isDark ? const Color(0xFF949DAA) : const Color(0xFF5B6472);

    // Heavy media thumbnail widget (the ONLY part deferred during > 4200 px/s flings,
    // keeping card borders, titles, and layout 100% visible at 120Hz!)
    final Widget heavyMediaThumbnail = Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.1)
            : Colors.black.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.16)
              : Colors.white.withValues(alpha: 0.9),
          width: 0.8,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        '#${item.id}',
        style: TextStyle(
          color: ink,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
    );

    final Widget lightweightThumbPlaceholder = Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.03),
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Text(
        '#${item.id}',
        style: TextStyle(
          color: muted,
          fontWeight: FontWeight.w500,
          fontSize: 13,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4.5),
      child: GlassPanel(
        borderRadius: 14,
        enableBlur: false,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            useShield
                ? FastScrollShield(
                    velocityThreshold: 4200.0,
                    placeholder: lightweightThumbPlaceholder,
                    child: heavyMediaThumbnail,
                  )
                : heavyMediaThumbnail,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.metricTag}  ·  RAM slot $windowIndex / ${_kMaxWindowItems - 1}',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveBenchmarkHud extends StatefulWidget {
  const _LiveBenchmarkHud({
    required this.refreshController,
    required this.scrollController,
    required this.windowController,
    required this.shieldEnabled,
    required this.maxWindowItems,
  });

  final RefreshController refreshController;
  final ScrollController scrollController;
  final WindowedPaginationController<BenchmarkFeedItem> windowController;
  final ValueNotifier<bool> shieldEnabled;
  final int maxWindowItems;

  @override
  State<_LiveBenchmarkHud> createState() => _LiveBenchmarkHudState();
}

class _LiveBenchmarkHudState extends State<_LiveBenchmarkHud> {
  int _lastScrollHudUpdateMs = 0;

  void _handleInstantUpdate() {
    if (mounted) setState(() {});
  }

  void _handleScrollTick() {
    final int now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastScrollHudUpdateMs >= 90 ||
        widget.refreshController.scrollVelocity.abs() < 20.0) {
      _lastScrollHudUpdateMs = now;
      if (mounted) setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    widget.windowController.addListener(_handleInstantUpdate);
    widget.scrollController.addListener(_handleScrollTick);
  }

  @override
  void didUpdateWidget(covariant _LiveBenchmarkHud oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.windowController != widget.windowController) {
      oldWidget.windowController.removeListener(_handleInstantUpdate);
      widget.windowController.addListener(_handleInstantUpdate);
    }
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController.removeListener(_handleScrollTick);
      widget.scrollController.addListener(_handleScrollTick);
    }
  }

  @override
  void dispose() {
    widget.windowController.removeListener(_handleInstantUpdate);
    widget.scrollController.removeListener(_handleScrollTick);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final int activeRamCount = widget.windowController.activeCount;
    final int totalVirtual = widget.windowController.totalVirtualCount;
    final int savingsPct =
        (widget.windowController.memorySavingsRatio * 100).round();
    final int velocity = widget.refreshController.scrollVelocity.abs().round();
    final int leadThreshold =
        widget.refreshController.activePrefetchThreshold > 0
            ? widget.refreshController.activePrefetchThreshold.round()
            : 300;

    final Color border = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.08);
    final Color ink =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0B0D12);
    final Color muted =
        isDark ? const Color(0xFF949DAA) : const Color(0xFF5B6472);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: GlassPanel(
        borderRadius: 16,
        elevated: true,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
        child: Column(
          children: [
            IntrinsicHeight(
              child: Row(
                children: [
                  _buildMetricCell(
                    label: 'IN RAM',
                    value: '$activeRamCount / ${widget.maxWindowItems}',
                    ink: ink,
                    muted: muted,
                  ),
                  VerticalDivider(width: 1, color: border),
                  _buildMetricCell(
                    label: 'VIRTUAL',
                    value: '$totalVirtual',
                    ink: ink,
                    muted: muted,
                  ),
                  VerticalDivider(width: 1, color: border),
                  _buildMetricCell(
                    label: 'SAVED',
                    value: '$savingsPct%',
                    ink: ink,
                    muted: muted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Divider(height: 1, color: border),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      '$velocity px/s  ·  Lead ${leadThreshold}px',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: muted,
                      ),
                    ),
                  ),
                ),
                Text(
                  'Fling Shield',
                  style: TextStyle(fontSize: 13.5, color: muted),
                ),
                const SizedBox(width: 4),
                ValueListenableBuilder<bool>(
                  valueListenable: widget.shieldEnabled,
                  builder: (context, enabled, _) {
                    return Switch.adaptive(
                      value: enabled,
                      onChanged: (val) => widget.shieldEnabled.value = val,
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCell({
    required String label,
    required String value,
    required Color ink,
    required Color muted,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.6,
                color: muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.4,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
