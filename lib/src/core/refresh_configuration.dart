import 'package:flutter/widgets.dart';

import 'enums.dart';

/// Controls how [SmartScroll] widgets behave in a subtree, similar to [ScrollConfiguration].
class RefreshConfiguration extends InheritedWidget {
  const RefreshConfiguration({
    super.key,
    required super.child,
    this.headerBuilder,
    this.footerBuilder,
    this.dragSpeedRatio = 1.0,
    this.shouldFooterFollowWhenNotFull,
    this.enableScrollWhenTwoLevel = true,
    this.enableLoadingWhenNoData = false,
    this.enableBallisticRefresh = false,
    this.springDescription = const SpringDescription(
      mass: 1.0,
      stiffness: 100,
      damping: 16,
    ),
    this.enableScrollWhenRefreshCompleted = true,
    this.enableLoadingWhenFailed = true,
    this.twiceTriggerDistance = 150.0,
    this.closeTwoLevelDistance = 80.0,
    this.skipCanRefresh = false,
    this.maxOverScrollExtent,
    this.enableBallisticLoad = true,
    this.maxUnderScrollExtent,
    this.headerTriggerDistance = 80.0,
    this.footerTriggerDistance = 15.0,
    this.hideFooterWhenNotFull = false,
    this.enableRefreshVibrate = true,
    this.enableLoadMoreVibrate = true,
    this.topHitBoundary,
    this.bottomHitBoundary,
    this.enablePredictiveLoading = false,
    this.preloadThreshold = 200.0,
    this.enableVelocityAdaptivePrefetch = true,
    this.estimatedFetchDuration = const Duration(milliseconds: 450),
    this.maxPredictiveThreshold = 2400.0,
  })  : assert(headerTriggerDistance > 0),
        assert(twiceTriggerDistance > 0),
        assert(closeTwoLevelDistance > 0),
        assert(dragSpeedRatio > 0),
        assert(maxPredictiveThreshold >= preloadThreshold);

