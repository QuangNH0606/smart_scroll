import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

import '../theme/glass_widgets.dart';

class MediaStoryItem {
  final String title;
  final String tag;
  final IconData icon;
  final Color accentColor;

  const MediaStoryItem({
    required this.title,
    required this.tag,
    required this.icon,
    required this.accentColor,
  });
}

class HorizontalGalleryScreen extends StatefulWidget {
  const HorizontalGalleryScreen({super.key});

  @override
  State<HorizontalGalleryScreen> createState() =>
      _HorizontalGalleryScreenState();
}

class _HorizontalGalleryScreenState extends State<HorizontalGalleryScreen> {
  final RefreshController _controller = RefreshController();

  final List<MediaStoryItem> _cards = [
    const MediaStoryItem(
      title: 'Spatial Audio & Atmos',
      tag: 'TECH 01',
      icon: Icons.headphones_outlined,
      accentColor: Color(0xFF0284C7),
    ),
    const MediaStoryItem(
      title: 'Neural Vision Engine',
      tag: 'AI CORE',
      icon: Icons.remove_red_eye_outlined,
      accentColor: Color(0xFF10B981),
    ),
    const MediaStoryItem(
      title: 'ProMotion 120Hz Physics',
      tag: 'ENGINE',
      icon: Icons.speed_outlined,
      accentColor: Color(0xFFF59E0B),
    ),
    const MediaStoryItem(
      title: 'Micro-OLED Display 4K',
      tag: 'HARDWARE',
      icon: Icons.tv_outlined,
      accentColor: Color(0xFF8B5CF6),
    ),
    const MediaStoryItem(
      title: 'Titanium Enclosure 5-Axis',
      tag: 'DESIGN',
      icon: Icons.shield_outlined,
      accentColor: Color(0xFFE11D48),
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;

    setState(() {
      _cards.insert(
        0,
        MediaStoryItem(
          title: 'Quantum Sensor #${DateTime.now().second}',
          tag: 'BREAKTHROUGH',
          icon: Icons.blur_on_outlined,
          accentColor: const Color(0xFF06B6D4),
        ),
      );
    });
    _controller.refreshCompleted();
  }

  Future<void> _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;

    final count = _cards.length;
    setState(() {
      _cards.addAll([
        MediaStoryItem(
          title: 'Graphene Supercapacitor #${count + 1}',
          tag: 'ENERGY',
          icon: Icons.battery_charging_full_outlined,
          accentColor: const Color(0xFF10B981),
        ),
        MediaStoryItem(
          title: 'Sub-millimeter LiDAR #${count + 2}',
          tag: 'OPTICS',
          icon: Icons.radar_outlined,
          accentColor: const Color(0xFF3B82F6),
        ),
      ]);
    });
    _controller.loadComplete();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0B0D12);
    final secondaryText =
        isDark ? const Color(0xFF949DAA) : const Color(0xFF5B6472);

    return GlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Horizontal Axis Gallery'),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Subtle editorial header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Axis.horizontal',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? const Color(0xFFFAFAFA)
                            : const Color(0xFF09090B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pull from the leading edge to refresh or from the trailing edge to load more cards.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: secondaryText,
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'FEATURED ARCHITECTURE STRIP',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                    color: secondaryText,
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Horizontal SmartScroll Viewport
              SizedBox(
                height: 380,
                child: SmartScroll(
                  controller: _controller,
                  scrollDirection: Axis.horizontal,
                  enablePullDown: true,
                  enablePullUp: true,
                  header: const ClassicHeader(
                    refreshStyle: RefreshStyle.Follow,
                    releaseText: 'Release to reload stories',
                    idleText: 'Pull right to refresh',
                    refreshingText: 'Syncing stories...',
                    completeText: 'Updated!',
                  ),
                  footer: const ClassicFooter(
                    loadStyle: LoadStyle.ShowAlways,
                    loadingText: 'Loading more cards...',
                    idleText: 'Pull left to load more',
                  ),
                  onRefresh: _onRefresh,
                  onLoading: _onLoading,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _cards.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final card = _cards[index];

                      return SizedBox(
                        width: 256,
                        child: GlassPanel(
                          borderRadius: 20,
                          elevated: index == 0,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    card.tag,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.8,
                                      color: secondaryText,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '#${index + 1}',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              GlassIconWell(
                                icon: card.icon,
                                size: 54,
                                iconSize: 26,
                              ),
                              const SizedBox(height: 18),
                              Text(
                                card.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.35,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Pull from the left edge to refresh the carousel or pull from the right edge to load additional cards.',
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.4,
                                  color: secondaryText,
                                ),
                              ),
                              const Spacer(),
                              Row(
                                children: [
                                  Text(
                                    'Explore Spec',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: ink,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Icon(Icons.arrow_forward,
                                      size: 16, color: ink),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),

              const Spacer(),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.arrow_back, size: 14, color: secondaryText),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Pull left or right to refresh & paginate',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, color: secondaryText),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.arrow_forward, size: 14, color: secondaryText),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
