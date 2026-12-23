# smart_scroll

[![pub package](https://img.shields.io/pub/v/smart_scroll.svg)](https://pub.dev/packages/smart_scroll)
[![pub points](https://img.shields.io/pub/points/smart_scroll)](https://pub.dev/packages/smart_scroll/score)
[![pub likes](https://img.shields.io/pub/likes/smart_scroll)](https://pub.dev/packages/smart_scroll)

Pull-to-refresh and load-more for Flutter lists.

Wrap a `ListView`, `GridView` or `CustomScrollView` in `SmartScroll`, give it a refresh function and a load-more function, and it handles the gestures, the indicators and the loading, failed and "no more data" states.

| Refresh and load more | Indicators | Grid |
| :---: | :---: | :---: |
| <img src="doc/assets/gif/async_quickstart.gif" width="230" alt="Pull to refresh and load more in a list" /> | <img src="doc/assets/gif/indicator_presets.gif" width="230" alt="Built-in refresh headers" /> | <img src="doc/assets/gif/ecommerce_grid.gif" width="230" alt="Pull to refresh and load more in a grid" /> |

## Features

- Pull down to refresh, and load more at the end of the list
- Ready-made headers and footers, including a pair that adapts to the platform, or build your own
- Loading, empty and error views for the first page
- Retry after a failed load, by scrolling on or tapping the footer
- Vertical, horizontal and reversed lists, slivers with app bars, and `NestedScrollView`
- Two-way loading for chats, and a "second floor" page behind the list
- Indicator texts in 14 languages
- Android, iOS, web, macOS, Windows and Linux

## Installation

```bash
flutter pub add smart_scroll
```

Requires Flutter 3.27 or later.

## Quick start

```dart
import 'package:flutter/material.dart';
import 'package:smart_scroll/smart_scroll.dart';

class PostsPage extends StatefulWidget {
  const PostsPage({super.key});

  @override
  State<PostsPage> createState() => _PostsPageState();
}

class _PostsPageState extends State<PostsPage> {
  List<String> _posts = List.generate(20, (i) => 'Post ${i + 1}');

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(seconds: 1)); // Call your API here.
    if (!mounted) return;
    setState(() => _posts = List.generate(20, (i) => 'Post ${i + 1}'));
  }

  Future<bool> _loadMore() async {
    await Future<void>.delayed(const Duration(seconds: 1)); // Call your API here.
    if (!mounted) return false;
    setState(() {
      final start = _posts.length;
      _posts.addAll(List.generate(20, (i) => 'Post ${start + i + 1}'));
    });
    return _posts.length < 100; // false: there is no more data
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Posts')),
      body: SmartScroll.async(
        onAsyncRefresh: _refresh,
        onAsyncLoading: _loadMore,
        child: ListView.builder(
          itemCount: _posts.length,
          itemBuilder: (context, i) => ListTile(title: Text(_posts[i])),
        ),
      ),
    );
  }
}
```

That is all most screens need. The result of each function decides what is shown:

| Function | Completes | Returns `false` | Throws |
| :--- | :--- | :--- | :--- |
| `onAsyncRefresh` | Header closes, load-more starts over | | Header shows "failed", then closes |
| `onAsyncLoading` | `true`: ready for the next page | Footer shows "no more data" | Footer shows "failed"; scrolling on or tapping it retries |

Leave out either function to turn that gesture off.

Pages load shortly before the user reaches the end, and one after another while the list is too short to scroll. Set `enablePredictiveLoading: false` to load only at the end.

## First page: loading, empty and error

Tell `SmartScroll` which state the first page is in, and it shows the matching view instead of the content:

```dart
SmartScroll.async(
  isInitialLoading: _isLoading,
  initialError: _posts.isEmpty ? _error : null,
  isEmpty: _posts.isEmpty,
  initialLoadingBuilder: (context) =>
      const Center(child: CircularProgressIndicator()),
  initialErrorBuilder: (context, error) =>
      Center(child: Text('Could not load posts: $error')),
  emptyBuilder: (context) => const Center(child: Text('No posts yet')),
  onAsyncRefresh: _refresh,
  onAsyncLoading: _loadMore,
  child: ListView.builder(
    itemCount: _posts.length,
    itemBuilder: (context, i) => ListTile(title: Text(_posts[i])),
  ),
);
```

You load the first page yourself, for example in `initState`. The user can still pull to refresh in the empty and error views.

If you show placeholder rows in the list instead, set `isInitialLoading: true` meanwhile, so that they are not mistaken for content.

## Using a controller

Create a `RefreshController` to start a refresh from code, or to report results yourself.

```dart
final _controller = RefreshController(initialRefresh: true); // refresh on open

SmartScroll.async(
  controller: _controller,
  onAsyncRefresh: _refresh,
  child: list,
);

_controller.requestRefresh(); // e.g. from a button
_controller.dispose(); // in State.dispose
```

With the plain `SmartScroll` constructor, the callbacks do not report a result, so you call the controller when the work is done. Load-more is off by default here:

```dart
SmartScroll(
  controller: _controller,
  enablePullUp: true,
  onRefresh: () async {
    await _fetchFirstPage();
    _controller.refreshCompleted(resetFooterState: true);
  },
  onLoading: () async {
    final hasMore = await _fetchNextPage();
    hasMore ? _controller.loadComplete() : _controller.loadNoData();
  },
  child: list,
);
```

Call `refreshFailed()` or `loadFailed()` when a request fails, otherwise the indicator keeps spinning.

## Headers and footers

```dart
SmartScroll.async(
  header: const WaterDropHeader(),
  footer: const ClassicFooter(),
  onAsyncRefresh: _refresh,
  onAsyncLoading: _loadMore,
  child: list,
);
```

Without these, iOS gets `ClassicHeader`, other platforms get `MaterialClassicHeader`, and the footer is `ClassicFooter`.

| Header | Look |
| :--- | :--- |
| `PlatformHeader` | Cupertino spinner on iOS and macOS, Material elsewhere |
| `ClassicHeader` | Arrow icon with a text |
| `MaterialClassicHeader` | Material spinner floating above the list |
| `WaterDropHeader` | Drop that stretches while pulling |
| `WaterDropMaterialHeader` | Material spinner in a falling drop |
| `BezierHeader`, `BezierCircleHeader` | Curved background |
| `TwoLevelHeader` | Opens a [second floor](#second-floor) |
| `LinkHeader` | Shows the state in a widget outside the list |
| `BuilderHeader`, `CustomHeader` | Your own |

| Footer | Look |
| :--- | :--- |
| `ClassicFooter` | Icon with a text |
| `PlatformFooter` | Cupertino or Material spinner |
| `LinkFooter` | Shows the state in a widget outside the list |
| `BuilderFooter`, `CustomFooter` | Your own |

`loadStyle` controls when a footer takes up space: `ShowAlways`, `HideAlways` or `ShowWhenLoading`.

### Your own header

`BuilderHeader` gives you the state and how far the user has pulled:

```dart
BuilderHeader(
  height: 72,
  builder: (context, data) => Center(
    child: Text(
      data.mode == RefreshStatus.refreshing
          ? 'Refreshing...'
          : data.triggered
              ? 'Release to refresh'
              : 'Pull down',
    ),
  ),
);
```

`data.dragProgress` runs from 0 to 1 at the trigger point and beyond, for driving an animation. To follow the pull outside the list, listen to `RefreshController.headerOffsetNotifier`.

### Defaults for the whole app

```dart
RefreshConfiguration(
  headerBuilder: () => PlatformHeader(),
  footerBuilder: () => const PlatformFooter(),
  headerTriggerDistance: 80, // how far to pull before a refresh starts
  hideFooterWhenNotFull: true, // hide the footer while the list is short
  child: MaterialApp(home: home),
);
```

### Languages

Add the delegate to translate the indicator texts. Supported are `de`, `en`, `es`, `fr`, `it`, `ja`, `ko`, `nl`, `pt`, `ru`, `sv`, `uk`, `vi` and `zh` (simplified and traditional).

```dart
MaterialApp(
  localizationsDelegates: const [
    RefreshLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: const [Locale('en'), Locale('vi')],
  home: home,
);
```

You can also pass texts directly, such as `ClassicHeader(idleText: 'Pull down')`.

## Layouts

| App bar with tabs | Horizontal | Second floor | Chat |
| :---: | :---: | :---: | :---: |
| <img src="doc/assets/gif/nested_tabs.gif" width="180" alt="Tabs in a NestedScrollView" /> | <img src="doc/assets/gif/horizontal_axis.gif" width="180" alt="Horizontal list" /> | <img src="doc/assets/gif/two_level.gif" width="180" alt="Second floor" /> | <img src="doc/assets/gif/bidirectional_chat.gif" width="180" alt="Chat that loads older messages" /> |

### Pass the list directly

`SmartScroll` adds its header and footer to the list you pass as `child`, so the list must not be wrapped in another widget. Put wrappers outside:

```dart
// Right
Scrollbar(
  child: SmartScroll.async(onAsyncRefresh: _refresh, child: ListView()),
);

// Wrong: SmartScroll cannot see the list
SmartScroll.async(
  onAsyncRefresh: _refresh,
  child: Scrollbar(child: ListView()),
);
```

Direction, `reverse` and padding are taken from the list. For a horizontal one, set `scrollDirection: Axis.horizontal` on it.

### App bars and slivers

Pass `slivers` to combine app bars, banners and lists. The header opens below the pinned bars at the start, and the footer comes last:

```dart
SmartScroll.async(
  onAsyncRefresh: _refresh,
  onAsyncLoading: _loadMore,
  slivers: [
    const SliverAppBar(title: Text('Posts'), pinned: true),
    const SliverToBoxAdapter(child: Text('Banner')),
    SliverList.builder(
      itemCount: _posts.length,
      itemBuilder: (context, i) => ListTile(title: Text(_posts[i])),
    ),
  ],
);
```

- App bars at the start stay visible in the loading, empty and error views.
- An app bar wrapped in your own widget cannot be recognized. Set `leadingSliverCount` to the number of slivers at the start that are pinned bars.
- List the bar and the content separately. If both are in one `SliverMainAxisGroup`, a header that takes up space pushes the bar down.
- With both `slivers` and `child`, the slivers of `child` come after those in `slivers`.
- To use `center` or `anchor`, pass a `CustomScrollView` as `child`.

In a `NestedScrollView`, put one `SmartScroll` in each tab, as in the [tabs demo](example/lib/screens/nested_tab_profile_screen.dart).

### Second floor

Pulling further than for a refresh opens a full page behind the list:

```dart
SmartScroll(
  controller: _controller,
  enableTwoLevel: true,
  header: const TwoLevelHeader(twoLevelWidget: SecondFloor()),
  onRefresh: () async {
    await _refresh();
    _controller.refreshCompleted();
  },
  onTwoLevel: (isOpen) => debugPrint('Second floor open: $isOpen'),
  child: list,
);
```

Call `_controller.twoLevelComplete()` to close it.

### Chats

`SmartBidirectionalScroll` loads in both directions. Older messages are added above without moving the ones on screen:

```dart
SmartBidirectionalScroll<Message>(
  key: ValueKey(chatId), // a new key for each chat
  leadingItems: _olderMessages, // newest first
  trailingItems: _newerMessages, // oldest first
  onAsyncLoadOlder: _loadOlder,
  onAsyncLoadNewer: _loadNewer,
  itemBuilder: (context, message, index) => MessageBubble(message),
);
```

- Older messages load when the user comes within `olderPreloadDistance` (400 px) of the oldest one. Set it to `0` to load only on a pull.
- A load that adds nothing to `leadingItems` counts as the end of the history. After that, only a pull asks again. A failed load is retried by the next drag.

## Advanced: very long lists

Most apps can skip this section. `ListView.builder` already builds only the items near the screen. As a rule of thumb, you need nothing more below 10,000 items.

Beyond that, `WindowedPaginationController` can limit how many items are kept in memory. It drops the data of items far from the screen and calls `loadRange` to fetch them again when the user scrolls back:

```dart
final _posts = WindowedPaginationController<Post>(
  maxItemsInMemory: 120,
  loadRange: (start, count) => api.fetchPosts(offset: start, limit: count),
);

SmartScroll.async(
  onAsyncLoading: () async {
    final page =
        await api.fetchPosts(offset: _posts.totalVirtualCount, limit: 20);
    _posts.appendPage(page);
    return page.length == 20;
  },
  slivers: [
    WindowedSliverList<Post>(
      controller: _posts,
      keyOf: (post, index) => post.id,
      placeholderBuilder: (context, index) => const SizedBox(height: 120),
      itemBuilder: (context, post, index, windowIndex) => PostTile(post),
    ),
  ],
);
```

- It limits the data of your items, not images. Flutter keeps those in its own `ImageCache`.
- Without `loadRange`, dropped items leave empty space.
- Set `itemExtent` if all items have the same size. Otherwise, items that were never on screen can shift once when they load, because their real size replaces the estimate.

Two more helpers exist for lists with heavy items: `FastScrollShield` shows a placeholder during very fast scrolling, and `SmartScrollMemoryGovernor` limits the image cache of the app.

## Example app

[`example/`](example/README.md) has 18 demos, most of them with a recording.

```bash
cd example
flutter pub get
flutter run
```

## API overview

The [API documentation](https://pub.dev/documentation/smart_scroll/latest/) lists everything. The most used parts:

<details>
<summary>SmartScroll</summary>

| Property | Default | Description |
| :--- | :--- | :--- |
| `child` | | The list, grid or `CustomScrollView` |
| `slivers` | | Slivers between header and footer, before those of `child` |
| `leadingSliverCount` | Detected | How many slivers at the start are pinned app bars |
| `header`, `footer` | From `RefreshConfiguration` | The indicators |
| `controller` | Created by `.async` | Starts a refresh or load, and reports results |
| `onAsyncRefresh`, `onAsyncLoading` | | Functions whose result sets the state |
| `onRefresh`, `onLoading` | | Callbacks for use with a controller |
| `enablePullDown` | `true`; `.async`: if `onAsyncRefresh` is set | Pull to refresh |
| `enablePullUp` | `false`; `.async`: if `onAsyncLoading` is set | Load more |
| `enablePredictiveLoading` | `.async`: if `onAsyncLoading` is set | Load before the end is reached |
| `isInitialLoading`, `initialError`, `isEmpty` | | State of the first page |
| `refreshTimeout`, `loadTimeout` | None | Fail a request that takes longer |
| `enableTwoLevel`, `onTwoLevel` | `false` | Second floor |

</details>

<details>
<summary>RefreshController</summary>

| Member | Description |
| :--- | :--- |
| `requestRefresh()`, `requestLoading()` | Start a refresh or load from code |
| `refreshCompleted()`, `refreshFailed()`, `refreshToIdle()` | End a refresh |
| `loadComplete()`, `loadFailed()`, `loadNoData()` | End a load |
| `resetNoData()`, `resetAll()` | Allow loading again, or reset both indicators |
| `twoLevelComplete()` | Close the second floor |
| `headerOffsetNotifier`, `footerOffsetNotifier` | How far the user has pulled, in pixels |

</details>

## Upgrading from 1.0.x

Every public class of 1.0.x is still there, and `SmartScroll.async` is optional. One default changed: `enableScrollWhenRefreshCompleted` in `RefreshConfiguration` is now `true`, so the list can be scrolled while the header closes. The [changelog](CHANGELOG.md) lists all changes.

## Contributing and license

Contributions are welcome, see [CONTRIBUTING.md](CONTRIBUTING.md). The license is in [LICENSE](LICENSE).

Based on [flutter_pulltorefresh](https://github.com/peng8350/flutter_pulltorefresh), and inspired by [SmartRefreshLayout](https://github.com/scwang90/SmartRefreshLayout).
