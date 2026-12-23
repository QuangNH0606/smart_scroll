# smart_scroll

[![pub package](https://img.shields.io/pub/v/smart_scroll.svg)](https://pub.dev/packages/smart_scroll)
[![pub points](https://img.shields.io/pub/points/smart_scroll)](https://pub.dev/packages/smart_scroll/score)
[![pub likes](https://img.shields.io/pub/likes/smart_scroll)](https://pub.dev/packages/smart_scroll)
[![license](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A 120Hz pull-to-refresh, infinite pagination, and O(1)-memory scroll engine for Flutter. Works directly with `ListView`, `GridView`, `CustomScrollView`, `NestedScrollView`, and horizontal carousels.

## Highlights

- **Controller-less async API (`SmartScroll.async`)** — No `RefreshController` instantiation or disposal for standard feeds. Return `true`/`false` to signal pagination completion, or throw to transition to a retryable error state.
- **O(1) memory sliding-window pagination (`WindowedPaginationController`)** — Keeps at most `maxItemsInMemory` item models in RAM. Evicted items keep their exact place, and `loadRange` brings them back when the user scrolls to them.
- **Zero-jump bidirectional scroll (`SmartBidirectionalScroll`)** — Uses Flutter's dual-sliver `center` anchor so prepending variable-height chat or timeline history causes an exact `0.0px` viewport shift.
- **Fast-fling hydration shield (`FastScrollShield`, `SmartScrollMemoryGovernor`)** — Defers heavy subtree or image hydration when fling velocity exceeds a threshold and trims `ImageCache` on OS memory-pressure notifications.
- **Velocity-adaptive predictive prefetch** — Scales background load-more lead distance dynamically from smoothed scroll velocity and rolling fetch latency.
- **120Hz physics & native indicators** — Analytical inverse-hyperbolic `RubberBandMath`, platform-adaptive iOS Cupertino / Android Material 3 indicators, horizontal axis support, and zero per-frame parent rebuilds.

## Core & v1.1 Engine Showcase

Recorded on real 120Hz hardware running [`example/`](example/README.md).

| Controller-less Async (`SmartScroll.async`) | O(1) Memory Benchmark (60/60 RAM Cap) | Zero-Jump Bidirectional Chat (0.0px) |
| :---: | :---: | :---: |
| <img src="doc/assets/gif/async_quickstart.gif" width="230" alt="SmartScroll.async demo" /> | <img src="doc/assets/gif/memory_benchmark.gif" width="230" alt="O(1) Memory Benchmark demo" /> | <img src="doc/assets/gif/bidirectional_chat.gif" width="230" alt="Bidirectional Chat demo" /> |

## Installation

```bash
flutter pub add smart_scroll
```

Or add it to `pubspec.yaml`:

```yaml
dependencies:
  smart_scroll: ^1.1.0
```

## Quick Start

### Async Mode (Recommended)

`SmartScroll.async` manages the internal controller lifecycle automatically. Returning `true` from `onAsyncLoading` marks the page complete; returning `false` transitions the footer to `noMore`; throwing transitions to `failed`.

```dart
import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final List<String> _items = List.generate(15, (i) => 'Item #${i + 1}');
  int _page = 1;

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    setState(() {
      _page = 1;
      _items
        ..clear()
        ..addAll(List.generate(15, (i) => 'Item #${i + 1}'));
    });
  }

  Future<bool> _loadMore() async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    setState(() {
      _page++;
      final start = _items.length;
      _items.addAll(List.generate(10, (i) => 'Item #${start + i + 1}'));
    });
    return _page < 5;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SmartScroll.async(
        header: PlatformHeader(),
        footer: const PlatformFooter(),
        onAsyncRefresh: _refresh,
        onAsyncLoading: _loadMore,
        child: ListView.builder(
          itemCount: _items.length,
          itemBuilder: (context, index) => ListTile(title: Text(_items[index])),
        ),
      ),
    );
  }
}
```

Further pages load as the user nears the end. While the list or grid is too short to scroll, they load one after another until it fills the viewport. This stops at the last page, at a failed load, or when a page adds nothing. If you show placeholder rows before the first page, set `isInitialLoading: true` so they are not mistaken for content. `enablePredictiveLoading: false` turns automatic loading off.

### Controller Mode

Pass an explicit `RefreshController` when you need programmatic triggers (`requestRefresh()`, `resetNoData()`) or reactive overscroll listeners (`headerOffsetNotifier`).

```dart
class ControlledFeedPage extends StatefulWidget {
  const ControlledFeedPage({super.key});

  @override
  State<ControlledFeedPage> createState() => _ControlledFeedPageState();
}

class _ControlledFeedPageState extends State<ControlledFeedPage> {
  final RefreshController _controller = RefreshController();
  final List<String> _items = List.generate(15, (i) => 'Article #${i + 1}');

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    _controller.refreshCompleted(resetFooterState: true);
  }

  Future<void> _onLoading() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted) return;
    setState(() => _items.add('Article #${_items.length + 1}'));
    _controller.loadComplete();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SmartScroll(
        controller: _controller,
        enablePullDown: true,
        enablePullUp: true,
        header: const WaterDropHeader(),
        footer: const ClassicFooter(),
        onRefresh: _onRefresh,
        onLoading: _onLoading,
        child: ListView.builder(
          itemCount: _items.length,
          itemBuilder: (_, i) => ListTile(title: Text(_items[i])),
        ),
      ),
    );
  }
}
```

## Indicators

| Platform Adaptive (iOS / Android) | WaterDrop & Bezier Presets | 120Hz Builder & Offset Notifier |
| :---: | :---: | :---: |
| <img src="doc/assets/gif/indicator_adaptive.gif" width="230" alt="Platform Adaptive indicator" /> | <img src="doc/assets/gif/indicator_presets.gif" width="230" alt="WaterDrop and Bezier indicators" /> | <img src="doc/assets/gif/indicator_builder.gif" width="230" alt="120Hz Builder and headerOffsetNotifier" /> |

| Indicator | Role | Notes |
| :--- | :--- | :--- |
| `PlatformHeader` / `PlatformFooter` | Adaptive | iOS Cupertino winding ticks + haptics; Android Material 3 |
| `WaterDropHeader` | Header | Elastic droplet animation with status badges |
| `WaterDropMaterialHeader` | Header | Floating Material-styled droplet |
| `MaterialClassicHeader` | Header | Elevated Material 3 circular progress indicator (`RefreshStyle.Front`) |
| `BezierCircleHeader` | Header | Curved bezier surface with radial progress |
| `ClassicHeader` / `ClassicFooter` | Both | Arrow icon with localized status labels |
| `TwoLevelHeader` | Header | Deep overscroll gesture to reveal a full-screen second floor |
| `LinkHeader` / `LinkFooter` | Both | Renders indicator state outside the scroll viewport |
| `BuilderHeader` / `BuilderFooter` | Custom | Exposes `dragProgress`, `offset`, `triggered`, and `mode` at 120Hz |

### Custom 120Hz Indicators

`BuilderHeader` and `RefreshController.headerOffsetNotifier` stream overscroll updates via `ValueListenable` without rebuilding the parent widget tree:

```dart
SmartScroll(
  controller: _controller,
  header: BuilderHeader(
    height: 72,
    builder: (context, data) {
      return Center(
        child: Text(
          data.mode == RefreshStatus.refreshing
              ? 'Refreshing...'
              : data.triggered
                  ? 'Release to refresh'
                  : 'Pull ${(data.dragProgress.clamp(0.0, 1.0) * 100).round()}%',
        ),
      );
    },
  ),
  child: ListView(...),
);

// Observe drag offset outside the list (e.g. AppBar progress bar)
ValueListenableBuilder<double>(
  valueListenable: _controller.headerOffsetNotifier,
  builder: (context, offset, _) => LinearProgressIndicator(
    value: (offset / 80.0).clamp(0.0, 1.0),
  ),
);
```

## Real-World Production Patterns

| E-Commerce GridView Pagination | Mailbox Swipe (`Dismissible` + Scroll) | Network Error & Retry Recovery |
| :---: | :---: | :---: |
| <img src="doc/assets/gif/ecommerce_grid.gif" width="230" alt="E-Commerce GridView demo" /> | <img src="doc/assets/gif/mailbox_swipe.gif" width="230" alt="Mailbox Swipe Inbox demo" /> | <img src="doc/assets/gif/error_recovery.gif" width="230" alt="Error and Empty Recovery demo" /> |

## Advanced Layouts

| Nested Multi-Tab (`NestedScrollView`) | Horizontal Axis (`Axis.horizontal`) | Second Floor (`TwoLevelHeader`) |
| :---: | :---: | :---: |
| <img src="doc/assets/gif/nested_tabs.gif" width="230" alt="Nested Multi-Tab demo" /> | <img src="doc/assets/gif/horizontal_axis.gif" width="230" alt="Horizontal Axis SmartScroll demo" /> | <img src="doc/assets/gif/two_level.gif" width="230" alt="TwoLevel Second Floor demo" /> |

## Engine Guides

### O(1) Memory Pagination & Fast-Scroll Shield

Combine `WindowedPaginationController`, `FastScrollShield`, and `SmartScrollMemoryGovernor` for long, media-heavy feeds:

```dart
late final _windowController = WindowedPaginationController<Post>(
  initialItems: initialPosts,
  maxItemsInMemory: 60,
  estimatedItemExtent: 112.0,
  // Brings evicted posts back when the user scrolls to them.
  loadRange: (start, count) => api.fetchPosts(offset: start, limit: count),
);

SmartScrollMemoryGovernor(
  child: SmartScroll.async(
    controller: _refreshController,
    onAsyncLoading: () async {
      final posts = await api.fetchPosts(
        offset: _windowController.totalVirtualCount,
        limit: 20,
      );
      _windowController.appendPage(posts);
      return posts.length == 20; // false: no more data
    },
    slivers: [
      WindowedSliverList<Post>(
        controller: _windowController,
        keyOf: (post, _) => post.id,
        placeholderBuilder: (context, index) => const PostSkeletonCard(),
        itemBuilder: (context, post, virtualIndex, windowIndex) {
          return FastScrollShield(
            velocityThreshold: 2600.0,
            placeholder: const PostSkeletonCard(),
            child: HeavyMediaPostCard(post: post),
          );
        },
      ),
    ],
  ),
);
```

- `WindowedSliverList` listens to the controller itself and measures variable-height items. Set `itemExtent` when every item has the same extent.
- Ranges start at a multiple of `restorePageSize` (a quarter of `maxItemsInMemory` by default), so they map to a page-based API. Failed loads are retried automatically; `restoreError` and `retryRestore()` let you show and retry them.
- **Without `loadRange`, evicted items leave empty space** until you restore them with `prependPage`, `appendPage` or `setWindowAt`.
- Item models and widgets are capped. Extents are not: they take 16 bytes per item, about 1.6 MB for 100,000 items.
- After a jump into items that were never measured, visible rows can shift once when the items load, because their real heights replace the estimate.

### Zero-Jump Bidirectional Chat

`SmartBidirectionalScroll` anchors `trailingItems[0]` at the viewport's `center` sliver so prepending variable-height items to `leadingItems` expands upward with `0.0px` shift:

```dart
SmartBidirectionalScroll<ChatMessage>(
  leadingItems: _olderMessages,
  trailingItems: _newerMessages,
  onAsyncLoadOlder: _fetchOlderHistory,
  onAsyncLoadNewer: _fetchNewerMessages,
  footer: const PlatformFooter(),
  itemBuilder: (context, message, relativeIndex) {
    return ChatBubble(message: message);
  },
);
```

- Older items load automatically when the user scrolls within `olderPreloadDistance` (400 px by default) of the oldest one. Set it to `0` to load only on a pull.
- A load that adds nothing to `leadingItems` is taken as the end of the history. After that, only a pull past the edge asks again. A failed load is retried by the next drag.
- Give the widget a different `key` for each conversation.

### Global Configuration & Velocity-Adaptive Prefetch

Wrap `MaterialApp` in `RefreshConfiguration` to share defaults across every `SmartScroll` descendant:

```dart
RefreshConfiguration(
  headerBuilder: () => PlatformHeader(),
  footerBuilder: () => const PlatformFooter(),
  headerTriggerDistance: 80.0,
  enablePredictiveLoading: true,
  enableVelocityAdaptivePrefetch: true,
  preloadThreshold: 240.0,
  estimatedFetchDuration: const Duration(milliseconds: 450),
  maxPredictiveThreshold: 2400.0,
  enableRefreshVibrate: true,
  enableScrollWhenRefreshCompleted: true,
  enableLoadingWhenFailed: true,
  child: MaterialApp(
    // ...
  ),
);
```

### Localization

```dart
MaterialApp(
  localizationsDelegates: const [
    RefreshLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: const [
    Locale('en'),
    Locale('zh'),
    Locale('vi'),
  ],
);
```

## Full Example Catalog (18 Interactive Demos)

See [`example/README.md`](example/README.md) for all **17 recorded GIFs** (including Predictive Pre-fetch Feed, Physics Studio, Live Crypto Ticker, Catalog Search & Filter, and Sliver Hero Composition).

```bash
cd example && flutter pub get && flutter run
```

## ScrollView Child Rules

Pass a direct `ScrollView` (`ListView`, `GridView`, `CustomScrollView`) as `child` so `SmartScroll` can extract its slivers cleanly:

```dart
// Preferred: wrap SmartScroll in Scrollbar
Scrollbar(
  child: SmartScroll.async(
    onAsyncRefresh: _refresh,
    child: ListView.builder(...),
  ),
);

// Avoid: wrapping the ScrollView before passing it to SmartScroll
SmartScroll.async(
  onAsyncRefresh: _refresh,
  child: Scrollbar(
    child: ListView.builder(...),
  ),
);
```

### App bars and custom slivers

Pass `slivers` to combine app bars, banners and lists. The header opens below the pinned bars at the start, and the footer comes last:

```dart
SmartScroll.async(
  onAsyncRefresh: _refresh,
  onAsyncLoading: _loadMore,
  isEmpty: posts.isEmpty,
  emptyBuilder: (context) => const EmptyView(),
  slivers: [
    const SliverAppBar(title: Text('Posts'), pinned: true),
    const SliverToBoxAdapter(child: PromoBanner()),
    SliverList.builder(
      itemCount: posts.length,
      itemBuilder: (context, index) => PostTile(posts[index]),
    ),
  ],
);
```

- `SliverAppBar`, `CupertinoSliverNavigationBar` and `SliverPersistentHeader` at the start stay visible while the loading, empty or error view replaces the rest.
- A bar wrapped in your own widget cannot be recognized. Set `leadingSliverCount` to the number of slivers at the start that are pinned bars.
- List the bar and the content separately. If both are in one `SliverMainAxisGroup`, a header that takes up space opens above the group and pushes the bar down.
- With both `slivers` and `child`, the slivers of `child` follow those in `slivers`.
- To use `center` or `anchor`, pass a `CustomScrollView` as `child`. The header then opens before its first sliver.

For animated or reorderable lists, place `SliverAnimatedList` or `SliverReorderableList` inside a `CustomScrollView`.

## API Reference

<details>
<summary>SmartScroll</summary>

| Property | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `child` | `Widget?` | `null` | Direct `ScrollView` (`ListView`, `GridView`, `CustomScrollView`) |
| `slivers` | `List<Widget>?` | `null` | Slivers between header and footer, before those of `child` |
| `leadingSliverCount` | `int?` | Detected | How many slivers at the start are pinned app bars |
| `controller` | `RefreshController` | Auto in `.async` | Controls refresh/load state and reactive offset notifiers |
| `header` / `footer` | `Widget?` | `RefreshConfiguration` | Refresh header and load-more footer indicators |
| `enablePullDown` | `bool` | `true` | Enable pull-to-refresh |
| `enablePullUp` | `bool` | `false` | Enable load-more pagination |
| `enableTwoLevel` | `bool` | `false` | Enable deep pull-down second floor |
| `onRefresh` / `onLoading` | `VoidCallback?` | `null` | Manual-controller callbacks |
| `onAsyncRefresh` | `Future<void> Function()?` | `null` | Async refresh with automatic completion and failure handling |
| `onAsyncLoading` | `Future<bool> Function()?` | `null` | Async load-more (`true` = more pages, `false` = `noMore`, throw = `failed`) |
| `refreshTimeout` / `loadTimeout` | `Duration?` | `null` | Automatically fails stuck requests after the given duration |
| `scrollDirection` | `Axis?` | `Axis.vertical` | Supports `Axis.vertical` and `Axis.horizontal` |

</details>

<details>
<summary>RefreshController</summary>

| Member | Description |
| :--- | :--- |
| `requestRefresh()` / `requestLoading()` | Programmatically trigger refresh or load-more |
| `refreshCompleted({bool resetFooterState = false})` | Complete refresh, optionally resetting `noMore` |
| `refreshFailed()` / `refreshToIdle()` | Transition header to failed or idle |
| `loadComplete()` / `loadFailed()` / `loadNoData()` | Transition footer state |
| `resetNoData()` / `resetAll()` | Reset no-data state or reset both indicators to idle |
| `twoLevelComplete()` | Close an open second floor view |
| `headerOffsetNotifier` / `footerOffsetNotifier` | `ValueListenable<double>` reporting live overscroll pixels |

</details>

<details>
<summary>v1.1 Engine Classes</summary>

| Class | Purpose |
| :--- | :--- |
| `WindowedPaginationController<T>` | Caps live models in RAM at `maxItemsInMemory` and restores evicted items through `loadRange` |
| `WindowedSliverList<T>` | Shows a windowed list without recreating or moving mounted items |
| `SmartBidirectionalScroll<T>` | Dual-sliver `center` anchor timeline with `0.0px` shift on prepend |
| `FastScrollShield` | Renders `placeholder` while fling velocity exceeds `velocityThreshold` |
| `SmartScrollMemoryGovernor` | Trims `ImageCache` automatically on OS `didHaveMemoryPressure` |
| `RubberBandMath` | Analytical inverse-hyperbolic Apple UIKit rubber-band elasticity utilities |

</details>

## Upgrading from v1.0.x

v1.1 is backward-compatible with v1.0.x. All existing `SmartScroll`, `RefreshController`, `RefreshConfiguration`, and indicator APIs remain unchanged. You can adopt `SmartScroll.async`, `enableVelocityAdaptivePrefetch`, `WindowedPaginationController`, and `SmartBidirectionalScroll` incrementally.

## Contributing & License

Contributions are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md).

Originally inspired by [flutter_pulltorefresh](https://github.com/peng8350/flutter_pulltorefresh) and [SmartRefreshLayout](https://github.com/scwang90/SmartRefreshLayout). Licensed under the [MIT License](LICENSE).
