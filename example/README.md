# SmartScroll Example Catalog (18 Interactive Demos)

An interactive Flutter showcase demonstrating every API and real-world pattern in `smart_scroll` v1.1, with Dark Obsidian Liquid Glass and Light Frosted Pearl themes.

## Running the App

```bash
cd example
flutter pub get
flutter run
```

---

## Basics & Indicators

| Quick Start (`SmartScroll.async`) | Indicator Gallery | 120Hz Builder & Offset Notifier | Platform Adaptive HIG |
| :---: | :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/async_quickstart.gif" width="180" alt="Quick Start Async" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/indicator_presets.gif" width="180" alt="Indicator Gallery" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/indicator_builder.gif" width="180" alt="Builder and Offset Notifier" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/indicator_adaptive.gif" width="180" alt="Platform Adaptive HIG" /> |

| Demo | Source File | Key APIs Demonstrated |
| :--- | :--- | :--- |
| **Quick Start (Async)** | [`quick_start_async_screen.dart`](lib/screens/quick_start_async_screen.dart) | `SmartScroll.async`, `onAsyncRefresh`, `onAsyncLoading`, automatic `noMore` & `failed` states |
| **Indicator Gallery** | [`indicators_gallery_screen.dart`](lib/screens/indicators_gallery_screen.dart) | `PlatformHeader`, `WaterDropHeader`, `MaterialClassicHeader`, `ClassicHeader`, `BezierCircleHeader`, `BuilderHeader` |
| **120Hz Builder & Offset Notifier** | [`custom_builder_link_screen.dart`](lib/screens/custom_builder_link_screen.dart) | `BuilderHeader`, `BuilderFooter`, `RefreshIndicatorData.dragProgress`, `RefreshController.headerOffsetNotifier` |
| **Platform Adaptive HIG** | [`platform_adaptive_screen.dart`](lib/screens/platform_adaptive_screen.dart) | `PlatformHeader`, `PlatformFooter`, iOS Cupertino ticks & haptics vs Android Material 3 |

---

## v1.1 Engine & Performance

| O(1) Memory Benchmark | Bidirectional Chat (0.0px) | Predictive Pre-fetch Feed | Physics Studio & HUD |
| :---: | :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/memory_benchmark.gif" width="180" alt="O(1) Memory Benchmark" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/bidirectional_chat.gif" width="180" alt="Bidirectional Chat" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/predictive_prefetch.gif" width="180" alt="Predictive Prefetch Feed" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/physics_studio.gif" width="180" alt="Physics Studio" /> |

| Demo | Source File | Key APIs Demonstrated |
| :--- | :--- | :--- |
| **O(1) Memory Stress Benchmark** | [`memory_benchmark_screen.dart`](lib/screens/memory_benchmark_screen.dart) | `WindowedPaginationController`, `FastScrollShield`, `SmartScrollMemoryGovernor`, `enableVelocityAdaptivePrefetch` |
| **Bidirectional Chat Timeline** | [`chat_bidirectional_screen.dart`](lib/screens/chat_bidirectional_screen.dart) | `SmartBidirectionalScroll` dual-sliver `center` anchor (`0.0px` jump on prepend) |
| **Predictive Pre-fetch Feed** | [`predictive_feed_screen.dart`](lib/screens/predictive_feed_screen.dart) | `RefreshConfiguration.enablePredictiveLoading`, `preloadThreshold` |
| **Physics Studio** | [`physics_studio_screen.dart`](lib/screens/physics_studio_screen.dart) | `RubberBandMath`, custom spring & friction tuning |

---

## Real-World Production Patterns

| Storefront GridView | Live Markets Ticker | Mailbox Swipe Inbox |
| :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/ecommerce_grid.gif" width="200" alt="Storefront GridView" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/crypto_ticker.gif" width="200" alt="Live Markets Ticker" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/mailbox_swipe.gif" width="200" alt="Mailbox Swipe Inbox" /> |

| Catalog Search & Filter | Failure & Empty Recovery |
| :---: | :---: |
| <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/catalog_search.gif" width="200" alt="Catalog Search and Filter" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/error_recovery.gif" width="200" alt="Failure and Empty Recovery" /> |

| Demo | Source File | Key APIs Demonstrated |
| :--- | :--- | :--- |
| **Device Photos** | [`device_photos_screen.dart`](lib/screens/device_photos_screen.dart) | The photo library of the device in a paged `GridView.builder`, with thumbnails as sharp as the screen (asks for photo access; no GIF) |
| **Storefront & Flash Deals** | [`ecommerce_store_screen.dart`](lib/screens/ecommerce_store_screen.dart) | 2-column `GridView.builder` with pull-to-refresh & infinite pagination |
| **Live Markets Ticker** | [`crypto_market_screen.dart`](lib/screens/crypto_market_screen.dart) | High-frequency price updates & 120Hz zero-rebuild scrolling |
| **Mailbox Inbox** | [`mailbox_inbox_screen.dart`](lib/screens/mailbox_inbox_screen.dart) | Horizontal `Dismissible` swipe gestures isolated from vertical pull-to-refresh |
| **Catalog Search & Filter** | [`catalog_search_screen.dart`](lib/screens/catalog_search_screen.dart) | Dynamic filter chips & query-synchronized refresh |
| **Failure & Empty Recovery** | [`empty_error_recovery_screen.dart`](lib/screens/empty_error_recovery_screen.dart) | `refreshFailed()`, `loadFailed()`, tap-to-retry & empty-state recovery |

---

## Advanced Layouts & Slivers

| Nested Multi-Tab Profile | Sliver Hero Composition | Horizontal Axis Gallery | Second Floor (TwoLevel) |
| :---: | :---: | :---: | :---: |
| <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/nested_tabs.gif" width="180" alt="Nested Multi-Tab Profile" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/sliver_hero.gif" width="180" alt="Sliver Hero Composition" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/horizontal_axis.gif" width="180" alt="Horizontal Axis Gallery" /> | <img src="https://raw.githubusercontent.com/QuangNH0606/smart_scroll/main/doc/assets/gif/two_level.gif" width="180" alt="Second Floor TwoLevel" /> |

| Demo | Source File | Key APIs Demonstrated |
| :--- | :--- | :--- |
| **Nested Multi-Tab Profile** | [`nested_tab_profile_screen.dart`](lib/screens/nested_tab_profile_screen.dart) | Sticky `TabBar` with 3 independent scrollable tabs |
| **Sliver Hero Composition** | [`sliver_hero_screen.dart`](lib/screens/sliver_hero_screen.dart) | Collapsing `SliverAppBar` + `CustomScrollView` without `shrinkWrap` |
| **Horizontal Axis Gallery** | [`horizontal_gallery_screen.dart`](lib/screens/horizontal_gallery_screen.dart) | `Axis.horizontal` pull-right to refresh & pull-left to load more |
| **Second Floor (TwoLevel)** | [`two_level_screen.dart`](lib/screens/two_level_screen.dart) | `TwoLevelHeader`, `enableTwoLevel`, `onTwoLevel`, `twoLevelComplete()` |
