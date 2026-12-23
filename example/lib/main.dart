import 'package:flutter/material.dart';

import 'screens/catalog_search_screen.dart';
import 'screens/chat_bidirectional_screen.dart';
import 'screens/crypto_market_screen.dart';
import 'screens/custom_builder_link_screen.dart';
import 'screens/device_photos_screen.dart';
import 'screens/ecommerce_store_screen.dart';
import 'screens/empty_error_recovery_screen.dart';
import 'screens/horizontal_gallery_screen.dart';
import 'screens/indicators_gallery_screen.dart';
import 'screens/mailbox_inbox_screen.dart';
import 'screens/memory_benchmark_screen.dart';
import 'screens/nested_tab_profile_screen.dart';
import 'screens/physics_studio_screen.dart';
import 'screens/platform_adaptive_screen.dart';
import 'screens/predictive_feed_screen.dart';
import 'screens/quick_start_async_screen.dart';
import 'screens/sliver_hero_screen.dart';
import 'screens/two_level_screen.dart';
import 'theme/app_theme.dart';
import 'theme/glass_widgets.dart';

void main() {
  runApp(const SmartScrollDemoApp());
}

class SmartScrollDemoApp extends StatefulWidget {
  const SmartScrollDemoApp({super.key});

  @override
  State<SmartScrollDemoApp> createState() => _SmartScrollDemoAppState();
}

class _SmartScrollDemoAppState extends State<SmartScrollDemoApp> {
  ThemeMode _themeMode = ThemeMode.dark;

