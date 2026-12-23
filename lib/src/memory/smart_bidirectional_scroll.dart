import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../internals/refresh_physics.dart';
import '../smart_refresher.dart';

/// Signature for building an item inside [SmartBidirectionalScroll].
typedef BidirectionalItemBuilder<T> = Widget Function(
  BuildContext context,
  T item,
  int relativeIndex,
);

/// Zero-Jump Bidirectional Infinite Scroll View powered by Flutter's dual-sliver
/// `center` anchor protocol and [SmartScroll]'s 120Hz physics engine.
///
/// Solves the classic chat/timeline scroll-jump bug:
/// - Appending older variable-height items to [leadingItems] expands **upward**
///   away from the center anchor (`0.0px` visual shift — zero `jumpTo` hacks or
///   height measurement needed).
/// - Appending newer items to [trailingItems] expands **downward** from the anchor.
/// - Evicting items from the far tail of [leadingItems] or [trailingItems] preserves
///   exact viewport pixel stability while keeping memory $O(1)$ bounded.
class SmartBidirectionalScroll<T> extends StatefulWidget {
  const SmartBidirectionalScroll({
    super.key,
    this.controller,
    required this.leadingItems,
    required this.trailingItems,
    required this.itemBuilder,
    this.leadingIndicatorBuilder,
    this.footer,
    this.onLoadOlder,
    this.onLoadNewer,
    this.onAsyncLoadOlder,
    this.onAsyncLoadNewer,
    this.olderTriggerDistance = 72.0,
    this.olderPreloadDistance = 400.0,
    this.scrollController,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.anchor = 0.0,
    this.cacheExtent,
    this.padding,
    this.physics,
  })  : assert(olderTriggerDistance > 0),
        assert(olderPreloadDistance >= 0);

  /// Optional [RefreshController] governing footer state and programmatic control.
  final RefreshController? controller;

  /// Items positioned **before** the anchor in reverse distance from anchor:
  /// - `leadingItems[0]` is rendered immediately adjacent to `trailingItems[0]`.
  /// - Adding older items via `leadingItems.addAll(olderBatch)` places them at
  ///   the far leading edge with **0.0px viewport shift**.
  final List<T> leadingItems;

  /// Items positioned **at and after** the anchor in forward order:
  /// - `trailingItems[0]` sits directly on the `0.0` anchor origin.
  final List<T> trailingItems;

  /// Builder for each item. `relativeIndex` is negative (`-1, -2, ...`) for
  /// [leadingItems] and non-negative (`0, 1, 2, ...`) for [trailingItems].
  final BidirectionalItemBuilder<T> itemBuilder;

  /// Optional custom builder for the top/leading history-loading indicator.
  /// Receives `(context, RefreshStatus status, double pullProgress)`.
  final Widget Function(
    BuildContext context,
    RefreshStatus status,
    double pullProgress,
  )? leadingIndicatorBuilder;

  /// Footer indicator triggered when pulling past the trailing edge (loading newer items).
  final Widget? footer;

  /// Callback when older items are needed: when scrolling within
  /// [olderPreloadDistance] of the oldest item, or when pulling past it.
  /// Call [SmartBidirectionalScrollState.completeLoadOlder] on the state or prefer [onAsyncLoadOlder].
  final VoidCallback? onLoadOlder;

  /// Synchronous callback when footer load triggers (load newer).
  final VoidCallback? onLoadNewer;

  /// Like [onLoadOlder], but completes by itself when the future does.
  ///
  /// A load that adds nothing to [leadingItems] is taken as the end of the
  /// history: from then on only a pull asks again. A failed load is retried by the
  /// next drag. Give the widget a new key when it shows another conversation.
  final Future<void> Function()? onAsyncLoadOlder;

  /// Async callback when trailing footer triggers (return `true` if more newer items exist).
  final Future<bool> Function()? onAsyncLoadNewer;

  /// Overscroll distance in pixels past `minScrollExtent` required to trigger [onAsyncLoadOlder].
  final double olderTriggerDistance;

  /// Distance in pixels before the oldest item at which scrolling towards it loads
  /// more automatically. Set to `0` to load only when pulling past the oldest item.
  final double olderPreloadDistance;

  final ScrollController? scrollController;
  final Axis scrollDirection;
  final bool reverse;
  final double anchor;
  final double? cacheExtent;
  final EdgeInsets? padding;
  final ScrollPhysics? physics;