  /// Absorbs attributes from an ancestor [RefreshConfiguration].
  RefreshConfiguration.copyAncestor({
    super.key,
    required BuildContext context,
    required super.child,
    IndicatorBuilder? headerBuilder,
    IndicatorBuilder? footerBuilder,
    double? dragSpeedRatio,
    ShouldFollowContent? shouldFooterFollowWhenNotFull,
    bool? enableScrollWhenTwoLevel,
    bool? enableBallisticRefresh,
    bool? enableBallisticLoad,
    bool? enableLoadingWhenNoData,
    SpringDescription? springDescription,
    bool? enableScrollWhenRefreshCompleted,
    bool? enableLoadingWhenFailed,
    double? twiceTriggerDistance,
    double? closeTwoLevelDistance,
    bool? skipCanRefresh,
    double? maxOverScrollExtent,
    double? maxUnderScrollExtent,
    double? topHitBoundary,
    double? bottomHitBoundary,
    double? headerTriggerDistance,
    double? footerTriggerDistance,
    bool? enableRefreshVibrate,
    bool? enableLoadMoreVibrate,
    bool? hideFooterWhenNotFull,
    bool? enablePredictiveLoading,
    double? preloadThreshold,
    bool? enableVelocityAdaptivePrefetch,
    Duration? estimatedFetchDuration,
    double? maxPredictiveThreshold,
  })  : assert(RefreshConfiguration.of(context) != null,
            'No RefreshConfiguration found in ancestor tree to copy from.'),
        headerBuilder =
            headerBuilder ?? RefreshConfiguration.of(context)!.headerBuilder,
        footerBuilder =
            footerBuilder ?? RefreshConfiguration.of(context)!.footerBuilder,
        dragSpeedRatio =
            dragSpeedRatio ?? RefreshConfiguration.of(context)!.dragSpeedRatio,
        twiceTriggerDistance = twiceTriggerDistance ??
            RefreshConfiguration.of(context)!.twiceTriggerDistance,
        closeTwoLevelDistance = closeTwoLevelDistance ??
            RefreshConfiguration.of(context)!.closeTwoLevelDistance,
        shouldFooterFollowWhenNotFull = shouldFooterFollowWhenNotFull ??
            RefreshConfiguration.of(context)!.shouldFooterFollowWhenNotFull,
        enableScrollWhenTwoLevel = enableScrollWhenTwoLevel ??
            RefreshConfiguration.of(context)!.enableScrollWhenTwoLevel,
        enableBallisticRefresh = enableBallisticRefresh ??
            RefreshConfiguration.of(context)!.enableBallisticRefresh,
        enableBallisticLoad = enableBallisticLoad ??
            RefreshConfiguration.of(context)!.enableBallisticLoad,
        enableLoadingWhenNoData = enableLoadingWhenNoData ??
            RefreshConfiguration.of(context)!.enableLoadingWhenNoData,
        springDescription = springDescription ??
            RefreshConfiguration.of(context)!.springDescription,
        enableScrollWhenRefreshCompleted = enableScrollWhenRefreshCompleted ??
            RefreshConfiguration.of(context)!.enableScrollWhenRefreshCompleted,
        skipCanRefresh =
            skipCanRefresh ?? RefreshConfiguration.of(context)!.skipCanRefresh,
        enableLoadingWhenFailed = enableLoadingWhenFailed ??
            RefreshConfiguration.of(context)!.enableLoadingWhenFailed,
        maxOverScrollExtent = maxOverScrollExtent ??
            RefreshConfiguration.of(context)!.maxOverScrollExtent,
        maxUnderScrollExtent = maxUnderScrollExtent ??
            RefreshConfiguration.of(context)!.maxUnderScrollExtent,
        topHitBoundary =
            topHitBoundary ?? RefreshConfiguration.of(context)!.topHitBoundary,
        bottomHitBoundary = bottomHitBoundary ??
            RefreshConfiguration.of(context)!.bottomHitBoundary,
        headerTriggerDistance = headerTriggerDistance ??
            RefreshConfiguration.of(context)!.headerTriggerDistance,
        footerTriggerDistance = footerTriggerDistance ??
            RefreshConfiguration.of(context)!.footerTriggerDistance,
        hideFooterWhenNotFull = hideFooterWhenNotFull ??
            RefreshConfiguration.of(context)!.hideFooterWhenNotFull,
        enableRefreshVibrate = enableRefreshVibrate ??
            RefreshConfiguration.of(context)!.enableRefreshVibrate,
        enableLoadMoreVibrate = enableLoadMoreVibrate ??
            RefreshConfiguration.of(context)!.enableLoadMoreVibrate,
        enablePredictiveLoading = enablePredictiveLoading ??
            RefreshConfiguration.of(context)!.enablePredictiveLoading,
        preloadThreshold = preloadThreshold ??
            RefreshConfiguration.of(context)!.preloadThreshold,
        enableVelocityAdaptivePrefetch = enableVelocityAdaptivePrefetch ??
            RefreshConfiguration.of(context)!.enableVelocityAdaptivePrefetch,
        estimatedFetchDuration = estimatedFetchDuration ??
            RefreshConfiguration.of(context)!.estimatedFetchDuration,
        maxPredictiveThreshold = maxPredictiveThreshold ??
            RefreshConfiguration.of(context)!.maxPredictiveThreshold;

  /// Global default header builder.
  final IndicatorBuilder? headerBuilder;

  /// Global default footer builder.
  final IndicatorBuilder? footerBuilder;

  /// Whether footer should follow content when content doesn't fill viewport.
  final ShouldFollowContent? shouldFooterFollowWhenNotFull;

  /// Whether footer should be hidden when content doesn't fill viewport.
  final bool hideFooterWhenNotFull;

  /// Custom spring simulation settings for spring-back animations.
  final SpringDescription springDescription;

  /// Drag resistance multiplier for overscroll.
  final double dragSpeedRatio;

  /// Whether to directly skip [RefreshStatus.canRefresh] into [RefreshStatus.refreshing].
  final bool skipCanRefresh;

  /// Whether scrolling is permitted while the secondary floor is active.
  final bool enableScrollWhenTwoLevel;

