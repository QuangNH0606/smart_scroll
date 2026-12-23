import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:smart_scroll/smart_scroll.dart';

class PlatformAdaptiveScreen extends StatefulWidget {
  const PlatformAdaptiveScreen({super.key});

  @override
  State<PlatformAdaptiveScreen> createState() => _PlatformAdaptiveScreenState();
}

class _PlatformAdaptiveScreenState extends State<PlatformAdaptiveScreen> {
  final RefreshController _controller = RefreshController();
  TargetPlatform _simulatedPlatform = defaultTargetPlatform;
  bool _simulateError = false;

  List<String> _items = List.generate(15, (i) => 'Record #${i + 1}');

  void _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1400));
    if (!mounted) return;
    if (_simulateError) {
      _controller.refreshFailed();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Simulated Network Error!'),
          backgroundColor: Colors.redAccent,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      setState(() {
        _items = List.generate(15, (i) => 'Refreshed Record #${i + 1}');
      });
      _controller.refreshCompleted();
    }
  }

  void _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 1000));
    if (!mounted) return;
    if (_simulateError) {
      _controller.loadFailed();
    } else {
      final start = _items.length;
      setState(() {
        _items.addAll(List.generate(6, (i) => 'Record #${start + i + 1}'));
      });
      _controller.loadComplete();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isApple = _simulatedPlatform == TargetPlatform.iOS ||
        _simulatedPlatform == TargetPlatform.macOS;

    return Theme(
      data: Theme.of(context).copyWith(platform: _simulatedPlatform),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Native Adaptive HIG'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SegmentedButton<TargetPlatform>(
                segments: const [
                  ButtonSegment(
                    value: TargetPlatform.iOS,
                    label: Text('Apple'),
                    icon: Icon(Icons.apple),
                  ),
                  ButtonSegment(
                    value: TargetPlatform.android,
                    label: Text('Android'),
                    icon: Icon(Icons.android),
                  ),
                ],
                selected: {_simulatedPlatform},
                onSelectionChanged: (newSelection) {
                  setState(() {
                    _simulatedPlatform = newSelection.first;
                  });
                },
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              // Info Header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                color: isApple
                    ? CupertinoColors.systemGrey6
                    : Theme.of(context)
                        .colorScheme
                        .primaryContainer
                        .withValues(alpha: 0.3),
                child: Row(
                  children: [
                    Icon(
                      isApple
                          ? CupertinoIcons.device_phone_portrait
                          : Icons.smartphone,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isApple
                            ? 'iOS Cupertino Preview: Winding Ticks Spinner + Multi-tier Haptics'
                            : 'Android Preview: Material 3 Dynamic Circular Progress Indicator',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    FilterChip(
                      label: const Text('Simulate Error',
                          style: TextStyle(fontSize: 11)),
                      selected: _simulateError,
                      onSelected: (val) {
                        setState(() => _simulateError = val);
                      },
                    ),
                  ],
                ),
              ),

              // Main List
              Expanded(
                child: SmartScroll(
                  controller: _controller,
                  enablePullDown: true,
                  enablePullUp: true,
                  header: PlatformHeader(),
                  footer: PlatformFooter(
                    onClick: () {
                      // Retry on tap when failed
                      _controller.requestLoading();
                    },
                  ),
                  onRefresh: _onRefresh,
                  onLoading: _onLoading,
                  child: ListView.builder(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isApple
                                ? CupertinoColors.activeBlue
                                    .withValues(alpha: 0.2)
                                : Theme.of(context)
                                    .colorScheme
                                    .secondaryContainer,
                            child: Icon(
                              isApple
                                  ? CupertinoIcons.checkmark_alt
                                  : Icons.check,
                              color: isApple
                                  ? CupertinoColors.activeBlue
                                  : Theme.of(context).colorScheme.primary,
                              size: 18,
                            ),
                          ),
                          title: Text(_items[index]),
                          subtitle: Text(
                            isApple
                                ? 'Pull down to experience Apple Rubber-band'
                                : 'Pull down to see Material scale indicator',
                            style: const TextStyle(fontSize: 12),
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
    );
  }
}
