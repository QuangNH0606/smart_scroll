// ignore_for_file: constant_identifier_names
// ignore_for_file: invalid_use_of_protected_member

import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoSliverNavigationBar;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show SliverAppBar;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'core/enums.dart';
import 'core/refresh_configuration.dart';
import 'core/refresh_controller.dart';
import 'indicator/classic_indicator.dart';
import 'indicator/material_indicator.dart';
import 'internals/indicator_wrap.dart';
import 'internals/refresh_physics.dart';
import 'internals/slivers.dart';

// Re-export core types for 100% backward compatibility
export 'core/enums.dart';
export 'core/refresh_configuration.dart';
export 'core/refresh_controller.dart';
export 'core/refresh_notifier.dart';

/// The core [SmartScroll] widget providing pull-to-refresh and infinite scroll pagination.
///
/// Supports:
/// - iOS UIKit rubber-banding & Android Stretch physics.
/// - Predictive pre-fetching pagination before reaching the bottom.
/// - Custom headers and footers with platform-adaptive defaults.
/// - Full backward compatibility with `SmartRefresher` workflows.
class SmartScroll extends StatefulWidget {
  const SmartScroll({
    super.key,
    required this.controller,
    this.child,
    this.slivers,
    this.leadingSliverCount,
    this.header,
    this.footer,
    this.enablePullDown = true,
    this.enablePullUp = false,
    this.enableTwoLevel = false,
    this.enablePredictiveLoading,
    this.onRefresh,
    this.onLoading,
    this.onAsyncRefresh,
    this.onAsyncLoading,
    this.onTwoLevel,
    this.isInitialLoading = false,
    this.isEmpty = false,
    this.initialError,
    this.initialLoadingBuilder,
    this.emptyBuilder,
    this.initialErrorBuilder,
    this.refreshTimeout,
    this.loadTimeout,
    this.dragStartBehavior,
    this.primary,
    this.cacheExtent,
    this.semanticChildCount,
    this.reverse,
    this.physics,
    this.scrollDirection,
    this.scrollController,
  })  : assert(leadingSliverCount == null || leadingSliverCount >= 0),
        builder = null;

  /// Ergonomic async constructor with optional [controller], out-of-the-box
  /// velocity-adaptive predictive loading, first-page lifecycle builders
  /// ([initialLoadingBuilder], [emptyBuilder], [initialErrorBuilder]), and
  /// automatic completion / failure / no-more state transitions.
  SmartScroll.async({
    super.key,
    RefreshController? controller,
    this.child,
    this.slivers,
    this.leadingSliverCount,
    this.header,
    this.footer,
    bool? enablePullDown,
    bool? enablePullUp,
    this.enableTwoLevel = false,
    bool? enablePredictiveLoading,
    this.onAsyncRefresh,
    this.onAsyncLoading,
    this.onTwoLevel,
    this.isInitialLoading = false,
    this.isEmpty = false,
    this.initialError,
    this.initialLoadingBuilder,
    this.emptyBuilder,
    this.initialErrorBuilder,
    this.refreshTimeout,
    this.loadTimeout,
    this.dragStartBehavior,
    this.primary,
    this.cacheExtent,
    this.semanticChildCount,
    this.reverse,
    this.physics,
    this.scrollDirection,
    this.scrollController,
  })  : assert(leadingSliverCount == null || leadingSliverCount >= 0),
        controller = controller ?? _autoManagedPlaceholder,
        enablePullDown = enablePullDown ?? (onAsyncRefresh != null),
        enablePullUp = enablePullUp ?? (onAsyncLoading != null),
        enablePredictiveLoading =
            enablePredictiveLoading ?? (onAsyncLoading != null),
        onRefresh = null,
        onLoading = null,
        builder = null;

  /// Marks [SmartScroll.async] widgets created without an explicit controller.
  ///
  /// It is never bound to a state nor disposed: every [SmartScrollState] owns its
  /// own controller, so a widget instance can be rebuilt, remounted, or mounted in
  /// several places without sharing (or reviving) a controller.
  static final RefreshController _autoManagedPlaceholder =
      RefreshController.internalAutoManaged();

  /// Constructor for special third-party scroll views that provide slivers via a builder.
  const SmartScroll.builder({
    super.key,
    required this.controller,
    required this.builder,
    this.enablePullDown = true,
    this.enablePullUp = false,
    this.enableTwoLevel = false,
    this.enablePredictiveLoading,
    this.onRefresh,
    this.onLoading,
    this.onAsyncRefresh,
    this.onAsyncLoading,
    this.onTwoLevel,
    this.refreshTimeout,
    this.loadTimeout,
  })  : header = null,
        footer = null,
        child = null,
        slivers = null,
        leadingSliverCount = null,
        isInitialLoading = false,
        isEmpty = false,
        initialError = null,
        initialLoadingBuilder = null,
        emptyBuilder = null,
        initialErrorBuilder = null,
        scrollController = null,
        scrollDirection = null,
        physics = null,
        reverse = null,
        semanticChildCount = null,
        dragStartBehavior = null,
        cacheExtent = null,
        primary = null;

