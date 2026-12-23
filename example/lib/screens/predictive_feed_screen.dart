import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

class PredictiveFeedScreen extends StatefulWidget {
  const PredictiveFeedScreen({super.key});

  @override
  State<PredictiveFeedScreen> createState() => _PredictiveFeedScreenState();
}

class _PredictiveFeedScreenState extends State<PredictiveFeedScreen> {
  final RefreshController _controller = RefreshController();
  bool _enablePredictive = true;
  double _preloadThreshold = 400.0;
  int _prefetchCount = 0;

  List<FeedArticle> _articles = List.generate(
    10,
    (i) => FeedArticle(
      id: i + 1,
      title: 'Breaking Tech & Flutter 2026: Edition #${i + 1}',
      category: i % 2 == 0 ? 'Engineering' : 'Mobile Design',
      readTime: '${3 + (i % 5)} min read',
      likes: 120 + i * 15,
    ),
  );

  void _onRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;
    setState(() {
      _prefetchCount = 0;
      _articles = List.generate(
        10,
        (i) => FeedArticle(
          id: i + 1,
          title: 'Fresh Tech & Flutter 2026: Edition #${i + 1}',
          category: i % 2 == 0 ? 'Engineering' : 'Mobile Design',
          readTime: '${3 + (i % 5)} min read',
          likes: 150 + i * 12,
        ),
      );
    });
    _controller.refreshCompleted();
  }

  void _onLoading() async {
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final start = _articles.length;
    setState(() {
      _prefetchCount++;
      _articles.addAll(
        List.generate(
          8,
          (i) => FeedArticle(
            id: start + i + 1,
            title: 'Continuous Innovation Stream: Story #${start + i + 1}',
            category: (start + i) % 2 == 0 ? 'Architecture' : 'Performance',
            readTime: '${2 + (i % 4)} min read',
            likes: 80 + i * 22,
          ),
        ),
      );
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Predictive Infinite Feed'),
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _showSettingsDialog,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // Banner explaining Predictive Pre-fetching
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: _enablePredictive
                  ? const Color(0xFF10B981).withValues(alpha: 0.12)
                  : Colors.grey.withValues(alpha: 0.12),
              child: Row(
                children: [
                  Icon(
                    _enablePredictive ? Icons.bolt : Icons.pause_circle_outline,
                    color: _enablePredictive
                        ? const Color(0xFF10B981)
                        : Colors.grey,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _enablePredictive
                              ? 'Predictive Pre-fetching is ACTIVE'
                              : 'Predictive Pre-fetching is OFF',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: _enablePredictive
                                ? const Color(0xFF047857)
                                : Colors.grey.shade700,
                          ),
                        ),
                        Text(
                          _enablePredictive
                              ? 'Prefetches the next page silently ${_preloadThreshold.toInt()}px before the bottom — zero waiting!'
                              : 'Classic mode: triggers load-more only after reaching the very bottom.',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _enablePredictive,
                    onChanged: (val) {
                      setState(() => _enablePredictive = val);
                    },
                  ),
                ],
              ),
            ),

            // Stream Metric Counter
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'TOTAL ARTICLES: ${_articles.length}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'PREFETCHES: $_prefetchCount',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF10B981)),
                    ),
                  ),
                ],
              ),
            ),

            // Scroll List
            Expanded(
              child: RefreshConfiguration(
                enablePredictiveLoading: _enablePredictive,
                preloadThreshold: _preloadThreshold,
                child: SmartScroll(
                  controller: _controller,
                  enablePullDown: true,
                  enablePullUp: true,
                  header: PlatformHeader(),
                  footer: const PlatformFooter(),
                  onRefresh: _onRefresh,
                  onLoading: _handleManualOrAutoLoading,
                  child: ListView.builder(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    itemCount: _articles.length,
                    itemBuilder: (context, index) {
                      final article = _articles[index];
                      return _buildArticleCard(article, isDark);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _handleManualOrAutoLoading() {
    _onLoading();
  }

  Widget _buildArticleCard(FeedArticle article, bool isDark) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .primary
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    article.category.toUpperCase(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  article.readTime,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              article.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: Colors.indigo.shade100,
                  child: Text(
                    '${article.id}',
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.indigo),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Author #${article.id}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const Spacer(),
                const Icon(Icons.favorite_border, size: 16, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  '${article.likes}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Predictive Pre-fetch Settings'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Preload Threshold: ${_preloadThreshold.toInt()} px'),
                  const SizedBox(height: 4),
                  const Text(
                    'Distance from the bottom edge that triggers background page prefetching.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                  Slider(
                    value: _preloadThreshold,
                    min: 100.0,
                    max: 1200.0,
                    divisions: 11,
                    onChanged: (v) {
                      setDialogState(() => _preloadThreshold = v);
                      setState(() => _preloadThreshold = v);
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class FeedArticle {
  final int id;
  final String title;
  final String category;
  final String readTime;
  final int likes;

  FeedArticle({
    required this.id,
    required this.title,
    required this.category,
    required this.readTime,
    required this.likes,
  });
}