  @override
  State<SmartBidirectionalScroll<T>> createState() =>
      SmartBidirectionalScrollState<T>();
}

class SmartBidirectionalScrollState<T>
    extends State<SmartBidirectionalScroll<T>> {
  final Key _centerSliverKey = UniqueKey();
  RefreshController? _internalController;

  final ValueNotifier<double> _leadingPullNotifier = ValueNotifier<double>(0.0);
  final ValueNotifier<RefreshStatus> _leadingStatusNotifier =
      ValueNotifier<RefreshStatus>(RefreshStatus.idle);
  bool _armedForOlderRelease = false;
  Timer? _olderCompleteTimer;

  /// Extent reserved past the oldest item while a load is running.
  static const double _kLoadingSpace = 44.0;

  /// Whether the running load started before its indicator space came into view.
  final ValueNotifier<bool> _leadingOverlayHidden = ValueNotifier<bool>(false);

  /// [SmartBidirectionalScroll.leadingItems] when the last load started. While it
  /// still matches, that load added nothing and is not repeated automatically.
  int? _requestedLength;
  T? _requestedOldest;
  bool _olderLoadFailed = false;

  RefreshController get effectiveController =>
      widget.controller ?? (_internalController ??= RefreshController());

  bool get _hasOlderLoader =>
      widget.onLoadOlder != null || widget.onAsyncLoadOlder != null;

  bool get _hasNewerLoader =>
      widget.onLoadNewer != null || widget.onAsyncLoadNewer != null;

  T? get _oldestItem => widget.leadingItems.isNotEmpty
      ? widget.leadingItems.last
      : (widget.trailingItems.isNotEmpty ? widget.trailingItems.first : null);

  /// Marks a synchronous [SmartBidirectionalScroll.onLoadOlder] operation complete.
  void completeLoadOlder({bool failed = false}) {
    if (!mounted) return;
    _olderLoadFailed = failed;
    _leadingStatusNotifier.value =
        failed ? RefreshStatus.failed : RefreshStatus.completed;
    _olderCompleteTimer?.cancel();
    _olderCompleteTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) {
        _leadingStatusNotifier.value = RefreshStatus.idle;
        _leadingPullNotifier.value = 0.0;
        _leadingOverlayHidden.value = false;
      }
    });
  }

  void _triggerLoadOlder({bool automatic = false}) {
    if (_leadingStatusNotifier.value == RefreshStatus.refreshing) return;
    // Otherwise the end of the previous load would reset this one.
    _olderCompleteTimer?.cancel();
    _olderCompleteTimer = null;
    _armedForOlderRelease = false;
    _requestedLength = widget.leadingItems.length;
    _requestedOldest = _oldestItem;
    _olderLoadFailed = false;
    _leadingOverlayHidden.value = automatic;
    _leadingStatusNotifier.value = RefreshStatus.refreshing;
    if (!automatic) {
      HapticFeedback.mediumImpact();
    }

    widget.onLoadOlder?.call();
    final asyncOlder = widget.onAsyncLoadOlder;
    if (asyncOlder != null) {
      Future<void>.sync(asyncOlder).then((_) {
        completeLoadOlder();
      }, onError: (Object _) {
        completeLoadOlder(failed: true);
      });
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0 || !_hasOlderLoader) return false;

    // Items inserted during a spring back end that scroll within the layout, when
    // nothing may be rebuilt.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) _handleScrollNotification(notification);
        })
        ..ensureVisualUpdate();
    } else {
      _handleScrollNotification(notification);
    }
    return false;
  }

  void _handleScrollNotification(ScrollNotification notification) {
    final ScrollMetrics m = notification.metrics;
    final double overscrollLeading =
        math.max(0.0, m.minScrollExtent - m.pixels);

    if (notification is ScrollStartNotification &&
        notification.dragDetails != null &&
        (_olderLoadFailed || _oldestItem != _requestedOldest)) {
      _requestedLength = null;
    }
    if (_shouldPreloadOlder(notification)) {
      _triggerLoadOlder(automatic: true);
    }
    if (_leadingOverlayHidden.value &&
        notification is ScrollUpdateNotification &&
        m.pixels - m.minScrollExtent <= _kLoadingSpace) {
      _leadingOverlayHidden.value = false;
    }

    if (_leadingStatusNotifier.value != RefreshStatus.refreshing) {
      final double progress =
          (overscrollLeading / widget.olderTriggerDistance).clamp(0.0, 1.5);
      _leadingPullNotifier.value = progress;

      if (notification is ScrollUpdateNotification &&
          notification.dragDetails != null) {
        if (overscrollLeading >= widget.olderTriggerDistance) {
          if (!_armedForOlderRelease) {
            _armedForOlderRelease = true;
            _leadingStatusNotifier.value = RefreshStatus.canRefresh;
            HapticFeedback.selectionClick();
          }
        } else {
          if (_armedForOlderRelease) {
            _armedForOlderRelease = false;
            _leadingStatusNotifier.value = RefreshStatus.idle;
          }
        }
      } else if ((notification is ScrollUpdateNotification &&
              notification.dragDetails == null) ||
          notification is ScrollEndNotification) {
        if (_armedForOlderRelease) {
          _armedForOlderRelease = false;
          _triggerLoadOlder();
        }
      }
    }
  }

  bool _shouldPreloadOlder(ScrollNotification notification) {
    final ScrollMetrics m = notification.metrics;
    return widget.olderPreloadDistance > 0.0 &&
        notification is ScrollUpdateNotification &&
        (notification.scrollDelta ?? 0.0) < 0.0 &&
        // Springing back from the newest end is not a request for older items.
        m.pixels <= m.maxScrollExtent &&
        m.pixels - m.minScrollExtent <= widget.olderPreloadDistance &&
        _leadingStatusNotifier.value != RefreshStatus.refreshing &&
        // Without any item the first page is still on its way.
        (widget.leadingItems.isNotEmpty || widget.trailingItems.isNotEmpty) &&
        widget.leadingItems.length != _requestedLength;
  }

  @override
  void didUpdateWidget(covariant SmartBidirectionalScroll<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != null && _internalController != null) {
      _internalController!.dispose();
      _internalController = null;
    }
  }

  @override
  void dispose() {
    _olderCompleteTimer?.cancel();
    _olderCompleteTimer = null;
    _leadingPullNotifier.dispose();
    _leadingStatusNotifier.dispose();
    _leadingOverlayHidden.dispose();
    _internalController?.dispose();
    _internalController = null;
    super.dispose();
  }

  Alignment _resolveLeadingAlignment() {
    if (widget.scrollDirection == Axis.vertical) {
      return widget.reverse ? Alignment.bottomCenter : Alignment.topCenter;
    }
    return widget.reverse ? Alignment.centerRight : Alignment.centerLeft;
  }

  EdgeInsets _resolveLeadingOverlayMargin() {
    if (widget.scrollDirection == Axis.vertical) {
      return widget.reverse
          ? const EdgeInsets.only(bottom: 10)
          : const EdgeInsets.only(top: 10);
    }
    return widget.reverse
        ? const EdgeInsets.only(right: 10)
        : const EdgeInsets.only(left: 10);
  }

  Widget _buildLeadingOverlay() {
    return ValueListenableBuilder<bool>(
      valueListenable: _leadingOverlayHidden,
      builder: (context, hidden, child) =>
          hidden ? const SizedBox.shrink() : child!,
      child: _buildDefaultLeadingOverlay(),
    );
  }

  Widget _buildDefaultLeadingOverlay() {
    return ValueListenableBuilder<RefreshStatus>(
      valueListenable: _leadingStatusNotifier,
      builder: (context, status, _) {
        return ValueListenableBuilder<double>(
          valueListenable: _leadingPullNotifier,
          builder: (context, progress, _) {
            if (status == RefreshStatus.idle && progress <= 0.02) {
              return const SizedBox.shrink();
            }
            if (widget.leadingIndicatorBuilder != null) {
              return widget.leadingIndicatorBuilder!(context, status, progress);
            }
            final bool spinning = status == RefreshStatus.refreshing;
            return IgnorePointer(
              child: Padding(
                padding: _resolveLeadingOverlayMargin(),
                child: Opacity(
                  opacity: spinning ? 1.0 : progress.clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xE618181B),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          spinning
                              ? const CupertinoActivityIndicator(
                                  radius: 8,
                                  color: CupertinoColors.white,
                                )
                              : CupertinoActivityIndicator.partiallyRevealed(
                                  radius: 8,
                                  progress: progress.clamp(0.0, 1.0),
                                  color: CupertinoColors.white,
                                ),
                          const SizedBox(width: 8),
                          Text(
                            spinning
                                ? 'Loading history...'
                                : (status == RefreshStatus.canRefresh
                                    ? 'Release to load older'
                                    : 'Pull for older'),
                            style: const TextStyle(
                              color: CupertinoColors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final RefreshConfiguration? conf = RefreshConfiguration.of(context);
    final EdgeInsets resolvedPadding = widget.padding ?? EdgeInsets.zero;
    final bool isVertical = widget.scrollDirection == Axis.vertical;

    final EdgeInsets leadingPadding = isVertical
        ? EdgeInsets.only(
            left: resolvedPadding.left,
            right: resolvedPadding.right,
            top: widget.reverse ? 0.0 : resolvedPadding.top,
            bottom: widget.reverse ? resolvedPadding.bottom : 0.0,
          )
        : EdgeInsets.only(
            top: resolvedPadding.top,
            bottom: resolvedPadding.bottom,
            left: widget.reverse ? 0.0 : resolvedPadding.left,
            right: widget.reverse ? resolvedPadding.right : 0.0,
          );

    final EdgeInsets trailingPadding = isVertical
        ? EdgeInsets.only(
            left: resolvedPadding.left,
            right: resolvedPadding.right,
            bottom: widget.reverse ? 0.0 : resolvedPadding.bottom,
            top: widget.reverse ? resolvedPadding.top : 0.0,
          )
        : EdgeInsets.only(
            top: resolvedPadding.top,
            bottom: resolvedPadding.bottom,
            right: widget.reverse ? 0.0 : resolvedPadding.right,
            left: widget.reverse ? resolvedPadding.left : 0.0,
          );

    return Stack(
      alignment: _resolveLeadingAlignment(),
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _onScrollNotification,
          child: SmartScroll.builder(
            controller: effectiveController,
            enablePullDown: false,
            enablePullUp: _hasNewerLoader,
            onLoading: widget.onLoadNewer,
            onAsyncLoading: widget.onAsyncLoadNewer,
            builder: (BuildContext context, RefreshPhysics refreshPhysics) {
              // Ensure bouncing overscroll at both ends so leading pull is always reachable.
              final ScrollPhysics basePhysics = widget.physics ??
                  const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  );
              final ScrollPhysics mergedPhysics = _hasNewerLoader
                  ? refreshPhysics.applyTo(basePhysics)
                  : basePhysics;

              final Widget? footerWidget = _hasNewerLoader
                  ? (widget.footer ??
                      conf?.footerBuilder?.call() ??
                      SmartScroll.ofState(context)!.defaultFooter)
                  : null;

              return CustomScrollView(
                controller: widget.scrollController,
                scrollDirection: widget.scrollDirection,
                reverse: widget.reverse,
                anchor: widget.anchor,
                // ignore: deprecated_member_use
                cacheExtent: widget.cacheExtent,
                center: _centerSliverKey,
                physics: mergedPhysics,
                slivers: <Widget>[
                  // Native SliverToBoxAdapter handles GrowthDirection.reverse cleanly
                  SliverToBoxAdapter(
                    child: ValueListenableBuilder<RefreshStatus>(
                      valueListenable: _leadingStatusNotifier,
                      builder: (context, status, _) {
                        final bool occupySpace =
                            status == RefreshStatus.refreshing;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          height:
                              isVertical && occupySpace ? _kLoadingSpace : 0.0,
                          width:
                              !isVertical && occupySpace ? _kLoadingSpace : 0.0,
                        );
                      },
                    ),
                  ),
                  SliverPadding(
                    padding: leadingPadding,
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext context, int index) {
                          return widget.itemBuilder(
                            context,
                            widget.leadingItems[index],
                            -(index + 1),
                          );
                        },
                        childCount: widget.leadingItems.length,
                      ),
                    ),
                  ),
                  SliverPadding(
                    key: _centerSliverKey,
                    padding: trailingPadding,
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (BuildContext context, int index) {
                          return widget.itemBuilder(
                            context,
                            widget.trailingItems[index],
                            index,
                          );
                        },
                        childCount: widget.trailingItems.length,
                      ),
                    ),
                  ),
                  if (footerWidget != null) footerWidget,
                ],
              );
            },
          ),
        ),
        if (_hasOlderLoader) _buildLeadingOverlay(),
      ],
    );
  }
}