  /// Main content child widget.
  final Widget? child;

  /// Slivers shown between the header and the footer, before those of [child].
  final List<Widget>? slivers;

  /// How many slivers at the start are app bars.
  ///
  /// The header opens below them, so they must be pinned, and they stay visible
  /// when [isInitialLoading], [initialError] or [isEmpty] replaces the content.
  ///
  /// By default this counts every [SliverAppBar], [CupertinoSliverNavigationBar],
  /// [SliverPersistentHeader] and [SliverOverlapInjector] at the start, except
  /// that the header stays above bars which are not pinned. Set it if a bar is
  /// wrapped in another widget, which cannot be recognized.
  final int? leadingSliverCount;

  /// Header indicator displayed before content.
  final Widget? header;

  /// Footer indicator displayed after content.
  final Widget? footer;

  /// Whether pull-down-to-refresh is enabled.
  final bool enablePullDown;

  /// Whether pull-up-to-load-more is enabled.
  final bool enablePullUp;

  /// Whether the two-level secondary floor is enabled.
  final bool enableTwoLevel;

  /// Per-widget override for predictive pre-fetching pagination.
  /// Defaults to `true` in [SmartScroll.async] when [onAsyncLoading] is provided.
  ///
  /// Also loads further pages while a list or grid is too short to scroll. Set
  /// [isInitialLoading] if placeholder items are shown before the first page.
  final bool? enablePredictiveLoading;

  /// Whether the first page is currently loading (renders [initialLoadingBuilder] if provided).
  final bool isInitialLoading;

  /// Whether the dataset is currently empty (renders [emptyBuilder] inside a refreshable viewport).
  final bool isEmpty;

  /// Optional first-page error object (renders [initialErrorBuilder] inside a refreshable viewport).
  final Object? initialError;

  /// Skeleton / shimmer builder displayed when [isInitialLoading] is `true`.
  final WidgetBuilder? initialLoadingBuilder;

  /// Empty-state builder displayed when [isEmpty] is `true` while preserving 120Hz pull-to-refresh.
  final WidgetBuilder? emptyBuilder;

  /// First-page error builder displayed when [initialError] is non-null while preserving pull-to-refresh.
  final Widget Function(BuildContext context, Object error)?
      initialErrorBuilder;

  /// Callback when header refresh is triggered.
  final VoidCallback? onRefresh;

  /// Callback when footer loading is triggered.
  final VoidCallback? onLoading;

  /// Async refresh handler that automatically marks refresh completed or failed.
  ///
  /// On success the footer leaves [LoadStatus.noMore] so pagination can restart;
  /// call [RefreshController.loadNoData] inside the handler if the refreshed list
  /// is already exhausted.
  final Future<void> Function()? onAsyncRefresh;

  /// Async load-more handler returning `true` if more data remains, `false` if exhausted (`noMore`).
  final Future<bool> Function()? onAsyncLoading;

  /// Callback when two-level mode opens or closes.
  final OnTwoLevel? onTwoLevel;

  /// State controller.
  ///
  /// When [SmartScroll.async] is used without a controller this is only a shared
  /// placeholder; read [SmartScrollState.effectiveController] for the live one.
  final RefreshController controller;

  /// Custom refresher builder.
  final RefresherBuilder? builder;

  final Axis? scrollDirection;
  final bool? reverse;
  final ScrollController? scrollController;
  final bool? primary;
  final ScrollPhysics? physics;
  final double? cacheExtent;
  final int? semanticChildCount;
  final DragStartBehavior? dragStartBehavior;

  /// Safety timeout duration for refresh operations.
  final Duration? refreshTimeout;

  /// Safety timeout duration for load operations.
  final Duration? loadTimeout;

  static SmartScroll? of(BuildContext? context) {
    return context!.findAncestorWidgetOfExactType<SmartScroll>();
  }

  static SmartScrollState? ofState(BuildContext? context) {
    return context!.findAncestorStateOfType<SmartScrollState>();
  }

  @override
  State<StatefulWidget> createState() => SmartScrollState();
}

class SmartScrollState extends State<SmartScroll> {
  RefreshPhysics? _physics;
  bool _alternatePhysics = false;
  double viewportExtent = 0;
  bool _canDrag = true;

  RefreshController? _ownedAutoController;

  /// Active controller bound to this state (either caller-provided or auto-managed).
  RefreshController get effectiveController =>
      _ownedAutoController ?? widget.controller;

