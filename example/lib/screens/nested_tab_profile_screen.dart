import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

class NestedTabProfileScreen extends StatefulWidget {
  const NestedTabProfileScreen({super.key});

  @override
  State<NestedTabProfileScreen> createState() => _NestedTabProfileScreenState();
}

class _NestedTabProfileScreenState extends State<NestedTabProfileScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Independent controllers per tab!
  final RefreshController _tab1Controller = RefreshController();
  final RefreshController _tab2Controller = RefreshController();
  final RefreshController _tab3Controller = RefreshController();

  List<String> _posts = List.generate(10, (i) => 'Post #${i + 1}');
  final List<String> _media =
      List.generate(8, (i) => 'Design System Asset #${i + 1}');
  final List<String> _likes =
      List.generate(8, (i) => 'Starred Repository #${i + 1}');

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _tab1Controller.dispose();
    _tab2Controller.dispose();
    _tab3Controller.dispose();
    super.dispose();
  }

  Future<void> _onRefreshTab1() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    setState(() {
      _posts = List.generate(10, (i) => 'Updated Post #${i + 1}');
    });
    _tab1Controller.refreshCompleted();
  }

  Future<void> _onLoadTab1() async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    if (!mounted) return;
    setState(() {
      _posts.addAll(
        List.generate(5, (i) => 'Older Post #${_posts.length + i + 1}'),
      );
    });
    _tab1Controller.loadComplete();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color headerBg =
        isDark ? const Color(0xFF0E1117) : const Color(0xFFFFFFFF);
    final Color cardBg = isDark ? const Color(0xFF141720) : Colors.white;
    final Color borderColor =
        isDark ? const Color(0xFF252A36) : const Color(0xFFE2E8F0);
    final Color accentColor =
        isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7);

    return Scaffold(
      body: SafeArea(
        top: false,
        child: NestedScrollView(
          headerSliverBuilder:
              (BuildContext outerContext, bool innerBoxIsScrolled) {
            return <Widget>[
              // Wrap combined pinned SliverAppBar + bottom TabBar in SliverOverlapAbsorber
              // so inner TabBarView scrollables align cleanly right below the TabBar
              // and never bleed past the header into the status bar.
              SliverOverlapAbsorber(
                handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                  outerContext,
                ),
                sliver: SliverAppBar(
                  title: const Text('Developer Profile'),
                  pinned: true,
                  expandedHeight: 274,
                  backgroundColor: headerBg,
                  surfaceTintColor: Colors.transparent,
                  forceMaterialTransparency: false,
                  forceElevated: innerBoxIsScrolled,
                  flexibleSpace: FlexibleSpaceBar(
                    collapseMode: CollapseMode.pin,
                    background: ColoredBox(
                      color: headerBg,
                      child: SafeArea(
                        bottom: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 56, 20, 56),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Container(
                                width: 70,
                                height: 70,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: accentColor,
                                    width: 2.5,
                                  ),
                                  color: isDark
                                      ? const Color(0xFF181C26)
                                      : const Color(0xFFF1F5F9),
                                ),
                                child: const Center(
                                  child: Icon(Icons.person, size: 36),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            'Alex Rivera',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 4),
                                        Icon(
                                          Icons.verified,
                                          size: 16,
                                          color: Color(0xFF0284C7),
                                        ),
                                      ],
                                    ),
                                    const Text(
                                      '@alexrivera · Mobile Systems Architect',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        Flexible(
                                          child:
                                              _buildStat('1.4k', 'Following'),
                                        ),
                                        const SizedBox(width: 12),
                                        Flexible(
                                          child:
                                              _buildStat('42.8k', 'Followers'),
                                        ),
                                        const SizedBox(width: 12),
                                        Flexible(
                                          child: _buildStat('128', 'Repos'),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(49),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: headerBg,
                        border: Border(bottom: BorderSide(color: borderColor)),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicatorColor: accentColor,
                        labelColor:
                            isDark ? Colors.white : const Color(0xFF0F172A),
                        unselectedLabelColor: Colors.grey,
                        tabs: const [
                          Tab(text: 'Publications'),
                          Tab(text: 'Media'),
                          Tab(text: 'Bookmarks'),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ];
          },
          body: TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Posts with independent SmartScroll + SliverOverlapInjector
              Builder(
                builder: (BuildContext tabContext) {
                  return SmartScroll(
                    key: const PageStorageKey<String>('nested_tab_1'),
                    controller: _tab1Controller,
                    enablePullDown: true,
                    enablePullUp: true,
                    header: PlatformHeader(),
                    footer: const ClassicFooter(),
                    onRefresh: _onRefreshTab1,
                    onLoading: _onLoadTab1,
                    slivers: [
                      SliverOverlapInjector(
                        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                          tabContext,
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: SliverList.separated(
                          itemCount: _posts.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            return Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.article_outlined,
                                    color: isDark
                                        ? Colors.white70
                                        : const Color(0xFF0284C7),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      _posts[index],
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    '12m ago',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),

              // Tab 2: Media
              Builder(
                builder: (BuildContext tabContext) {
                  return SmartScroll(
                    key: const PageStorageKey<String>('nested_tab_2'),
                    controller: _tab2Controller,
                    enablePullDown: true,
                    header: PlatformHeader(),
                    onRefresh: () async {
                      await Future<void>.delayed(
                        const Duration(milliseconds: 700),
                      );
                      if (mounted) {
                        _tab2Controller.refreshCompleted();
                      }
                    },
                    slivers: [
                      SliverOverlapInjector(
                        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                          tabContext,
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: SliverList.builder(
                          itemCount: _media.length,
                          itemBuilder: (context, index) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Card(
                                child: ListTile(
                                  leading: const Icon(Icons.image_outlined),
                                  title: Text(
                                    _media[index],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),

              // Tab 3: Bookmarks
              Builder(
                builder: (BuildContext tabContext) {
                  return SmartScroll(
                    key: const PageStorageKey<String>('nested_tab_3'),
                    controller: _tab3Controller,
                    enablePullDown: true,
                    header: PlatformHeader(),
                    onRefresh: () async {
                      await Future<void>.delayed(
                        const Duration(milliseconds: 700),
                      );
                      if (mounted) {
                        _tab3Controller.refreshCompleted();
                      }
                    },
                    slivers: [
                      SliverOverlapInjector(
                        handle: NestedScrollView.sliverOverlapAbsorberHandleFor(
                          tabContext,
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: SliverList.builder(
                          itemCount: _likes.length,
                          itemBuilder: (context, index) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Card(
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.favorite_border,
                                    color: Color(0xFFEF4444),
                                  ),
                                  title: Text(
                                    _likes[index],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStat(String count, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          count,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: Colors.grey),
        ),
      ],
    );
  }
}
