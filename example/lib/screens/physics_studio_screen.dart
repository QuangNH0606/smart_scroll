import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

import '../theme/glass_widgets.dart';

class PhysicsStudioScreen extends StatefulWidget {
  const PhysicsStudioScreen({super.key});

  @override
  State<PhysicsStudioScreen> createState() => _PhysicsStudioScreenState();
}

class _PhysicsStudioScreenState extends State<PhysicsStudioScreen> {
  final RefreshController _controller = RefreshController();
  final ScrollController _scrollController = ScrollController();

  double _dragSpeedRatio = 1.0;
  double _stiffness = 100.0;
  double _damping = 16.0;
  double _triggerDistance = 80.0;

  double _currentPixels = 0.0;
  double _dragProgress = 0.0;
  RefreshStatus _headerStatus = RefreshStatus.idle;
  LoadStatus _footerStatus = LoadStatus.idle;

  List<String> _items = List.generate(20, (i) => 'Item ${i + 1}');

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _controller.headerMode?.addListener(_onModeChange);
    _controller.footerMode?.addListener(_onModeChange);
  }

  void _onScroll() {
    if (!mounted) return;
    setState(() {
      _currentPixels =
          _scrollController.hasClients ? _scrollController.offset : 0.0;
      if (_currentPixels < 0) {
        _dragProgress = (-_currentPixels / _triggerDistance).clamp(0.0, 2.0);
      } else {
        _dragProgress = 0.0;
      }
    });
  }

  void _onModeChange() {
    if (!mounted) return;
    setState(() {
      _headerStatus = _controller.headerStatus ?? RefreshStatus.idle;
      _footerStatus = _controller.footerStatus ?? LoadStatus.idle;
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    setState(() {
      _items = List.generate(20, (i) => 'Fresh Item ${i + 1}');
    });
    _controller.refreshCompleted();
  }

  void _handleLoading() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    final start = _items.length;
    setState(() {
      _items.addAll(List.generate(10, (i) => 'Item ${start + i + 1}'));
    });
    _controller.loadComplete();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Physics Studio'),
          actions: [
            IconButton(
              tooltip: 'Tuning Controls',
              icon: const Icon(Icons.tune),
              onPressed: _showTuningBottomSheet,
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              // Live Telemetry HUD Bar
              _buildTelemetryHUD(isDark),

              // Scrollable View with dynamically tuned physics
              Expanded(
                child: RefreshConfiguration(
                  dragSpeedRatio: _dragSpeedRatio,
                  headerTriggerDistance: _triggerDistance,
                  springDescription: SpringDescription(
                    mass: 1.0,
                    stiffness: _stiffness,
                    damping: _damping,
                  ),
                  child: SmartScroll(
                    controller: _controller,
                    scrollController: _scrollController,
                    enablePullDown: true,
                    enablePullUp: true,
                    header: PlatformHeader(),
                    footer: const PlatformFooter(),
                    onRefresh: _handleRefresh,
                    onLoading: _handleLoading,
                    child: ListView.builder(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      itemCount: _items.length,
                      itemBuilder: (context, index) {
                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          child: ListTile(
                            leading: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${index + 1}',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            title: Text(
                              'Scroll Node #${index + 1}',
                              style: const TextStyle(
                                  fontSize: 15.5, fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              'Approx Y: ${(index * 68)} px · In Viewport',
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Theme.of(context).brightness ==
                                        Brightness.dark
                                    ? const Color(0xFFA1A1AA)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),

              // Quick Programmatic Controls Bar
              _buildActionPanel(isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTelemetryHUD(bool isDark) {
    final ink = isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0B0D12);
    final muted = isDark ? const Color(0xFF949DAA) : const Color(0xFF5B6472);
    final border = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.08);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: GlassPanel(
        borderRadius: 16,
        elevated: true,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: IntrinsicHeight(
          child: Row(
            children: [
              _buildHUDItem(
                label: 'OFFSET',
                value: '${_currentPixels.toStringAsFixed(1)} px',
                ink: ink,
                muted: muted,
              ),
              VerticalDivider(width: 1, color: border),
              _buildHUDItem(
                label: 'PROGRESS',
                value: '${(_dragProgress * 100).toInt()}%',
                ink: ink,
                muted: muted,
              ),
              VerticalDivider(width: 1, color: border),
              _buildHUDItem(
                label: 'HEADER',
                value: _headerStatus.name.toUpperCase(),
                ink: ink,
                muted: muted,
              ),
              VerticalDivider(width: 1, color: border),
              _buildHUDItem(
                label: 'FOOTER',
                value: _footerStatus.name.toUpperCase(),
                ink: ink,
                muted: muted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHUDItem({
    required String label,
    required String value,
    required Color ink,
    required Color muted,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
                color: ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionPanel(bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Refresh'),
              onPressed: () => _controller.requestRefresh(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.arrow_downward, size: 16),
              label: const Text('Load'),
              onPressed: () => _controller.requestLoading(),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              icon: const Icon(Icons.restart_alt, size: 16),
              label: const Text('Reset'),
              onPressed: () => _controller.resetAll(),
            ),
          ),
        ],
      ),
    );
  }

  void _showTuningBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Physics & Spring Tuning',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                        'Drag Speed Ratio: ${_dragSpeedRatio.toStringAsFixed(2)}x'),
                    Slider(
                      value: _dragSpeedRatio,
                      min: 0.2,
                      max: 2.0,
                      divisions: 18,
                      onChanged: (v) {
                        setModalState(() => _dragSpeedRatio = v);
                        setState(() => _dragSpeedRatio = v);
                      },
                    ),
                    Text('Spring Stiffness: ${_stiffness.toStringAsFixed(0)}'),
                    Slider(
                      value: _stiffness,
                      min: 20.0,
                      max: 300.0,
                      divisions: 28,
                      onChanged: (v) {
                        setModalState(() => _stiffness = v);
                        setState(() => _stiffness = v);
                      },
                    ),
                    Text('Spring Damping: ${_damping.toStringAsFixed(0)}'),
                    Slider(
                      value: _damping,
                      min: 5.0,
                      max: 40.0,
                      divisions: 35,
                      onChanged: (v) {
                        setModalState(() => _damping = v);
                        setState(() => _damping = v);
                      },
                    ),
                    Text(
                        'Trigger Distance: ${_triggerDistance.toStringAsFixed(0)} px'),
                    Slider(
                      value: _triggerDistance,
                      min: 40.0,
                      max: 160.0,
                      divisions: 24,
                      onChanged: (v) {
                        setModalState(() => _triggerDistance = v);
                        setState(() => _triggerDistance = v);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
