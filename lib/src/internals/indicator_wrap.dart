// ignore_for_file: avoid_bool_literals_in_conditional_expressions

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../smart_refresher.dart';
import 'refresh_localizations.dart';
import 'slivers.dart';

typedef VoidFutureCallBack = Future<void> Function();

typedef OffsetCallBack = void Function(double offset);

typedef ModeChangeCallBack<T> = void Function(T? mode);

/// a widget  implements ios pull down refresh effect and Android material RefreshIndicator overScroll effect
abstract class RefreshIndicator extends StatefulWidget {
  const RefreshIndicator(
      {super.key,
      this.height = 60.0,
      this.offset = 0.0,
      this.completeDuration = const Duration(milliseconds: 500),
      this.refreshStyle = RefreshStyle.Follow});

  /// refresh display style
  final RefreshStyle? refreshStyle;

  /// the visual extent indicator
  final double height;

  //layout offset
  final double offset;

  /// the stopped time when refresh complete or fail
  final Duration completeDuration;
}

/// a widget  implements  pull up load
abstract class LoadIndicator extends StatefulWidget {
  const LoadIndicator(
      {super.key,
      this.onClick,
      this.loadStyle = LoadStyle.ShowAlways,
      this.height = 60.0});

  /// load more display style
  final LoadStyle loadStyle;

  /// the visual extent indicator
  final double height;

  /// callback when user click footer
  final VoidCallback? onClick;
}

