# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.1.0]

Requires Flutter 3.27 or later.

### Added
- **Sliding-Window Pagination (`WindowedPaginationController` & `WindowedSliverList`)**: Keeps at most `maxItemsInMemory` item models in RAM. Adding or evicting a page neither recreates mounted items nor moves them, including variable-height items on both axes. `loadRange` reloads evicted items when the user scrolls to them, with `placeholderBuilder` meanwhile, automatic retries and page-aligned ranges.
- **Zero-Jump Bidirectional Infinite Scroll (`SmartBidirectionalScroll`)**: Powered by Flutter's dual-sliver `center` anchor protocol so prepending variable-height chat/timeline history items produces an exact `0.0px` viewport shift without manual height measurement or `jumpTo` hacks.
- **Fast-Fling Memory Shield & Lifecycle Governor (`FastScrollShield`, `SmartScrollMemoryGovernor`)**: Defers heavy subtree/image hydration when fling velocity exceeds threshold (`4200 px/s` default), hydrates immediately upon deceleration, and trims `ImageCache` automatically on OS `didHaveMemoryPressure` signals.
- **Velocity-Adaptive Time-To-Edge Prefetching**: Added `enableVelocityAdaptivePrefetch`, `estimatedFetchDuration`, and `maxPredictiveThreshold` to `RefreshConfiguration` plus per-widget `enablePredictiveLoading` (enabled by default in `SmartScroll.async`). Dynamically scales prefetch lead distance using live smoothed scroll velocity and rolling EMA fetch RTT.
- **Controller-less Async & Declarative Lifecycle Views (`SmartScroll.async`)**: Auto-managed `RefreshController` lifecycle with automatic `completed` / `noMore` / `failed` transitions, race-safe request epochs, and viewport-filling `initialLoadingBuilder`, `emptyBuilder`, and `initialErrorBuilder` slots that keep pull-to-refresh active.
- **Desktop/Web Mouse-Wheel & Programmatic Scroll Pagination**: `LoadIndicatorState` now triggers seamlessly during `DrivenScrollActivity` (`animateTo`, smooth mouse wheels) and discrete `PointerScrollEvent` ticks, not just touch drag/ballistic flings.
- **WCAG Accessibility & Reduce Motion**: Added localized `Semantics` (`liveRegion` status announcements and `button` role on retryable failed indicators) and honored `MediaQuery.maybeDisableAnimationsOf` for instant snap-back when OS Reduce Motion is enabled.
- **Explicit Header Position (`leadingSliverCount`)**: Tells `SmartScroll` how many slivers at the start are pinned app bars, for bars wrapped in another widget.
- **Reactive Drag Offset Notifiers**: Added zero-allocation `headerOffsetNotifier` and `footerOffsetNotifier` on `RefreshController`.
- **Predictive Pre-fetching Pagination**: Added `enablePredictiveLoading` and `preloadThreshold` in `RefreshConfiguration` to trigger load-more ahead of time before reaching the end of the scroll list, eliminating loading stutter.
- **RubberBandMath Engine**: Added `RubberBandMath` utility implementing Apple UIKit's authentic non-linear hyperbolic rubber-band elasticity formula ($\Delta x = \frac{x \cdot d \cdot c}{d + c \cdot x}$ with $c = 0.55$) and empirical momentum stacking for silky 120Hz ProMotion feel.
- **Multi-tier Haptic Feedback**: Added micro-haptic ticks (`HapticFeedback.selectionClick`) during drag progression in `PlatformHeader` and distinct trigger impact.
- **Controller Utilities**: Added `resetAll()` to reset both header and footer to idle resting states simultaneously.
- **Modular Core Architecture**: Decoupled monolithic codebase into dedicated modules (`core/enums.dart`, `core/refresh_controller.dart`, `core/refresh_configuration.dart`, `core/refresh_notifier.dart`, `physics/rubber_band_math.dart`).