  void _toggleTheme() {
    setState(() {
      _themeMode =
          _themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SmartScroll',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      home: ShowcaseHomeScreen(
        themeMode: _themeMode,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

enum DemoCategory {
  all('All'),
  basics('Basics'),
  engine('Engine'),
  apps('Patterns'),
  layouts('Layouts');

  final String label;
  const DemoCategory(this.label);
}

class DemoItem {
  final String title;
  final String subtitle;
  final DemoCategory category;
  final IconData icon;
  final Widget screen;

  const DemoItem({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.icon,
    required this.screen,
  });
}

class ShowcaseHomeScreen extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onToggleTheme;

  const ShowcaseHomeScreen({
    super.key,
    required this.themeMode,
    required this.onToggleTheme,
  });

  @override
  State<ShowcaseHomeScreen> createState() => _ShowcaseHomeScreenState();
}

class _ShowcaseHomeScreenState extends State<ShowcaseHomeScreen> {
  DemoCategory _selectedCategory = DemoCategory.all;

  static final List<DemoItem> _allDemos = [
    // Basics
    const DemoItem(
      title: 'Quick Start (SmartScroll.async)',
      subtitle: 'Controller-less async refresh and pagination',
      category: DemoCategory.basics,
      icon: Icons.bolt_outlined,
      screen: QuickStartAsyncScreen(),
    ),
    const DemoItem(
      title: 'Indicator Gallery',
      subtitle: 'Platform, WaterDrop, Material, Classic, Bezier, Builder',
      category: DemoCategory.basics,
      icon: Icons.widgets_outlined,
      screen: IndicatorsGalleryScreen(),
    ),
    const DemoItem(
      title: 'Custom Builder & Offset Notifier',
      subtitle: '120Hz dragProgress scrubbing and external offset listener',
      category: DemoCategory.basics,
      icon: Icons.tune_outlined,
      screen: CustomBuilderLinkScreen(),
    ),
    const DemoItem(
      title: 'Platform Adaptive HIG',
      subtitle: 'iOS Cupertino ticks & haptics vs Android Material 3',
      category: DemoCategory.basics,
      icon: Icons.devices_outlined,
      screen: PlatformAdaptiveScreen(),
    ),

    // Engine
    const DemoItem(
      title: 'O(1) Memory Stress Benchmark',
      subtitle:
          '10,000+ virtual items capped at 80 in RAM with FastScrollShield',
      category: DemoCategory.engine,
      icon: Icons.memory_outlined,
      screen: MemoryBenchmarkScreen(),
    ),
    const DemoItem(
      title: 'Bidirectional Chat Timeline',
      subtitle: 'Dual-sliver center anchor with 0.0px jump on history prepend',
      category: DemoCategory.engine,
      icon: Icons.chat_bubble_outline,
      screen: ChatBidirectionalScreen(),
    ),
    const DemoItem(
      title: 'Predictive Pre-fetch Feed',
      subtitle: 'Velocity-adaptive background loading before reaching the edge',
      category: DemoCategory.engine,
      icon: Icons.fast_forward_outlined,
      screen: PredictiveFeedScreen(),
    ),
    const DemoItem(
      title: 'Physics Studio',
      subtitle: 'Live telemetry HUD for RubberBandMath springs and friction',
      category: DemoCategory.engine,
      icon: Icons.speed_outlined,
      screen: PhysicsStudioScreen(),
    ),

    // Patterns
    const DemoItem(
      title: 'Device Photos',
      subtitle: 'Sharp thumbnails of the real photo library, page by page',
      category: DemoCategory.apps,
      icon: Icons.photo_library_outlined,
      screen: DevicePhotosScreen(),
    ),
    const DemoItem(
      title: 'Storefront & Flash Deals',
      subtitle: '2-column GridView with pull-to-refresh and pagination',
      category: DemoCategory.apps,
      icon: Icons.grid_view_outlined,
      screen: EcommerceStoreScreen(),
    ),
    const DemoItem(
      title: 'Live Markets Ticker',
      subtitle: 'High-frequency quote stream with zero-rebuild scrolling',
      category: DemoCategory.apps,
      icon: Icons.show_chart,
      screen: CryptoMarketScreen(),
    ),
    const DemoItem(
      title: 'Mailbox Inbox',
      subtitle: 'Horizontal Dismissible actions isolated from vertical scroll',
      category: DemoCategory.apps,
      icon: Icons.inbox_outlined,
      screen: MailboxInboxScreen(),
    ),
    const DemoItem(
      title: 'Catalog Search & Filter',
      subtitle: 'Dynamic filter chips synchronized with pull-to-refresh',
      category: DemoCategory.apps,
      icon: Icons.search,
      screen: CatalogSearchScreen(),
    ),
    const DemoItem(
      title: 'Failure & Empty Recovery',
      subtitle: 'Simulated 504 timeout, tap-to-retry, and empty state handling',
      category: DemoCategory.apps,
      icon: Icons.error_outline,
      screen: EmptyErrorRecoveryScreen(),
    ),

    // Layouts
    const DemoItem(
      title: 'Nested Multi-Tab Profile',
      subtitle: 'Pinned TabBar with 3 independent scrollable tabs',
      category: DemoCategory.layouts,
      icon: Icons.tab_outlined,
      screen: NestedTabProfileScreen(),
    ),
    const DemoItem(
      title: 'Sliver Hero Composition',
      subtitle:
          'Collapsing SliverAppBar and CustomScrollView without shrinkWrap',
      category: DemoCategory.layouts,
      icon: Icons.layers_outlined,
      screen: SliverHeroScreen(),
    ),
    const DemoItem(
      title: 'Horizontal Axis Gallery',
      subtitle: 'Axis.horizontal pull-right to refresh and pull-left to load',
      category: DemoCategory.layouts,
      icon: Icons.swap_horiz,
      screen: HorizontalGalleryScreen(),
    ),
    const DemoItem(
      title: 'Second Floor (TwoLevel)',
      subtitle: 'Deep overscroll gesture revealing a full-screen second floor',
      category: DemoCategory.layouts,
      icon: Icons.expand_more,
      screen: TwoLevelScreen(),
    ),
  ];

  List<DemoCategory> get _visibleSections {
    if (_selectedCategory != DemoCategory.all) {
      return [_selectedCategory];
    }
    return const [
      DemoCategory.basics,
      DemoCategory.engine,
      DemoCategory.apps,
      DemoCategory.layouts,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.themeMode == ThemeMode.dark;
    final ink = isDark ? AppTheme.darkInk : AppTheme.lightInk;
    final muted = isDark ? AppTheme.darkInkMuted : AppTheme.lightInkMuted;
    final hairline = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : Colors.black.withValues(alpha: 0.06);

    return GlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Flexible(
                child: Text(
                  'SmartScroll',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.14)
                        : Colors.white.withValues(alpha: 0.8),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  '1.1',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: GestureDetector(
                onTap: widget.onToggleTheme,
                child: GlassPanel(
                  borderRadius: 20,
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    isDark
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    size: 16,
                    color: ink,
                  ),
                ),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: GlassPanel(
                borderRadius: 24,
                padding: const EdgeInsets.all(4),
                child: SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: DemoCategory.values.map((cat) {
                      final isSelected = _selectedCategory == cat;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _selectedCategory = cat),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            color: isSelected
                                ? (isDark
                                    ? Colors.white.withValues(alpha: 0.16)
                                    : Colors.white.withValues(alpha: 0.92))
                                : Colors.transparent,
                            border: isSelected
                                ? Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.22)
                                        : Colors.white,
                                    width: 0.8,
                                  )
                                : null,
                          ),
                          child: Text(
                            cat.label,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: isSelected ? ink : muted,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          top: false,
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            itemCount: _visibleSections.length,
            itemBuilder: (context, sectionIndex) {
              final section = _visibleSections[sectionIndex];
              final items =
                  _allDemos.where((d) => d.category == section).toList();

              return Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(left: 6, bottom: 8),
                      child: Text(
                        section.label.toUpperCase(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.9,
                          color: muted,
                        ),
                      ),
                    ),
                    GlassPanel(
                      borderRadius: 16,
                      child: Column(
                        children: [
                          for (int i = 0; i < items.length; i++) ...[
                            if (i > 0)
                              Divider(height: 1, indent: 60, color: hairline),
                            _GlassDemoRow(
                              item: items[i],
                              ink: ink,
                              muted: muted,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _GlassDemoRow extends StatelessWidget {
  const _GlassDemoRow({
    required this.item,
    required this.ink,
    required this.muted,
  });

  final DemoItem item;
  final Color ink;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => item.screen),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            GlassIconWell(icon: item.icon, size: 38, iconSize: 19),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                  const SizedBox(height: 3),
                  Text(
                    item.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.chevron_right,
              size: 18,
              color: muted.withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}
