import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

import '../theme/glass_widgets.dart';

enum IndicatorPreset {
  platform(
    'Platform Adaptive',
    'Auto-detects Apple iOS Cupertino ticks vs Android M3 circle',
    Icons.phone_iphone_rounded,
  ),
  waterDrop(
    'WaterDrop Header',
    'Fluid teardrop droplet animation with non-linear spring snap',
    Icons.water_drop_outlined,
  ),
  materialClassic(
    'Material Classic',
    'Elevated circular Material 3 progress spinner',
    Icons.refresh_rounded,
  ),
  classic(
    'Classic Header',
    'Traditional pull-down arrow with dynamic status labels',
    Icons.arrow_downward_rounded,
  ),
  bezierCircle(
    'Bezier Circle',
    'Curved bezier wave background with radial animation',
    Icons.waves_rounded,
  ),
  builderCustom(
    'Custom Builder',
    'Driven directly by raw dragProgress ratio and physics callbacks',
    Icons.build_circle_outlined,
  );

  final String title;
  final String description;
  final IconData icon;

  const IndicatorPreset(this.title, this.description, this.icon);
}

class IndicatorsGalleryScreen extends StatefulWidget {
  const IndicatorsGalleryScreen({super.key});

  @override
  State<IndicatorsGalleryScreen> createState() =>
      _IndicatorsGalleryScreenState();
}

class _IndicatorsGalleryScreenState extends State<IndicatorsGalleryScreen> {
  final RefreshController _controller = RefreshController();
  IndicatorPreset _selectedPreset = IndicatorPreset.platform;

  List<String> _items = List.generate(15, (i) => 'Update Notice #${i + 1}');

  void _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() {
      _items = List.generate(15, (i) => 'Fresh Update #${i + 1}');
    });
    _controller.refreshCompleted();
  }

  void _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final start = _items.length;
    setState(() {
      _items.addAll(
          List.generate(5, (i) => 'Historical Update #${start + i + 1}'));
    });
    _controller.loadComplete();
  }

  void _selectPreset(IndicatorPreset preset) {
    if (_selectedPreset == preset) return;
    _controller.headerMode?.setValueWithNoNotify(RefreshStatus.idle);
    setState(() {
      _selectedPreset = preset;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildSelectedHeader() {
    switch (_selectedPreset) {
      case IndicatorPreset.platform:
        return PlatformHeader();
      case IndicatorPreset.waterDrop:
        return WaterDropHeader(
          waterDropColor: Theme.of(context).colorScheme.primary,
        );
      case IndicatorPreset.materialClassic:
        return const MaterialClassicHeader();
      case IndicatorPreset.classic:
        return const ClassicHeader();
      case IndicatorPreset.bezierCircle:
        return const BezierCircleHeader();
      case IndicatorPreset.builderCustom:
        return BuilderHeader(
          height: 64,
          triggerDistance: 70,
          builder: (context, indicator) {
            final progress = indicator.dragProgress;
            final isTriggered = indicator.triggered;
            final isRefreshing = indicator.mode == RefreshStatus.refreshing;

            return Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isTriggered
                      ? const Color(0xFF10B981).withValues(alpha: 0.12)
                      : const Color(0xFF0284C7).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isTriggered
                        ? const Color(0xFF10B981)
                        : const Color(0xFF0284C7),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isRefreshing)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Transform.rotate(
                        angle: progress * math.pi,
                        child: Icon(
                          Icons.arrow_downward,
                          size: 16,
                          color: isTriggered
                              ? const Color(0xFF10B981)
                              : const Color(0xFF0284C7),
                        ),
                      ),
                    const SizedBox(width: 8),
                    Text(
                      isRefreshing
                          ? 'Refreshing...'
                          : (isTriggered
                              ? 'Release to reload!'
                              : 'Pull (${(progress * 100).toInt()}%)'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isTriggered
                            ? const Color(0xFF10B981)
                            : const Color(0xFF0284C7),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
    }
  }

  void _showPresetBottomSheet(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF141417) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF27272A) : const Color(0xFFE2E8F0);

    showModalBottomSheet(
      context: context,
      backgroundColor: cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Select Indicator Style',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose an indicator preset to test its physics and animations.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.grey : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 14),
                ...IndicatorPreset.values.map((preset) {
                  final isSelected = preset == _selectedPreset;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      Navigator.pop(ctx);
                      _selectPreset(preset);
                    },
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isDark
                                ? const Color(0xFF0369A1)
                                    .withValues(alpha: 0.25)
                                : const Color(0xFFE0F2FE))
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? (isDark
                                  ? const Color(0xFF38BDF8)
                                  : const Color(0xFF0284C7))
                              : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            preset.icon,
                            size: 22,
                            color: isSelected
                                ? (isDark
                                    ? const Color(0xFF38BDF8)
                                    : const Color(0xFF0284C7))
                                : (isDark
                                    ? Colors.white70
                                    : const Color(0xFF475569)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  preset.title,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? (isDark
                                            ? const Color(0xFF38BDF8)
                                            : const Color(0xFF0284C7))
                                        : null,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  preset.description,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark
                                        ? Colors.grey
                                        : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: isDark
                                  ? const Color(0xFF38BDF8)
                                  : const Color(0xFF0284C7),
                            ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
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
          title: const Text('Indicator Gallery'),
          actions: [
            IconButton(
              icon: const Icon(Icons.tune_rounded),
              tooltip: 'Select Preset',
              onPressed: () => _showPresetBottomSheet(context),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              // Frosted Preset Summary Card
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: GlassPanel(
                  borderRadius: 16,
                  elevated: true,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      GlassIconWell(
                        icon: _selectedPreset.icon,
                        size: 42,
                        iconSize: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedPreset.title,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.25,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _selectedPreset.description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: () => _showPresetBottomSheet(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.1)
                                : Colors.black.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.16)
                                  : Colors.white.withValues(alpha: 0.8),
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Change',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: ink,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 16,
                                color: ink,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Monochrome Glass Quick-Switch Capsules
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                  scrollDirection: Axis.horizontal,
                  itemCount: IndicatorPreset.values.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final preset = IndicatorPreset.values[index];
                    final isSelected = preset == _selectedPreset;

                    return GestureDetector(
                      onTap: () => _selectPreset(preset),
                      child: GlassPanel(
                        borderRadius: 20,
                        elevated: isSelected,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              preset.icon,
                              size: 16,
                              color: isSelected ? ink : secondaryText,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              preset.title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: isSelected ? ink : secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 6),

              // SmartScroll with Clean Content
              Expanded(
                child: SmartScroll(
                  controller: _controller,
                  enablePullDown: true,
                  enablePullUp: true,
                  header: _buildSelectedHeader(),
                  footer: const ClassicFooter(),
                  onRefresh: _onRefresh,
                  onLoading: _onLoading,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      return GlassPanel(
                        borderRadius: 14,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.black.withValues(alpha: 0.045),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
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
                                    _items[index],
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w600,
                                      color: ink,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Rendered via ${_selectedPreset.title}',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              'Just now',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: secondaryText,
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
      ),
    );
  }
}
