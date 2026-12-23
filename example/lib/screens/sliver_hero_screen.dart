import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

import '../theme/glass_widgets.dart';

class SliverHeroScreen extends StatefulWidget {
  const SliverHeroScreen({super.key});

  @override
  State<SliverHeroScreen> createState() => _SliverHeroScreenState();
}

class _SliverHeroScreenState extends State<SliverHeroScreen> {
  final RefreshController _controller = RefreshController();
  List<int> _items = List.generate(25, (i) => i + 1);

  Future<void> _onRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    setState(() {
      _items = List.generate(25, (i) => i + 1);
    });
    _controller.refreshCompleted();
  }

  Future<void> _onLoading() async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    final start = _items.length;
    setState(() {
      _items.addAll(List.generate(10, (i) => start + i + 1));
    });
    _controller.loadComplete();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color pinnedBarBg =
        isDark ? const Color(0xFF0E1117) : const Color(0xFFF6F8FC);
    final Color ink =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0B0D12);
    final Color muted =
        isDark ? const Color(0xFF949DAA) : const Color(0xFF5B6472);
    final Color border = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.07);
    final double topInset = MediaQuery.paddingOf(context).top;

    return GlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          top: false,
          child: SmartScroll(
            controller: _controller,
            enablePullDown: true,
            enablePullUp: true,
            // Offset below status bar so floating Android spinner never clips under clock
            header: PlatformHeader(offset: topInset + 8.0),
            footer: const PlatformFooter(),
            onRefresh: _onRefresh,
            onLoading: _onLoading,
            slivers: [
              SliverAppBar(
                expandedHeight: 224.0,
                pinned: true,
                stretch: true,
                // Explicit opaque background guarantees scrolling SliverList items
                // never bleed through the collapsed toolbar or status bar.
                backgroundColor: pinnedBarBg,
                surfaceTintColor: Colors.transparent,
                forceMaterialTransparency: false,
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(1),
                  child: Divider(height: 1, thickness: 0.8, color: border),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  stretchModes: const <StretchMode>[
                    StretchMode.zoomBackground,
                  ],
                  titlePadding: const EdgeInsetsDirectional.only(
                    start: 52,
                    end: 16,
                    bottom: 14,
                  ),
                  title: Text(
                    'Sliver Hero Composition',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: ink,
                    ),
                  ),
                  background: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark
                            ? const <Color>[
                                Color(0xFF171C28),
                                Color(0xFF0E1117)
                              ]
                            : const <Color>[
                                Color(0xFFE4EAF4),
                                Color(0xFFF6F8FC)
                              ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const GlassIconWell(
                                icon: Icons.layers_outlined,
                                size: 56,
                                iconSize: 26,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '100% Native Slivers · Zero Header Gap',
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                sliver: SliverList.separated(
                  itemCount: _items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    return GlassPanel(
                      borderRadius: 14,
                      enableBlur: false,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${_items[index]}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: ink,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sliver Item #${_items[index]}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Rendered lazily behind opaque pinned SliverAppBar',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: muted,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