  // ─── Velocity-Adaptive Prefetch & Async Epoch Telemetry ───
  final Stopwatch _velocityClock = Stopwatch()..start();
  int _lastScrollTimestampUs = 0;
  double _smoothedVelocity = 0.0;
  double? _emaFetchSeconds;
  bool _predictiveRequestPending = false;

  /// Content extent when the last load started, or `null` when predictive loading
  /// is free to run. While it still matches, that load added nothing, and asking
  /// again without new user input would hammer the API in a loop.
  double? _lastLoadContentExtent;

  /// Same guard for loads that fill a viewport the content is too short for.
  /// Unlike [_lastLoadContentExtent] it survives new gestures: pulling a short
  /// list down to refresh must not request another page.
  double? _lastFillContentExtent;
  bool _viewportFillScheduled = false;

  /// Whether a dispatched refresh has not settled yet.
  bool _refreshDispatched = false;
  int _refreshEpoch = 0;
  int _loadEpoch = 0;

  /// Whether a refresh invalidated an async load whose footer still shows
  /// [LoadStatus.loading]. Released once that refresh settles.
  bool _hasInterruptedLoad = false;

  final RefreshIndicator defaultHeader =
      defaultTargetPlatform == TargetPlatform.iOS
          ? const ClassicHeader()
          : const MaterialClassicHeader();

  final LoadIndicator defaultFooter = const ClassicFooter();

  Widget? _resolveLifecycleStateView(BuildContext context) {
    if (widget.isInitialLoading && widget.initialLoadingBuilder != null) {
      return widget.initialLoadingBuilder!(context);
    }
    if (widget.initialError != null && widget.initialErrorBuilder != null) {
      return widget.initialErrorBuilder!(context, widget.initialError!);
    }
    if (widget.isEmpty && widget.emptyBuilder != null) {
      return widget.emptyBuilder!(context);
    }
    return null;
  }

  bool get _hasActiveLifecycleOverride =>
      (widget.isInitialLoading && widget.initialLoadingBuilder != null) ||
      (widget.initialError != null && widget.initialErrorBuilder != null) ||
      (widget.isEmpty && widget.emptyBuilder != null);

  /// The content of [SmartScroll.slivers] followed by that of [child], or null if
  /// [child] brings its own viewport.
  List<Widget>? _buildContentSlivers(BuildContext context) {
    final Widget? child = widget.child;
    if (child is Scrollable) {
      return null;
    }
    final List<Widget> slivers = List<Widget>.of(widget.slivers ?? const []);
    if (child is BoxScrollView) {
      final Widget sliver = child.buildChildLayout(context);
      slivers.add(child.padding != null
          ? SliverPadding(sliver: sliver, padding: child.padding!)
          : sliver);
    } else if (child is ScrollView) {
      slivers.addAll(child.buildSlivers(context));
    } else if (child != null) {
      slivers.add(SliverRefreshBody(child: child));
    }
    return slivers;
  }

  /// Adds the header and the footer to [content], or replaces everything below the
  /// app bars with the current first-page state.
  List<Widget> _buildFinalSlivers(
    BuildContext context,
    RefreshConfiguration? conf,
    List<Widget> content, {
    required bool hasCenter,
  }) {
    final Widget? lifecycleView = _resolveLifecycleStateView(context);
    final List<Widget> slivers = lifecycleView == null
        ? content
        : <Widget>[
            ...content.take(_countLeadingBars(content, pinnedOnly: false)),
            SliverFillRemaining(hasScrollBody: false, child: lifecycleView),
          ];

    if ((widget.enablePullDown || widget.enableTwoLevel) &&
        (lifecycleView == null || !widget.isInitialLoading)) {
      final Widget header =
          widget.header ?? conf?.headerBuilder?.call() ?? defaultHeader;
      slivers.insert(
          hasCenter ? 0 : _resolveHeaderInsertIndex(slivers, header), header);
    }
    if (widget.enablePullUp && lifecycleView == null) {
      slivers
          .add(widget.footer ?? conf?.footerBuilder?.call() ?? defaultFooter);
    }
    return slivers;
  }

  /// Determines where to insert [headerWidget] in [slivers]:
  /// - `RefreshStyle.Front` headers (Android Material drop-down spinner) must stay
  ///   at index `0` (`RenderViewport.center`) so `centerOffsetAdjustment` keeps
  ///   subsequent `SliverAppBar`s anchored at `0.0`.
  /// - Non-`Front` headers (`Follow`, `UnFollow`, `Behind` — iOS Cupertino,
  ///   `WaterDropHeader`, `ClassicHeader`, `BuilderHeader`) are placed **after**
  ///   the pinned bars at the start, so these stay flush with the top edge of the
  ///   viewport (zero top gap) and the indicator opens cleanly below them.
  int _resolveHeaderInsertIndex(List<Widget> slivers, Widget headerWidget) {
    final bool isFrontHeader = headerWidget is RefreshIndicator &&
        headerWidget.refreshStyle == RefreshStyle.Front;
    if (widget.enableTwoLevel || isFrontHeader) {
      return 0;
    }
    return _countLeadingBars(slivers, pinnedOnly: true);
  }