### Fixed
- **`slivers` Together with `child`**: The header now opens above all of the content instead of between the two, where it was invisible while pulling.
- **App Bars in First-Page States**: The loading, empty and error views no longer remove the app bars at the start of the slivers.
- **Pinned `SliverPersistentHeader`**: The header now opens below it, as it does for `SliverAppBar`.
- **`CustomScrollView.center`**: Pull-to-refresh now works when `center` is set. The header was invisible and stayed in `completed`.
- **Dropped `CustomScrollView` Settings**: `scrollBehavior` and `hitTestBehavior` of a `child` are no longer ignored.
- **Failed Footer Retry**: Tapping a failed footer now retries the load when no `onClick` is provided. A custom `onClick` still takes full control.
- **Hidden Footer Deadlock**: With `hideFooterWhenNotFull`, a load requested or completed while the footer is hidden no longer leaves pagination stuck.
- **Short First Page**: With predictive loading (on by default in `SmartScroll.async`), pages now keep loading while a list or grid is too short to scroll, instead of waiting for a drag.
- **Chat History Preloading**: `SmartBidirectionalScroll` now loads older items when scrolling within `olderPreloadDistance` (400 px) of the oldest one, instead of only after a pull past it. The end of the history is requested once, failures are retried by the next drag, and the loading pill appears only when the edge is visible.
- **Predictive Request Loop**: Predictive loading no longer repeats requests when a page adds no content (up to ~60 calls/s at the end of an iOS list). It resumes once content changes, the user scrolls again, or a refresh settles, and it now waits for a running refresh.
- **Interrupted Drags**: Completing a refresh or load no longer takes the list away from a finger that is still dragging, and `Front` headers spring back instead of snapping to the edge.
- **Back-to-Back Refreshes**: Requesting a refresh while the previous one is still closing no longer cancels it or hides its spinner.
- **Controller Replacement**: Swapping the `RefreshController` now rebinds indicators and physics, keeps the scroll offset, and lets async requests in flight complete.
- **Frozen Footer After a Cancelled Drag**: A drag cancelled by Flutter during layout no longer leaves the footer permanently unresponsive.
- **Event-Rate-Independent Pulls**: The first drag event that crosses an edge now gets the same resistance as the following ones.
- **Trigger-Threshold Flicker**: Crossing the refresh trigger back and forth while still dragging no longer resets indicator visuals for one frame (previously caused the Android spinner to jump and `headerOffsetNotifier` listeners to glitch).
- **Haptic Noise**: A drag-to-refresh cycle now emits exactly one impact haptic (at the trigger), programmatic `requestRefresh()` is silent, and ballistic / predictive load-more no longer vibrates on every page. Cupertino ratchet ticks fire only while pulling further.
- **Front-Style Release Wobble**: Android `PlatformHeader` / `MaterialClassicHeader` releases now settle exactly at the leading edge via `LeadingEdgeSettlingSimulation` instead of nudging list content ~2px past its rest position. The configured spring is preserved.
- **iOS Spinner Clipping**: The Cupertino `PlatformHeader` spinner stays centred in the revealed gap during short pulls instead of being clipped by the top edge.
- **PlatformHeader Dispose Safety**: Platform choice is resolved once per state so controllers are always disposed consistently.
- **PlatformFooter Dark-Theme Contrast**: The Android footer label and spinner now default to `ColorScheme.onSurfaceVariant` instead of a fixed `grey.shade600` that was nearly invisible on dark backgrounds.
- **Ticker Memory Leak in `WaterDropMaterialHeader`**: Resolved duplicate `_positionController` allocation in `_WaterDropMaterialHeaderState.initState()` that overwrote the superclass `AnimationController` without disposing its `Ticker`.
- **Frozen `dragProgress` in `BuilderHeader` & `BuilderFooter`**: Connected drag offset updates via fine-grained `ValueListenableBuilder` so custom Lottie/Rive/Shader indicators scrub smoothly at 120Hz without parent rebuilds.
- **Nested Scroll False-Positive Pagination**: Guarded predictive prefetch listener with `notification.depth == 0` so nested horizontal carousels (`PageView` / horizontal `ListView`) never accidentally trigger vertical load-more.
- **Framerate-Independent `RubberBandMath`**: Added analytical inverse-hyperbolic stepping (`computeInverseRubberBandOffset` & `applyExactRubberBandDelta`), eliminating the 1:1 friction discontinuity on fast initial overscroll pulls.
- **Horizontal Axis Sliver Offsets**: Fixed `RenderSliverRefresh.paint` offset axis mapping and `SmartScrollState.viewportExtent` measurement when `scrollDirection == Axis.horizontal`.
- **Scroll Freezing / Drag-Lock Deadlock**: Resolved an issue where switching indicator presets, route transitions, or interrupting refresh completion could permanently trap the list in `NeverScrollableScrollPhysics()`. Defaulted `enableScrollWhenRefreshCompleted` to `true`, added tolerance-safe resting detection (`offset.abs() <= 0.5` / `IdleScrollActivity`), and enforced multi-layer drag lock releases across `dispose()`, `didChangeDependencies()`, and `didUpdateWidget()`.
- **Hot Restart / Build Phase Assertion**: Resolved `setState() or markNeedsBuild() called during build` by initializing header status via `setValueWithNoNotify` and deferring `setCanDrag` state mutations during persistent build phases via `WidgetsBinding.instance.addPostFrameCallback`.
- **BezierCircleHeader Type Casting**: Resolved sound null-safety `TypeError` (`AlignmentGeometryTween` cast to `Animatable<AlignmentGeometry>`) by using native `AlignmentTween`.
- **Multi-bind Controller Safety**: Enhanced `bindState` and integrated `deactivate()`/`activate()` lifecycle management in `SmartScrollState` to cleanly support dynamic key changes and fast widget replacement.