  /// Whether scrolling is permitted while in completed status before retracting.
  final bool enableScrollWhenRefreshCompleted;

  /// Whether to trigger refresh via fling ballistic simulation.
  final bool enableBallisticRefresh;

  /// Whether to trigger loading via fling ballistic simulation.
  final bool enableBallisticLoad;

  /// Whether footer can trigger load when in [LoadStatus.failed] state.
  final bool enableLoadingWhenFailed;

  /// Whether footer can trigger load when in [LoadStatus.noMore] state.
  final bool enableLoadingWhenNoData;

  /// Distance past boundary to trigger refresh.
  final double headerTriggerDistance;

  /// Distance past boundary to trigger two-level secondary floor.
  final double twiceTriggerDistance;

  /// Distance threshold to close secondary floor.
  final double closeTwoLevelDistance;

  /// Remaining extent distance threshold to trigger load-more.
  final double footerTriggerDistance;

  /// Maximum overscroll distance past top/leading edge.
  final double? maxOverScrollExtent;

  /// Maximum overscroll distance past bottom/trailing edge.
  final double? maxUnderScrollExtent;

  /// Top boundary stopping point for fling simulation.
  final double? topHitBoundary;

  /// Bottom boundary stopping point for fling simulation.
  final double? bottomHitBoundary;

  /// Haptic feedback toggle on pull-to-refresh trigger.
  final bool enableRefreshVibrate;

  /// Haptic feedback toggle on load-more trigger.
  final bool enableLoadMoreVibrate;

  /// Enables predictive pre-fetching pagination before hitting the absolute bottom,
  /// and loads further pages while a list or grid is too short to scroll.
  final bool enablePredictiveLoading;

  /// Distance in pixels before the list end to begin predictive loading.
  final double preloadThreshold;

  /// Scales predictive prefetch distance dynamically with scroll velocity and fetch RTT.
  final bool enableVelocityAdaptivePrefetch;

  /// Baseline estimated API round-trip duration used for velocity-adaptive prefetching.
  final Duration estimatedFetchDuration;

  /// Upper bound in pixels for velocity-adaptive predictive threshold.
  final double maxPredictiveThreshold;

  static RefreshConfiguration? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<RefreshConfiguration>();
  }

  @override
  bool updateShouldNotify(RefreshConfiguration oldWidget) {
    return skipCanRefresh != oldWidget.skipCanRefresh ||
        hideFooterWhenNotFull != oldWidget.hideFooterWhenNotFull ||
        dragSpeedRatio != oldWidget.dragSpeedRatio ||
        enableScrollWhenRefreshCompleted !=
            oldWidget.enableScrollWhenRefreshCompleted ||
        enableBallisticRefresh != oldWidget.enableBallisticRefresh ||
        enableScrollWhenTwoLevel != oldWidget.enableScrollWhenTwoLevel ||
        closeTwoLevelDistance != oldWidget.closeTwoLevelDistance ||
        footerTriggerDistance != oldWidget.footerTriggerDistance ||
        headerTriggerDistance != oldWidget.headerTriggerDistance ||
        twiceTriggerDistance != oldWidget.twiceTriggerDistance ||
        maxUnderScrollExtent != oldWidget.maxUnderScrollExtent ||
        oldWidget.maxOverScrollExtent != maxOverScrollExtent ||
        enableLoadingWhenFailed != oldWidget.enableLoadingWhenFailed ||
        topHitBoundary != oldWidget.topHitBoundary ||
        enableRefreshVibrate != oldWidget.enableRefreshVibrate ||
        enableLoadMoreVibrate != oldWidget.enableLoadMoreVibrate ||
        bottomHitBoundary != oldWidget.bottomHitBoundary ||
        enablePredictiveLoading != oldWidget.enablePredictiveLoading ||
        preloadThreshold != oldWidget.preloadThreshold ||
        enableVelocityAdaptivePrefetch !=
            oldWidget.enableVelocityAdaptivePrefetch ||
        estimatedFetchDuration != oldWidget.estimatedFetchDuration ||
        maxPredictiveThreshold != oldWidget.maxPredictiveThreshold;
  }
}