  /// How many of the first [slivers] are app bars.
  int _countLeadingBars(List<Widget> slivers, {required bool pinnedOnly}) {
    final int? count = widget.leadingSliverCount;
    if (count != null) {
      return math.min(count, slivers.length);
    }
    int index = 0;
    while (index < slivers.length) {
      final Widget s = slivers[index];
      if (s is SliverOverlapInjector ||
          s is CupertinoSliverNavigationBar ||
          (s is SliverAppBar && (s.pinned || !pinnedOnly)) ||
          (s is SliverPersistentHeader && (s.pinned || !pinnedOnly))) {
        index++;
      } else {
        break;
      }
    }
    return index;
  }

  ScrollPhysics _getScrollPhysics(
    RefreshConfiguration? conf,
    ScrollPhysics physics,
  ) {
    final bool isBouncingPhysics = physics is BouncingScrollPhysics ||
        (physics is AlwaysScrollableScrollPhysics &&
            ScrollConfiguration.of(context)
                    .getScrollPhysics(context)
                    .runtimeType ==
                BouncingScrollPhysics);
    final RefreshPhysics next = RefreshPhysics(
      dragSpeedRatio: conf?.dragSpeedRatio ?? 1,
      springDescription: conf?.springDescription ??
          const SpringDescription(
            mass: 1.0,
            stiffness: 100,
            damping: 16,
          ),
      controller: effectiveController,
      enableScrollWhenTwoLevel: conf?.enableScrollWhenTwoLevel ?? true,
      enableScrollWhenRefreshCompleted:
          conf?.enableScrollWhenRefreshCompleted ?? true,
      maxUnderScrollExtent: conf?.maxUnderScrollExtent ??
          (isBouncingPhysics ? double.infinity : 0.0),
      maxOverScrollExtent: conf?.maxOverScrollExtent ??
          (isBouncingPhysics
              ? double.infinity
              : math.max(100.0, (conf?.headerTriggerDistance ?? 80.0) * 1.5)),
      topHitBoundary:
          conf?.topHitBoundary ?? (isBouncingPhysics ? double.infinity : 0.0),
      bottomHitBoundary: conf?.bottomHitBoundary ??
          (isBouncingPhysics ? double.infinity : 0.0),
      enableLoadingWhenNoData: conf?.enableLoadingWhenNoData ?? false,
      hideFooterWhenNotFull: conf?.hideFooterWhenNotFull ?? false,
    );
    // [Scrollable] only adopts new physics when their runtime type changes, so
    // switch between two equivalent types whenever a setting or the controller
    // actually changed. The resulting position also makes indicators rebind.
    if (_physics != null &&
        (!identical(_physics!.controller, next.controller) ||
            !_physics!.hasSameSettingsAs(next))) {
      _alternatePhysics = !_alternatePhysics;
    }
    _physics = next;
    return next
        .withUpdateFlag(_alternatePhysics ? 0 : 1)
        .applyTo(!_canDrag ? const NeverScrollableScrollPhysics() : physics);
  }