### Improved
- **True 120Hz Zero-Rebuild on Android Indicators**: Removed per-frame `setState()` listeners in `PlatformHeader` (Android Material mode) and `MaterialClassicHeader`, isolating progress updates inside `AnimatedBuilder`.
- **Zero-ClipPath & Pooled-Path GPU Rendering**: Replaced nested double `ClipPath` layers in `BezierHeader` with a single `_CombinedBezierSurfacePainter` and reused `Path`/`Paint` instances across `WaterDropHeader`, `WaterDropMaterialHeader`, and `BezierCircleHeader` to eliminate per-frame heap allocations and GPU stencil masks.
- **Pure `RenderSliver` Layout Pipeline**: Removed `LayoutBuilder` wrapper from `LoadIndicatorState` and eliminated `Scrollable.of(context)` Element tree walks inside `RenderSliverRefresh.performLayout()`.
- **Balanced Visual Spacing & Modern Indicators**:
  - `WaterDropHeader`: Added a subtle tinted circular visual anchor for the refreshing spinner and elegant pill-capsule status badges for `completed` and `failed` states, eliminating awkward blank voids.
  - `ClassicHeader` & `ClassicFooter`: Tightened icon-to-label spacing from 15px to modern 8px design standards with refined typography.
  - `Indicator Gallery`: Redesigned control toolbar and balanced scroll content padding for perfect visual symmetry.
- **Zero-Rebuild Drag Pipeline**: Transformed `PlatformHeader` Cupertino drag progress updates to use direct `ValueNotifier` bindings, eliminating parent widget rebuilds during drag on 120Hz devices.
- **Zero RuntimeType Hack**: Eliminated the legacy `runtimeType` toggle hack in `RefreshPhysics`. `RefreshPhysics` now preserves true Dart type equality, enabling proper inheritance, reflection, and clean delegation in custom scroll physics chains.
- **100% Backward Compatibility**: Maintained complete backward compatibility for all existing public APIs and indicators.

## [1.0.5]

### Added
- Optional `refreshTimeout` and `loadTimeout` safeguards.
- Vietnamese refresh and loading strings.

### Fixed
- Prevented disposed refresh controllers from nulling indicator state while an
  outgoing widget can still render its final frame.
- Guarded delayed controller operations after disposal and made disposal
  idempotent.
- Safely rebound replacement controllers and refreshed timeout configuration
  when a `SmartScroll` widget updates.
- Preserved custom spring configuration on every platform.

### Improved
- Strengthened status and callback typing across indicators.
- Reduced imperceptible Cupertino indicator rebuilds while preserving endpoint
  states.

## [1.0.4]

### Fixed
- **Static Analysis**: Fixed missing type annotations in `ClassicHeader` and `ClassicFooter` to satisfy `flutter analyze`.

### Improved
- **Package Metadata**: Updated description and topics for better clarity.

## [1.0.3]

### Improved
- **Core Performance**: Completely eliminated `O(N)` widget tree traversal during `applyBoundaryConditions` scroll loops by utilizing an `O(1)` cached `renderSliver` lookup. 
- **Core Performance**: Removed excessive `InheritedWidget` listener dependency inside the rendering pipeline (`updateRenderObject`).
- **Core Performance**: Optimized `math.pow` calculations in scroll physics friction, swapping it out for direct mathematical multiplication for extreme 120Hz consistency.

## [1.0.2]

### Added
- **PlatformHeader** — native-adaptive refresh indicator (iOS Cupertino / Android Material)
- **PlatformFooter** — native-adaptive load-more footer
- **BuilderHeader** / **BuilderFooter** — custom indicator API with `dragProgress`, `offset`, `triggered` data
- `RefreshIndicatorData` / `LoadIndicatorData` — rich state classes for custom animation builders
- `RefreshController` convenience methods: `refreshCompleted()`, `loadComplete()`, `loadFailed()`, `loadNoData()`, `resetNoData()`
- GitHub Actions CI workflow (analyze, format, test)
- PR template, issue templates, CONTRIBUTING.md

### Improved
- Scroll physics: cached configuration values to avoid per-frame InheritedWidget lookups
- Platform-aware overscroll behavior (iOS bouncing vs Android clamping)
- Reduced unnecessary rebuilds in indicator state management

### Fixed
- Removed stale TODO comments and unnecessary overrides
- Fixed lint warnings across all source files
- Cleaned up code formatting

## [1.0.1] 

### Fixed
- Resolved lint warnings
- Fixed override annotation issues
- Improved constructor parameter handling

### Added
- Added country code support for internationalization
- Enhanced error handling and edge cases
- Improved documentation and code comments


## [1.0.0] 

### Added
- Initial release of smart_scroll package
- Comprehensive list scrolling, pull refresh, and load more functionality
- Multiple indicator styles: Bezier, Classic, Custom, Link, Material, TwoLevel, and WaterDrop
- Support for both refresh and load more operations
- Fully customizable with various animation styles and themes
- Extensive documentation and examples
- Cross-platform compatibility (iOS, Android, Web, Desktop)

## [0.0.1]

### Added
- Initial development release