abstract class RefreshIndicatorState<T extends RefreshIndicator>
    extends State<T>
    with IndicatorStateMixin<T, RefreshStatus>, RefreshProcessor {
  /// Previous header mode, used to detect drag-time threshold toggles
  /// (idle <-> canRefresh) that must not reset indicator visuals.
  RefreshStatus _previousMode = RefreshStatus.idle;

  /// Identifies the current mode, so that work scheduled by [endRefresh] is
  /// dropped once something newer (e.g. another refresh) took over.
  int _modeToken = 0;

  /// The drag that was already overscrolled when the refresh finished. It keeps
  /// control of the list, but cannot arm another refresh until it returns to the
  /// edge.
  ScrollActivity? _dragHeldAtCompletion;

  /// Keeps the header open instead of finishing the previous refresh, because a
  /// new one was requested in the meantime.
  void cancelPendingCompletion() => _modeToken++;

  RenderSliverRefresh? get _renderHeader {
    final RenderObject? sliver = renderSliver;
    return sliver is RenderSliverRefresh ? sliver : null;
  }

  /// Scroll offset relative to where the content starts.
  double get _contentPixels =>
      _position!.pixels - (_renderHeader?.leadingEdge ?? 0.0);

  bool _inVisual() {
    return _contentPixels < 0.0;
  }

  @override
  double _calculateScrollOffset() {
    // A header that grows backward opens before the content instead of pushing it,
    // so its own extent is already part of the offset. Front takes no extent.
    final bool isExtentIncluded = widget.refreshStyle != RefreshStyle.Front &&
        (_renderHeader?.growsBackward ?? false);
    return (floating && !isExtentIncluded
            ? (mode == RefreshStatus.twoLeveling ||
                    mode == RefreshStatus.twoLevelOpening ||
                    mode == RefreshStatus.twoLevelClosing
                ? refresherState!.viewportExtent
                : widget.height)
            : 0.0) -
        _contentPixels;
  }

  @override
  void _handleOffsetChange() {
    if (!mounted) {
      return;
    }
    // Fast in-bounds short-circuit: 0 method dispatches while scrolling inside list content
    if (!floating && _contentPixels > 0.0 && mode == RefreshStatus.idle) {
      final ctrl = _activeController;
      if (ctrl != null && ctrl.headerOffsetNotifier.value != 0.0) {
        ctrl.headerOffsetNotifier.value = 0.0;
      }
      return;
    }
    super._handleOffsetChange();
    // A single event can jump from overscroll straight into content, skipping the
    // resting position where a finished refresh normally returns to idle.
    if (_lastComputedOffset < 0.0 &&
        !floating &&
        (mode == RefreshStatus.completed || mode == RefreshStatus.failed)) {
      _dragHeldAtCompletion = null;
      mode = RefreshStatus.idle;
    }
    _activeController?.headerOffsetNotifier.value =
        math.max(0.0, _lastComputedOffset);
    // Reuse _lastComputedOffset from super instead of recomputing
    onOffsetChange(_lastComputedOffset);
  }

  // handle the  state change between canRefresh and idle canRefresh  before refreshing
  @override
  void _dispatchModeByOffset(double offset) {
    if (mode == RefreshStatus.twoLeveling) {
      if (_position!.pixels > configuration!.closeTwoLevelDistance &&
          activity is BallisticScrollActivity) {
        _activeController?.twoLevelComplete();
        return;
      }
    }
    if (RefreshStatus.twoLevelOpening == mode ||
        mode == RefreshStatus.twoLevelClosing) {
      return;
    }
    if (floating) {
      return;
    }
    if (_dragHeldAtCompletion != null) {
      if (identical(activity, _dragHeldAtCompletion) && offset > 0.5) {
        return;
      }
      _dragHeldAtCompletion = null;
    }
    // Set to idle when near resting position and not actively floating
    if (offset.abs() <= 0.5 || (activity is IdleScrollActivity && !floating)) {
      if (mode != RefreshStatus.idle &&
          mode != RefreshStatus.twoLevelOpening &&
          mode != RefreshStatus.twoLeveling &&
          mode != RefreshStatus.twoLevelClosing) {
        mode = RefreshStatus.idle;
      }
    }

    // If FrontStyle overScroll,it shouldn't disable gesture in scrollable
    if (_position!.extentBefore == 0.0 &&
        widget.refreshStyle == RefreshStyle.Front) {
      _position!.context.setIgnorePointer(false);
    }
    // Sometimes different devices return velocity differently, so it's impossible to judge from velocity whether the user
    // has invoked animateTo (0.0) or the user is dragging the view.Sometimes animateTo (0.0) does not return velocity = 0.0
    // velocity < 0.0 may be spring up,>0.0 spring down
    if ((configuration!.enableBallisticRefresh && activity!.velocity < 0.0) ||
        activity is DragScrollActivity ||
        activity is DrivenScrollActivity) {
      if (refresher!.enablePullDown &&
          offset >= configuration!.headerTriggerDistance) {
        if (!configuration!.skipCanRefresh) {
          if (mode != RefreshStatus.canRefresh &&
              configuration!.enableRefreshVibrate) {
            // Haptic at the exact moment user crosses trigger threshold
            // This is the timing iOS native apps use — the most impactful moment
            HapticFeedback.mediumImpact();
          }
          mode = RefreshStatus.canRefresh;
        } else {
          // skipCanRefresh: no canRefresh phase, so this is the single
          // user-initiated trigger moment for haptic feedback.
          if (configuration!.enableRefreshVibrate) {
            HapticFeedback.mediumImpact();
          }
          floating = true;
          update();
          readyToRefresh().then((_) {
            if (!mounted) {
              return;
            }
            mode = RefreshStatus.refreshing;
          });
        }
      } else if (refresher!.enablePullDown) {
        mode = RefreshStatus.idle;
      }
      if (refresher!.enableTwoLevel &&
          offset >= configuration!.twiceTriggerDistance) {
        mode = RefreshStatus.canTwoLevel;
      } else if (refresher!.enableTwoLevel && !refresher!.enablePullDown) {
        mode = RefreshStatus.idle;
      }
    }
    //mostly for spring back
    else if (activity is BallisticScrollActivity) {
      if (RefreshStatus.canRefresh == mode) {
        // refreshing
        floating = true;
        update();
        readyToRefresh().then((_) {
          if (!mounted) {
            return;
          }
          mode = RefreshStatus.refreshing;
        });
      }
      if (mode == RefreshStatus.canTwoLevel) {
        // enter twoLevel
        floating = true;
        update();
        if (!mounted) {
          return;
        }

        mode = RefreshStatus.twoLevelOpening;
      }
    }
  }

  @override
  void _handleModeChange() {
    if (!mounted) {
      return;
    }
    final int token = ++_modeToken;
    update();
    if (mode == RefreshStatus.idle || mode == RefreshStatus.canRefresh) {
      floating = false;

      // While the finger is still dragging, crossing the trigger threshold in
      // either direction (idle <-> canRefresh) must NOT reset indicator visuals.
      // Resetting here zeroes progress / position for one frame before the next
      // offset callback restores it, producing a visible flicker exactly at the
      // trigger moment (and a glitch in any headerOffsetNotifier listeners).
      final bool dragThresholdToggle = activity is DragScrollActivity &&
          (_previousMode == RefreshStatus.idle ||
              _previousMode == RefreshStatus.canRefresh);
      if (!dragThresholdToggle) {
        resetValue();
      }

      if (mode == RefreshStatus.idle) {
        refresherState!.setCanDrag(true);
      }
    }
    if (mode == RefreshStatus.completed || mode == RefreshStatus.failed) {
      _closeAfterCompletion(token);
    } else if (mode == RefreshStatus.refreshing) {
      if (_previousMode == RefreshStatus.completed ||
          _previousMode == RefreshStatus.failed) {
        // Restarted before the header closed: undo its exit animation.
        resetValue();
      }
      if (!floating) {
        floating = true;
        readyToRefresh();
      }
      // No haptic here: the user already felt the trigger at canRefresh, and
      // programmatic requestRefresh() must stay silent.
      if (refresherState != null) {
        refresherState!.dispatchRefreshCallback();
      } else if (refresher?.onRefresh != null) {
        refresher!.onRefresh!();
      }
    } else if (mode == RefreshStatus.twoLevelOpening) {
      floating = true;
      refresherState!.setCanDrag(false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        activity!.resetActivity();
        _position!
            .animateTo(0.0,
                duration: const Duration(milliseconds: 500),
                curve: Curves.linear)
            .whenComplete(() {
          mode = RefreshStatus.twoLeveling;
        });
        if (refresher!.onTwoLevel != null) {
          refresher!.onTwoLevel!(true);
        }
      });
    } else if (mode == RefreshStatus.twoLevelClosing) {
      floating = false;
      refresherState!.setCanDrag(false);
      update();
      if (refresher!.onTwoLevel != null) {
        refresher!.onTwoLevel!(false);
      }
    } else if (mode == RefreshStatus.twoLeveling) {
      refresherState!.setCanDrag(configuration!.enableScrollWhenTwoLevel);
    }
    _previousMode = mode;
    onModeChange(mode);
  }

  void _closeAfterCompletion(int token) {
    endRefresh().then((_) {
      if (!mounted || token != _modeToken) {
        return;
      }
      floating = false;
      _dragHeldAtCompletion =
          activity is DragScrollActivity && _inVisual() ? activity : null;
      refresherState
          ?.setCanDrag(configuration?.enableScrollWhenRefreshCompleted ?? true);
      update();
      /*
          handle two Situation:
          1.when user dragging to refreshing, then user scroll down not to see the indicator,then it will not spring back,
          the _onOffsetChange didn't callback,it will keep failed or success state.
          2. While overscrolled, spring back first; reaching the edge then resets the state. A finger that is
          still dragging keeps control, and its release starts the spring instead.
          */
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || token != _modeToken) {
          return;
        }
        if (!_inVisual()) {
          mode = RefreshStatus.idle;
        } else if (activity is! DragScrollActivity &&
            // Front headers take no layout space, so a running spring is
            // already heading to the right place.
            !(widget.refreshStyle == RefreshStyle.Front &&
                activity is BallisticScrollActivity)) {
          activity!.delegate.goBallistic(0.0);
        }
      });
    });
  }

  @override
  void _onControllerReplaced() {
    super._onControllerReplaced();
    if (floating &&
        (mode == RefreshStatus.completed || mode == RefreshStatus.failed)) {
      // A new refresh may have been waiting on the previous controller; close the
      // finished one instead of staying open for it.
      final int token = ++_modeToken;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && token == _modeToken) {
          _closeAfterCompletion(token);
        }
      });
    }
  }

  // the method can provide a callback to implements some animation
  @override
  Future<void> readyToRefresh() {
    return Future.value();
  }

  // it mean the state will enter success or fail
  @override
  Future<void> endRefresh() {
    return Future.delayed(widget.completeDuration);
  }

  bool needReverseAll() {
    return true;
  }

  @override
  void resetValue() {
    _activeController?.headerOffsetNotifier.value = 0.0;
  }

  String? _resolveHeaderSemanticLabel(BuildContext context) {
    final RefreshString strings =
        RefreshLocalizations.of(context)?.currentLocalization ??
            EnRefreshString();
    switch (mode) {
      case RefreshStatus.canRefresh:
        return strings.canRefreshText;
      case RefreshStatus.refreshing:
        return strings.refreshingText;
      case RefreshStatus.completed:
        return strings.refreshCompleteText;
      case RefreshStatus.failed:
        return strings.refreshFailedText;
      case RefreshStatus.canTwoLevel:
        return strings.canTwoLevelText;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? semanticLabel = _resolveHeaderSemanticLabel(context);
    final bool announceLive = mode == RefreshStatus.refreshing ||
        mode == RefreshStatus.completed ||
        mode == RefreshStatus.failed;

    return SliverRefresh(
        mode: mode,
        paintOffsetY: widget.offset,
        floating: floating,
        scrollPosition: _position,
        refreshIndicatorLayoutExtent: mode == RefreshStatus.twoLeveling ||
                mode == RefreshStatus.twoLevelOpening ||
                mode == RefreshStatus.twoLevelClosing
            ? refresherState!.viewportExtent
            : widget.height,
        refreshStyle: widget.refreshStyle,
        child: Semantics(
          container: semanticLabel != null,
          liveRegion: announceLive,
          label: semanticLabel,
          child: RepaintBoundary(
            child: RotatedBox(
              quarterTurns: needReverseAll() &&
                      Scrollable.of(context).axisDirection == AxisDirection.up
                  ? 2
                  : 0,
              child: buildContent(context, mode),
            ),
          ),
        ));
  }
}

