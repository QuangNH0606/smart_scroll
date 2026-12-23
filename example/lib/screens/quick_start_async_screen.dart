import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

import '../theme/glass_widgets.dart';

class _ReleaseNote {
  const _ReleaseNote({
    required this.id,
    required this.title,
    required this.summary,
    required this.tag,
  });

  final int id;
  final String title;
  final String summary;
  final String tag;
}

/// Demonstrates the controller-less [SmartScroll.async] constructor.
class QuickStartAsyncScreen extends StatefulWidget {
  const QuickStartAsyncScreen({super.key});

  @override
  State<QuickStartAsyncScreen> createState() => _QuickStartAsyncScreenState();
}

class _QuickStartAsyncScreenState extends State<QuickStartAsyncScreen> {
  static const int _kMaxPages = 3;
  static const int _kPageSize = 8;

  int _page = 1;
  bool _simulateError = false;
  late List<_ReleaseNote> _items;

  @override
  void initState() {
    super.initState();
    _items = _buildPage(1);
  }

  List<_ReleaseNote> _buildPage(int page) {
    const tags = ['ENGINE', 'PHYSICS', 'MEMORY', 'UX'];
    final start = (page - 1) * _kPageSize;
    return List.generate(_kPageSize, (i) {
      final index = start + i + 1;
      return _ReleaseNote(
        id: index,
        title: 'Async Pipeline Entry #$index',
        summary:
            'Fetched via SmartScroll.async without managing RefreshController.',
        tag: tags[index % tags.length],
      );
    });
  }

  Future<void> _onAsyncRefresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 850));
    if (_simulateError) {
      throw Exception('Simulated network timeout');
    }
    if (!mounted) return;
    setState(() {
      _page = 1;
      _items = _buildPage(1);
    });
  }

  Future<bool> _onAsyncLoading() async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (_simulateError) {
      throw Exception('Simulated pagination failure');
    }
    if (!mounted) return false;

    final nextPage = _page + 1;
    setState(() {
      _page = nextPage;
      _items.addAll(_buildPage(nextPage));
    });
    return _page < _kMaxPages;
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
          title: const Text('SmartScroll.async'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilterChip(
                label: const Text('Simulate Error',
                    style: TextStyle(fontSize: 11.5)),
                selected: _simulateError,
                onSelected: (val) => setState(() => _simulateError = val),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: GlassPanel(
                  borderRadius: 12,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Page $_page of $_kMaxPages  ·  Controller-less async mode',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13.5, color: muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SmartScroll.async(
                  header: PlatformHeader(),
                  footer: const PlatformFooter(),
                  onAsyncRefresh: _onAsyncRefresh,
                  onAsyncLoading: _onAsyncLoading,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      return GlassPanel(
                        borderRadius: 14,
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.black.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '#${item.id}',
                                style: TextStyle(
                                  fontSize: 12,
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
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.title,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            color: ink,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        item.tag,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: 0.6,
                                          color: muted,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    item.summary,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: muted,
                                      height: 1.4,
                                    ),
                                  ),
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
            ],
          ),
        ),
      ),
    );
  }
}