  Widget? _buildBodyBySlivers(
    Widget? childView,
    RefreshConfiguration? conf,
  ) {
    Widget? body;
    final List<Widget>? content = _buildContentSlivers(context);
    if (childView is! Scrollable) {
      bool? primary = widget.primary;
      Key? key;
      double? cacheExtent = widget.cacheExtent;

      Axis? scrollDirection = widget.scrollDirection;
      int? semanticChildCount = widget.semanticChildCount;
      bool? reverse = widget.reverse;
      ScrollController? scrollController = widget.scrollController;
      DragStartBehavior? dragStartBehavior = widget.dragStartBehavior;
      ScrollPhysics? physics = widget.physics;
      Key? center;
      double? anchor;
      ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;
      String? restorationId;
      Clip? clipBehavior;
      ScrollBehavior? scrollBehavior;
      HitTestBehavior? hitTestBehavior;

      if (childView is ScrollView) {
        primary = primary ?? childView.primary;
        // ignore: deprecated_member_use
        cacheExtent = cacheExtent ?? childView.cacheExtent;
        key = key ?? childView.key;
        semanticChildCount = semanticChildCount ?? childView.semanticChildCount;
        reverse = reverse ?? childView.reverse;
        dragStartBehavior = dragStartBehavior ?? childView.dragStartBehavior;
        scrollDirection = scrollDirection ?? childView.scrollDirection;
        physics = physics ?? childView.physics;
        center = center ?? childView.center;
        anchor = anchor ?? childView.anchor;
        keyboardDismissBehavior =
            keyboardDismissBehavior ?? childView.keyboardDismissBehavior;
        restorationId = restorationId ?? childView.restorationId;
        clipBehavior = clipBehavior ?? childView.clipBehavior;
        scrollController = scrollController ?? childView.controller;
        scrollBehavior = childView.scrollBehavior;
        hitTestBehavior = childView.hitTestBehavior;
      }
      if (center != null) {
        // Without anything before the center, the plain layout is the same and
        // lets the header be the center. First-page states have no center.
        final int index = content!.indexWhere((Widget s) => s.key == center);
        if (_hasActiveLifecycleOverride || (index == 0 && (anchor ?? 0) == 0)) {
          center = null;
        } else if (index >= 0) {
          center = const ValueKey<Type>(SliverRefreshCenter);
          content[index] =
              SliverRefreshCenter(key: center, sliver: content[index]);
        }
      }
      body = CustomScrollView(
        controller: scrollController,
        // ignore: deprecated_member_use
        cacheExtent: cacheExtent,
        key: key,
        scrollDirection: scrollDirection ?? Axis.vertical,
        semanticChildCount: semanticChildCount,
        primary: primary,
        clipBehavior: clipBehavior ?? Clip.hardEdge,
        keyboardDismissBehavior:
            keyboardDismissBehavior ?? ScrollViewKeyboardDismissBehavior.manual,
        anchor: anchor ?? 0.0,
        restorationId: restorationId,
        scrollBehavior: scrollBehavior,
        hitTestBehavior: hitTestBehavior ?? HitTestBehavior.opaque,
        center: center,
        physics: _getScrollPhysics(
            conf, physics ?? const AlwaysScrollableScrollPhysics()),
        slivers: _buildFinalSlivers(context, conf, content!,
            hasCenter: center != null),
        dragStartBehavior: dragStartBehavior ?? DragStartBehavior.start,
        reverse: reverse ?? false,
      );
    } else {
      body = Scrollable(
        physics: _getScrollPhysics(
            conf, childView.physics ?? const AlwaysScrollableScrollPhysics()),
        controller: childView.controller,
        axisDirection: childView.axisDirection,
        semanticChildCount: childView.semanticChildCount,
        dragStartBehavior: childView.dragStartBehavior,
        viewportBuilder: (context, offset) {
          final Viewport viewport =
              childView.viewportBuilder(context, offset) as Viewport;
          if (widget.enablePullDown) {
            viewport.children.insert(
              0,
              widget.header ??
                  (conf?.headerBuilder != null
                      ? conf?.headerBuilder!()
                      : null) ??
                  defaultHeader,
            );
          }
          if (widget.enablePullUp) {
            viewport.children.add(
              widget.footer ??
                  (conf?.footerBuilder != null
                      ? conf?.footerBuilder!()
                      : null) ??
                  defaultFooter,
            );
          }
          return viewport;
        },
      );
    }
    return body;
  }