abstract class LoadIndicatorState<T extends LoadIndicator> extends State<T>
    with IndicatorStateMixin<T, LoadStatus>, LoadingProcessor {
  // use to update between one page and above one page
  bool _isHide = false;
  bool _enableLoading = false;

  /// Whether the footer is hidden (and gesture loading disabled) because content
  /// does not fill the viewport and `hideFooterWhenNotFull` is enabled.
  bool get isHidden => _isHide;

  /// Extent of the content before the footer, as of the last layout.
  double get contentExtent => _contentExtent;
  double _contentExtent = 0.0;

  /// Whether the content was larger than the viewport in the last layout.
  bool get isContentFull => _isContentFull;
  bool _isContentFull = true;
  LoadStatus? _lastMode = LoadStatus.idle;

  @override
  double _calculateScrollOffset() {
    final double oversSrollPastEnd =
        math.max(_position!.pixels - _position!.maxScrollExtent, 0.0);
    return oversSrollPastEnd;
  }

  void enterLoading() {
    floating = true;
    update();
    _enableLoading = false;
    readyToLoad().then((_) {
      if (!mounted) {
        return;
      }
      mode = LoadStatus.loading;
    });
  }

  @override
  Future<void> endLoading() {
    return Future.delayed(const Duration(milliseconds: 0));
  }

  void finishLoading() {
    if (!floating) {
      return;
    }
    endLoading().then((_) {
      if (!mounted) {
        return;
      }

      // Only nudge scroll position when actually overscrolled past maxScrollExtent
      // or retracting a temporary ShowWhenLoading footer — NEVER disturb an active
      // in-bounds fling when silent predictive loading completes!
      if (mounted &&
          (_position?.outOfRange == true ||
              widget.loadStyle == LoadStyle.ShowWhenLoading)) {
        _position?.correctBy(0.00001);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // A finger still dragging keeps control; releasing it springs back.
        if (mounted &&
            _position?.outOfRange == true &&
            activity is! DragScrollActivity) {
          activity!.delegate.goBallistic(0);
        }
      });
      setState(() {
        floating = false;
      });
      refresherState?.scheduleViewportFill();
    });
  }

  bool _checkIfCanLoading() {
    if (_position!.maxScrollExtent - _position!.pixels <=
            configuration!.footerTriggerDistance &&
        _position!.extentBefore > 2.0 &&
        _enableLoading) {
      if (!configuration!.enableLoadingWhenFailed &&
          mode == LoadStatus.failed) {
        return false;
      }
      if (!configuration!.enableLoadingWhenNoData &&
          mode == LoadStatus.noMore) {
        return false;
      }
      if (mode != LoadStatus.canLoading &&
          _position!.userScrollDirection == ScrollDirection.forward) {
        return false;
      }
      return true;
    }
    return false;
  }

  void _dispatchLoading() {
    if (refresherState != null) {
      refresherState!.dispatchLoadingCallback();
    } else if (refresher?.onLoading != null) {
      refresher!.onLoading!();
    }
  }

  /// Whether tapping the footer retries a failed load by itself, i.e. no custom
  /// `onClick` was provided to handle it.
  bool get _canRetryOnTap =>
      widget.onClick == null &&
      mode == LoadStatus.failed &&
      (refresherState?.widget.onAsyncLoading != null ||
          refresherState?.widget.onLoading != null);

  /// Runs the custom `onClick`, or retries a failed load when there is none.
  @protected
  void handleFooterTap() {
    if (widget.onClick != null) {
      widget.onClick!();
    } else if (_canRetryOnTap) {
      _activeController?.requestLoading(needMove: false);
    }
  }

  @override
  void _handleModeChange() {
    if (!mounted) {
      return;
    }

    update();
    if (_isHide) {
      // Nothing is visible, so skip scroll adjustments, but still run the load
      // and track its state or the footer would stay stuck once it shows again.
      floating = mode == LoadStatus.loading;
      if (floating) {
        _dispatchLoading();
      }
      _lastMode = mode;
      onModeChange(mode);
      return;
    }
    if (mode == LoadStatus.idle) {
      refresherState?.scheduleViewportFill();
    }
    if (mode == LoadStatus.idle ||
        mode == LoadStatus.failed ||
        mode == LoadStatus.noMore) {
      // #292,#265,#208: Only halt upward scroll at the actual bottom boundary,
      // never kill user fling momentum in the middle of the list after predictive load!
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      if (_position!.activity!.velocity < 0 &&
          _lastMode == LoadStatus.loading &&
          !_position!.outOfRange &&
          _position!.extentAfter <= widget.height &&
          _position is ScrollActivityDelegate) {
        _position!.beginActivity(
            IdleScrollActivity(_position as ScrollActivityDelegate));
      }

      finishLoading();
    }
    if (mode == LoadStatus.loading) {
      if (!floating) {
        enterLoading();
      }
      // No haptic here: loads are frequently triggered silently by ballistic
      // flings or predictive prefetch, and buzzing on every page of an infinite
      // feed is noisy. The deliberate drag-past-threshold haptic is emitted once
      // in _dispatchModeByOffset when entering canLoading.
      _dispatchLoading();
      if (widget.loadStyle == LoadStyle.ShowWhenLoading) {
        floating = true;
      }
    } else {
      if (activity is! DragScrollActivity) {
        _enableLoading = false;
      }
    }
    _lastMode = mode;
    onModeChange(mode);
  }

  @override
  void _dispatchModeByOffset(double offset) {
    if (!mounted || _isHide || LoadStatus.loading == mode || floating) {
      return;
    }
    if (activity is DragScrollActivity) {
      if (_checkIfCanLoading()) {
        if (mode != LoadStatus.canLoading &&
            configuration!.enableLoadMoreVibrate) {
          // Haptic when user scrolls past load trigger threshold
          HapticFeedback.mediumImpact();
        }
        mode = LoadStatus.canLoading;
      } else {
        mode = _lastMode;
      }
    }
    if (activity is BallisticScrollActivity ||
        activity is DrivenScrollActivity) {
      if (configuration!.enableBallisticLoad) {
        if (_checkIfCanLoading()) {
          enterLoading();
        }
      } else if (mode == LoadStatus.canLoading) {
        enterLoading();
      }
    }
  }

  @override
  void _handleOffsetChange() {
    if (!mounted || _isHide) {
      return;
    }
    // Fast in-bounds short-circuit: 0 mode/offset work when far from trailing edge
    final ScrollPosition pos = _position!;
    if (!floating &&
        mode == LoadStatus.idle &&
        pos.pixels <
            pos.maxScrollExtent - configuration!.footerTriggerDistance) {
      final ctrl = _activeController;
      if (ctrl != null && ctrl.footerOffsetNotifier.value != 0.0) {
        ctrl.footerOffsetNotifier.value = 0.0;
      }
      return;
    }
    // Support desktop/web mouse-wheel discrete scroll ticks (PointerScrollEvent),
    // which advance pixels in IdleScrollActivity with reverse userScrollDirection.
    if (pos.userScrollDirection == ScrollDirection.reverse) {
      _enableLoading = true;
    }
    super._handleOffsetChange();
    _activeController?.footerOffsetNotifier.value =
        math.max(0.0, _lastComputedOffset);
    // Reuse _lastComputedOffset from super instead of recomputing
    onOffsetChange(_lastComputedOffset);
  }

  void _listenScrollEnd() {
    if (!_position!.isScrollingNotifier.value) {
      // when user release gesture from screen
      if (_isHide || mode == LoadStatus.loading || mode == LoadStatus.noMore) {
        return;
      }

      if (_checkIfCanLoading()) {
        if (activity is IdleScrollActivity) {
          if ((configuration!.enableBallisticLoad) ||
              ((!configuration!.enableBallisticLoad) &&
                  mode == LoadStatus.canLoading)) {
            enterLoading();
          }
        }
      }
    } else {
      if (activity is DragScrollActivity || activity is DrivenScrollActivity) {
        _enableLoading = true;
      }
    }
  }

  @override
  void _onPositionUpdated(ScrollPosition newPosition) {
    _position?.isScrollingNotifier.removeListener(_listenScrollEnd);
    newPosition.isScrollingNotifier.addListener(_listenScrollEnd);
    super._onPositionUpdated(newPosition);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lastMode = mode;
  }

  @override
  void dispose() {
    _position?.isScrollingNotifier.removeListener(_listenScrollEnd);
    super.dispose();
  }

  String? _resolveFooterSemanticLabel(BuildContext context) {
    final RefreshString strings =
        RefreshLocalizations.of(context)?.currentLocalization ??
            EnRefreshString();
    switch (mode) {
      case LoadStatus.canLoading:
        return strings.canLoadingText;
      case LoadStatus.loading:
        return strings.loadingText;
      case LoadStatus.failed:
        return strings.loadFailedText;
      case LoadStatus.noMore:
        return strings.noMoreText;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? semanticLabel = _resolveFooterSemanticLabel(context);
    final bool isRetryButton =
        mode == LoadStatus.failed && (widget.onClick != null || _canRetryOnTap);
    final bool announceLive =
        mode == LoadStatus.loading || mode == LoadStatus.failed;

    return SliverLoading(
        hideWhenNotFull: configuration!.hideFooterWhenNotFull,
        floating: widget.loadStyle == LoadStyle.ShowAlways
            ? true
            : widget.loadStyle == LoadStyle.HideAlways
                ? false
                : floating,
        shouldFollowContent:
            configuration!.shouldFooterFollowWhenNotFull != null
                ? configuration!.shouldFooterFollowWhenNotFull!(mode)
                : mode == LoadStatus.noMore,
        layoutExtent: widget.height,
        mode: mode,
        onHideChanged: (bool hidden) {
          _isHide = hidden;
        },
        onContentLayout: (double extent, bool isFull) {
          _contentExtent = extent;
          _isContentFull = isFull;
          refresherState?.scheduleViewportFill();
        },
        child: Semantics(
          container: semanticLabel != null,
          button: isRetryButton,
          liveRegion: announceLive,
          label: semanticLabel,
          child: RepaintBoundary(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: handleFooterTap,
              child: buildContent(context, mode),
            ),
          ),
        ));
  }
}