  void setCanDrag(bool canDrag) {
    if (_canDrag == canDrag) {
      return;
    }
    if (!mounted) {
      return;
    }
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _canDrag != canDrag) {
          setState(() {
            _canDrag = canDrag;
          });
        }
      });
    } else {
      setState(() {
        _canDrag = canDrag;
      });
    }
  }

  /// Invoked by [RefreshIndicatorState] when entering [RefreshStatus.refreshing].
  void dispatchRefreshCallback() {
    final int refreshToken = ++_refreshEpoch;
    // Invalidate any stale in-flight pagination load so it cannot clobber fresh state.
    ++_loadEpoch;
    _hasInterruptedLoad =
        widget.onAsyncLoading != null && effectiveController.isLoading;
    _predictiveRequestPending = false;
    _refreshDispatched = true;

    if (widget.onRefresh != null) {
      widget.onRefresh!();
    }
    final asyncHandler = widget.onAsyncRefresh;
    if (asyncHandler != null) {
      final ctrl = effectiveController;
      final int noDataRevision = ctrl.noDataRevision;
      Future<void>.sync(asyncHandler).then((_) {
        final current = effectiveController;
        if (mounted && refreshToken == _refreshEpoch && current.isRefresh) {
          // Fresh data restarts pagination, unless the handler itself reported
          // that the refreshed list is already exhausted.
          current.refreshCompleted(
              resetFooterState: noDataRevision == ctrl.noDataRevision);
        }
      }, onError: (Object error, StackTrace stack) {
        _logAsyncError('onAsyncRefresh', error, stack);
        final current = effectiveController;
        if (mounted && refreshToken == _refreshEpoch && current.isRefresh) {
          current.refreshFailed();
        }
      }).whenComplete(() {
        // The header may have been replaced mid-refresh, which resets it silently.
        if (mounted && refreshToken == _refreshEpoch) {
          handleRefreshSettled();
        }
      });
    }
  }

  /// Invoked by [RefreshController] whenever the header is no longer refreshing.
  ///
  /// The result of a load interrupted by the refresh is ignored, so nothing else
  /// would ever move its footer out of [LoadStatus.loading].
  void handleRefreshSettled() {
    _lastLoadContentExtent = null;
    if (_refreshDispatched) {
      _refreshDispatched = false;
      if (_hasInterruptedLoad ||
          effectiveController.headerStatus != RefreshStatus.failed) {
        _lastFillContentExtent = null;
      }
    }
    scheduleViewportFill();
    if (!_hasInterruptedLoad) return;
    _hasInterruptedLoad = false;
    final int epoch = _loadEpoch;
    // Wait for the refreshed content to be laid out, like loadComplete().
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted && epoch == _loadEpoch && effectiveController.isLoading) {
          effectiveController.footerMode?.value = LoadStatus.idle;
        }
      })
      ..ensureVisualUpdate();
  }

  /// Failures only surface as an indicator state, so leave a trace for developers.
  void _logAsyncError(String handler, Object error, StackTrace stack) {
    if (kDebugMode) {
      debugPrint('SmartScroll: $handler failed: $error\n$stack');
    }
  }

  /// Invoked by [LoadIndicatorState] when entering [LoadStatus.loading].
  void dispatchLoadingCallback() {
    final int loadToken = ++_loadEpoch;
    _predictiveRequestPending = false;
    _lastLoadContentExtent = _measureContentExtent();
    _lastFillContentExtent =
        effectiveController.footerIndicatorState?.contentExtent;
    final int startUs = _velocityClock.elapsedMicroseconds;
    if (widget.onLoading != null) {
      widget.onLoading!();
    }
    final asyncHandler = widget.onAsyncLoading;
    if (asyncHandler != null) {
      Future<bool>.sync(asyncHandler).then((bool hasMore) {
        final double elapsedSec =
            (_velocityClock.elapsedMicroseconds - startUs) / 1000000.0;
        _recordFetchDuration(elapsedSec);
        final current = effectiveController;
        if (mounted && loadToken == _loadEpoch && current.isLoading) {
          if (hasMore) {
            current.loadComplete();
          } else {
            current.loadNoData();
          }
        }
      }, onError: (Object error, StackTrace stack) {
        _logAsyncError('onAsyncLoading', error, stack);
        final current = effectiveController;
        if (mounted && loadToken == _loadEpoch && current.isLoading) {
          current.loadFailed();
        }
      });
    }
  }

  /// Scrollable extent without the footer, whose own extent may come and go
  /// around each load (`LoadStyle.ShowWhenLoading`).
  double? _measureContentExtent() {
    final ctrl = effectiveController;
    final ScrollPosition? position = ctrl.position;
    if (position == null || !position.hasContentDimensions) return null;
    final RenderObject? footer = ctrl.footerIndicatorState?.renderSliver;
    final double footerExtent =
        footer is RenderSliver ? footer.geometry?.scrollExtent ?? 0.0 : 0.0;
    return position.maxScrollExtent - footerExtent;
  }

  bool get _lastLoadAddedNothing {
    final double? before = _lastLoadContentExtent;
    final double? now = before == null ? null : _measureContentExtent();
    return before != null && now != null && (now - before).abs() < 1.0;
  }

  bool _isPredictiveLoadingActive(RefreshConfiguration? conf) =>
      (widget.enablePredictiveLoading ??
          conf?.enablePredictiveLoading ??
          false) &&
      widget.enablePullUp &&
      effectiveController.footerIndicatorState?.isHidden != true &&
      !_hasActiveLifecycleOverride;

  void _requestPredictiveLoad() {
    final Future<void>? request =
        effectiveController.requestLoading(needMove: false);
    if (request != null) {
      _predictiveRequestPending = true;
      request.whenComplete(() {
        _predictiveRequestPending = false;
      });
    }
  }

  /// Checks after the current frame whether the content is too short to scroll.
  /// Scrolling is what normally asks for more, so such a page would be the last.
  void scheduleViewportFill() {
    if (_viewportFillScheduled ||
        effectiveController.footerIndicatorState?.isContentFull != false) {
      return;
    }
    _viewportFillScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _viewportFillScheduled = false;
        if (mounted && _shouldFillViewport()) {
          _requestPredictiveLoad();
        }
      })
      ..ensureVisualUpdate();
  }

  bool _shouldFillViewport() {
    final RefreshController ctrl = effectiveController;
    final LoadIndicatorState? footer = ctrl.footerIndicatorState;
    final RefreshIndicatorState? header = ctrl.headerIndicatorState;
    final ScrollPosition? position = ctrl.position;
    if (footer == null ||
        !footer.mounted ||
        footer.isContentFull ||
        position == null ||
        !position.hasContentDimensions ||
        position.maxScrollExtent > 0.0) {
      return false;
    }
    if (_predictiveRequestPending ||
        footer.floating ||
        ctrl.footerStatus != LoadStatus.idle ||
        // Also waits for a requested refresh and for a closing header.
        ctrl.headerStatus != RefreshStatus.idle ||
        header?.floating == true) {
      return false;
    }
    if (widget.onLoading == null && widget.onAsyncLoading == null ||
        widget.isInitialLoading ||
        widget.initialError != null ||
        widget.isEmpty ||
        !_isPredictiveLoadingActive(RefreshConfiguration.of(footer.context))) {
      return false;
    }
    final double? previous = _lastFillContentExtent;
    if (previous != null && (footer.contentExtent - previous).abs() < 1.0) {
      return false;
    }
    return _hasListItems(footer.renderSliver?.parent);
  }

  /// Whether a list or grid shows at least one item. Without one the first page is
  /// probably still on its way, and loading more would overtake it.
  static bool _hasListItems(RenderObject? parent) {
    bool found = false;
    void visit(RenderObject child) {
      if (found || child is! RenderSliver) return;
      if (child is RenderSliverMultiBoxAdaptor) {
        found = child.firstChild != null;
      } else {
        child.visitChildren(visit);
      }
    }

    parent?.visitChildren(visit);
    return found;
  }

  void _recordFetchDuration(double elapsedSeconds) {
    if (elapsedSeconds <= 0.0) return;
    final double clamped = elapsedSeconds.clamp(0.05, 5.0);
    _emaFetchSeconds = _emaFetchSeconds == null
        ? clamped
        : (_emaFetchSeconds! * 0.7 + clamped * 0.3);
  }

  @override
  void didUpdateWidget(SmartScroll oldWidget) {
    if (widget.header != oldWidget.header ||
        widget.footer != oldWidget.footer) {
      if (!_canDrag) {
        _canDrag = true;
      }
    }

    if (widget.controller.isAutoManaged && _ownedAutoController != null) {
      _ownedAutoController!.updateTimeouts(
        refreshTimeout: widget.refreshTimeout,
        loadTimeout: widget.loadTimeout,
      );
    } else if (widget.controller != oldWidget.controller) {
      // Async handlers belong to this widget, not to the controller, so requests in
      // flight stay valid and complete on the new controller.
      _predictiveRequestPending = false;
      final RefreshController previous =
          _ownedAutoController ?? oldWidget.controller;
      final RefreshStatus? oldHeaderStatus = previous.headerStatus;
      final LoadStatus? oldFooterStatus =
          previous.pendingFooterStatus ?? previous.footerStatus;

      previous.detachPosition();
      if (_ownedAutoController != null) {
        _ownedAutoController!.dispose();
        _ownedAutoController = null;
      }

      _lastLoadContentExtent = null;
      if (widget.controller.isAutoManaged) {
        _ownedAutoController = _createOwnedController();
      }

      final RefreshController next = effectiveController;
      next.bindState(this);
      next.updateTimeouts(
        refreshTimeout: widget.refreshTimeout,
        loadTimeout: widget.loadTimeout,
      );

      if (oldHeaderStatus != null) {
        next.headerMode?.value = oldHeaderStatus;
      }
      if (oldFooterStatus != null) {
        next.footerMode?.value = oldFooterStatus;
      }
      // The previous controller can no longer release a drag lock it took for a
      // programmatic scroll.
      if (!next.isTwoLevel) {
        _canDrag = true;
      }
    } else {
      effectiveController.updateTimeouts(
        refreshTimeout: widget.refreshTimeout,
        loadTimeout: widget.loadTimeout,
      );
    }
    super.didUpdateWidget(oldWidget);
    scheduleViewportFill();
  }

  RefreshController _createOwnedController() =>
      RefreshController.internalAutoManaged(
        initialRefresh: widget.controller.initialRefresh,
      );

  @override
  void initState() {
    if (widget.controller.isAutoManaged) {
      _ownedAutoController = _createOwnedController();
    }
    final ctrl = effectiveController;
    if (ctrl.initialRefresh) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          effectiveController.requestRefresh();
        }
      });
    }
    ctrl.bindState(this);
    ctrl.updateTimeouts(
      refreshTimeout: widget.refreshTimeout,
      loadTimeout: widget.loadTimeout,
    );
    super.initState();
  }

  @override
  void deactivate() {
    effectiveController.detachPosition();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    effectiveController.bindState(this);
  }

  @override
  void dispose() {
    final ctrl = effectiveController;
    ctrl.detachPosition();
    if (_ownedAutoController != null) {
      _ownedAutoController!.dispose();
      _ownedAutoController = null;
    }
    super.dispose();
  }

  Axis _resolveScrollAxis() {
    if (widget.scrollDirection != null) return widget.scrollDirection!;
    final child = widget.child;
    if (child is ScrollView) return child.scrollDirection;
    return Axis.vertical;
  }

  bool _handleScrollNotification(
    ScrollNotification notification,
    RefreshConfiguration? conf,
  ) {
    // CRITICAL: Ignore notifications bubbling up from nested scroll views
    // (e.g., horizontal carousels inside vertical feed cards).
    if (notification.depth != 0) {
      return false;
    }

    final ctrl = effectiveController;
    // New user input (touch drag, or a mouse wheel / trackpad tick) may ask for
    // more again even if the previous load added nothing.
    if ((notification is ScrollStartNotification &&
            notification.dragDetails != null) ||
        (notification is UserScrollNotification &&
            notification.direction == ScrollDirection.reverse)) {
      _lastLoadContentExtent = null;
      return false;
    }

    if (notification is ScrollEndNotification) {
      _smoothedVelocity = 0.0;
      _lastScrollTimestampUs = 0;
      ctrl.scrollVelocity = 0.0;
      ctrl.fastFlingShieldActive.value = false;
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final int nowUs = _velocityClock.elapsedMicroseconds;
      final double delta = notification.scrollDelta ?? 0.0;
      if (_lastScrollTimestampUs > 0) {
        final int dtUs = nowUs - _lastScrollTimestampUs;
        if (dtUs > 500 && dtUs < 250000) {
          final double instantVelocity = (delta * 1000000.0) / dtUs;
          _smoothedVelocity = _smoothedVelocity * 0.65 + instantVelocity * 0.35;
        }
      }
      _lastScrollTimestampUs = nowUs;
      ctrl.scrollVelocity = _smoothedVelocity;
      final double absVel = _smoothedVelocity.abs();
      if (!ctrl.fastFlingShieldActive.value && absVel > 4200.0) {
        ctrl.fastFlingShieldActive.value = true;
      } else if (ctrl.fastFlingShieldActive.value && absVel < 2200.0) {
        ctrl.fastFlingShieldActive.value = false;
      }

      if (_isPredictiveLoadingActive(conf) &&
          !_predictiveRequestPending &&
          !ctrl.isRefresh &&
          ctrl.footerMode?.value == LoadStatus.idle) {
        final ScrollMetrics metrics = notification.metrics;
        final double remaining = metrics.maxScrollExtent - metrics.pixels;
        final double baseThreshold = conf?.preloadThreshold ?? 200.0;
        final bool velocityAdaptive =
            conf?.enableVelocityAdaptivePrefetch ?? true;
        final Duration estDuration =
            conf?.estimatedFetchDuration ?? const Duration(milliseconds: 450);
        final double maxThreshold = conf?.maxPredictiveThreshold ?? 2400.0;
        double effectiveThreshold = baseThreshold;

        if (velocityAdaptive && _smoothedVelocity > 0.0) {
          final double fetchSec =
              _emaFetchSeconds ?? (estDuration.inMicroseconds / 1000000.0);
          final double leadPixels = _smoothedVelocity * fetchSec;
          if (leadPixels > baseThreshold) {
            effectiveThreshold = leadPixels.clamp(baseThreshold, maxThreshold);
          }
        }
        ctrl.activePrefetchThreshold = effectiveThreshold;

        if (delta > 0 &&
            remaining <= effectiveThreshold &&
            metrics.pixels > metrics.minScrollExtent &&
            !_lastLoadAddedNothing) {
          _requestPredictiveLoad();
        }
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final RefreshConfiguration? configuration =
        RefreshConfiguration.of(context);
    Widget? body;
    if (widget.builder != null) {
      body = widget.builder!(
        context,
        _getScrollPhysics(
          configuration,
          const AlwaysScrollableScrollPhysics(),
        ) as RefreshPhysics,
      );
    } else {
      body = _buildBodyBySlivers(widget.child, configuration);
    }
    if (configuration == null) {
      body = RefreshConfiguration(child: body!);
    }

    body = NotificationListener<ScrollNotification>(
      onNotification: (notification) =>
          _handleScrollNotification(notification, configuration),
      child: body!,
    );

    if (widget.enableTwoLevel) {
      final Axis axis = _resolveScrollAxis();
      return LayoutBuilder(
        builder: (c2, cons) {
          viewportExtent = axis == Axis.horizontal
              ? cons.biggest.width
              : cons.biggest.height;
          return body!;
        },
      );
    }
    return body;
  }
}