/// mixin in IndicatorState,it will get position and remove when dispose,init mode state
///
/// help to finish the work that the header indicator and footer indicator need to do
mixin IndicatorStateMixin<T extends StatefulWidget, V> on State<T> {
  SmartScroll? refresher;

  RefreshConfiguration? configuration;
  SmartScrollState? refresherState;

  RefreshController? get _activeController =>
      refresherState?.effectiveController ?? refresher?.controller;

  bool _floating = false;
  set floating(bool floating) => _floating = floating;

  bool get floating => _floating;

  set mode(V? mode) {
    if (mode != null) {
      _mode?.value = mode;
    }
  }

  V get mode {
    final V? currentMode = _mode?.value;
    if (currentMode != null) return currentMode;
    if (V == RefreshStatus) return RefreshStatus.idle as V;
    if (V == LoadStatus) return LoadStatus.idle as V;
    throw StateError('Unsupported indicator status type: $V');
  }

  RefreshNotifier<V?>? _mode;

  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  ScrollActivity? get activity => _position!.activity;

  // it doesn't support get the ScrollController as the listener, because it will cause "multiple scrollview use one ScrollController"
  // error,only replace the ScrollPosition to listen the offset
  ScrollPosition? _position;

  // update ui — only rebuilds if mode has actually changed visually
  void update() {
    if (!mounted) {
      return;
    }
    // Layout can end a scroll (Flutter cancels the drag when dragging becomes
    // unavailable). Calling setState there would leave this element dirty forever.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else {
      setState(() {});
    }
  }

  // Cached result from last _calculateScrollOffset() call
  // to avoid duplicate computation in subclass overrides
  double _lastComputedOffset = 0.0;

  void _handleOffsetChange() {
    if (!mounted) {
      return;
    }
    _lastComputedOffset = _calculateScrollOffset();
    if (_lastComputedOffset < 0.0) {
      if (V == RefreshStatus) {
        _activeController?.headerOffsetNotifier.value = 0.0;
      } else if (V == LoadStatus) {
        _activeController?.footerOffsetNotifier.value = 0.0;
      }
      return;
    }
    _dispatchModeByOffset(_lastComputedOffset);
  }

  void disposeListener() {
    _mode?.removeListener(_handleModeChange);
    _position?.removeListener(_handleOffsetChange);
    _position = null;
    _mode = null;
    _cachedRenderObject = null;
  }

  RenderObject? _cachedRenderObject;
  RenderObject? get renderSliver {
    if (_cachedRenderObject?.attached == true) return _cachedRenderObject;
    if (mounted) {
      _cachedRenderObject = context.findRenderObject();
    }
    return _cachedRenderObject;
  }

  void _updateListener() {
    configuration = RefreshConfiguration.of(context);
    refresher = SmartScroll.of(context);
    refresherState = SmartScroll.ofState(context);
    final RefreshController? ctrl = _activeController;
    final RefreshNotifier<V>? newMode = V == RefreshStatus
        ? ctrl?.headerMode as RefreshNotifier<V>?
        : ctrl?.footerMode as RefreshNotifier<V>?;
    final ScrollPosition newPosition = Scrollable.of(context).position;
    if (newMode != _mode) {
      final bool replaced = _mode != null;
      _mode?.removeListener(_handleModeChange);
      _mode = newMode;
      _mode?.addListener(_handleModeChange);
      if (replaced) {
        _onControllerReplaced();
      }
    }
    if (newPosition != _position) {
      _position?.removeListener(_handleOffsetChange);
      _onPositionUpdated(newPosition);
      _position = newPosition;
      _position?.addListener(_handleOffsetChange);
    } else if (ctrl != null && !identical(ctrl.position, newPosition)) {
      ctrl.onPositionUpdated(newPosition);
    }
    // Register this indicator state on the controller for O(1) access
    // instead of O(n) tree traversal via _findIndicator()
    if (V == RefreshStatus && this is RefreshIndicatorState) {
      ctrl?.headerIndicatorState = this as RefreshIndicatorState;
    } else if (V == LoadStatus && this is LoadIndicatorState) {
      ctrl?.footerIndicatorState = this as LoadIndicatorState;
    }
  }

  /// A request still animating on the previous controller will never finish, so
  /// an idle indicator must not stay open for it.
  void _onControllerReplaced() {
    if (mode == RefreshStatus.idle || mode == LoadStatus.idle) {
      floating = false;
    }
  }

  bool _headerModeInitialized = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    // Release any drag locks when this indicator unmounts
    refresherState?.setCanDrag(true);
    // Unregister indicator state from controller to avoid stale references
    final controller = _activeController;
    if (controller != null) {
      if (identical(controller.headerIndicatorState, this)) {
        controller.headerIndicatorState = null;
      }
      if (identical(controller.footerIndicatorState, this)) {
        controller.footerIndicatorState = null;
      }
    }
    //1.3.7: here need to careful after add asSliver builder
    disposeListener();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    _updateListener();
    // Reset header mode on first dependency resolution (moved from initState
    // where ancestor lookup via context is unconventional)
    if (V == RefreshStatus && !_headerModeInitialized) {
      _headerModeInitialized = true;
      _activeController?.headerMode?.setValueWithNoNotify(RefreshStatus.idle);
      refresherState?.setCanDrag(true);
    }
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    // needn't to update _headerMode,because it's state will never change
    // 1.3.7: here need to careful after add asSliver builder
    _updateListener();
    super.didUpdateWidget(oldWidget);
  }

  void _onPositionUpdated(ScrollPosition newPosition) {
    _activeController?.onPositionUpdated(newPosition);
  }

  void _handleModeChange();

  double _calculateScrollOffset();

  void _dispatchModeByOffset(double offset);

  Widget buildContent(BuildContext context, V mode);
}

/// head Indicator exposure interface
mixin RefreshProcessor {
  /// out of edge offset callback
  void onOffsetChange(double offset) {}

  /// mode change callback
  void onModeChange(RefreshStatus? mode) {}

  /// when indicator is ready into refresh,it will call back and waiting for this function finish,then callback onRefresh
  Future<void> readyToRefresh() {
    return Future.value();
  }

  // when indicator is ready to dismiss layout ,it will callback and then spring back after finish
  Future<void> endRefresh() {
    return Future.value();
  }

  // when indicator has been spring back,it  need to reset value
  void resetValue() {}
}

/// footer Indicator exposure interface
mixin LoadingProcessor {
  void onOffsetChange(double offset) {}

  void onModeChange(LoadStatus? mode) {}

  /// when indicator is ready into refresh,it will call back and waiting for this function finish,then callback onRefresh
  Future<void> readyToLoad() {
    return Future.value();
  }

  // when indicator is ready to dismiss layout ,it will callback and then spring back after finish
  Future<void> endLoading() {
    return Future.value();
  }

  // when indicator has been spring back,it  need to reset value
  void resetValue() {}
}
