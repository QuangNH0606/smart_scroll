import 'dart:async';

import 'package:flutter/widgets.dart';

import '../internals/indicator_wrap.dart';
import '../smart_refresher.dart' show SmartScrollState;
import 'enums.dart';
import 'refresh_notifier.dart';

/// A controller that controls header (refresh) and footer (load more) indicator states.
///
/// Provides methods to programmatically trigger refresh/loading, complete operations,
/// handle failures, and manage timeouts.
class RefreshController {
  /// When [initialRefresh] is true, [SmartScroll] calls [requestRefresh] automatically upon mount.
  RefreshController({
    this.initialRefresh = false,
    RefreshStatus? initialRefreshStatus,
    LoadStatus? initialLoadStatus,
  }) : isAutoManaged = false {
    _initNotifiers(initialRefreshStatus, initialLoadStatus);
  }

  /// Internal auto-managed controller used by [SmartScroll.async] when the caller
  /// omits an explicit controller. Lifecycle and disposal are owned by [SmartScrollState].
  RefreshController.internalAutoManaged({
    this.initialRefresh = false,
    RefreshStatus? initialRefreshStatus,
    LoadStatus? initialLoadStatus,
  }) : isAutoManaged = true {
    _initNotifiers(initialRefreshStatus, initialLoadStatus);
  }

  void _initNotifiers(
    RefreshStatus? initialRefreshStatus,
    LoadStatus? initialLoadStatus,
  ) {
    headerMode = RefreshNotifier(initialRefreshStatus ?? RefreshStatus.idle);
    footerMode = RefreshNotifier(initialLoadStatus ?? LoadStatus.idle);
    headerMode!.addListener(_onHeaderModeChanged);
    footerMode!.addListener(_onFooterModeChanged);
  }

  /// Whether this controller's lifecycle is automatically managed by [SmartScrollState].
  final bool isAutoManaged;

  /// Zero-allocation reactive overscroll offset notifier for header drag (pixels >= 0).
  final RefreshNotifier<double> headerOffsetNotifier =
      RefreshNotifier<double>(0.0);

  /// Zero-allocation reactive overscroll offset notifier for footer drag (pixels >= 0).
  final RefreshNotifier<double> footerOffsetNotifier =
      RefreshNotifier<double>(0.0);

  /// Shared hysteresis boolean notifier indicating ultra-fast fling (> 4200 px/s).
  /// Transitions at most twice per fling gesture so [FastScrollShield] needs 0 per-pixel listeners.
  final RefreshNotifier<bool> fastFlingShieldActive =
      RefreshNotifier<bool>(false);

  /// Smoothed instantaneous scroll velocity in pixels/second (updated during scrolling).
  double scrollVelocity = 0.0;

  /// Current dynamically computed predictive prefetch threshold in pixels.
  double activePrefetchThreshold = 0.0;

  SmartScrollState? _refresherState;

  /// Whether this controller has been disposed.
  /// All public operations become safe no-ops after dispose.
  bool _isDisposed = false;
  bool _notifiersDisposed = false;

  /// Safety timeout durations (set by SmartScroll widget)
  Duration? _refreshTimeout;
  Duration? _loadTimeout;
  Timer? _refreshTimer;
  Timer? _loadTimer;

  void _onHeaderModeChanged() {
    if (_isDisposed) return;
    if (headerMode?.value == RefreshStatus.refreshing) {
      _startRefreshTimer();
    } else {
      _cancelRefreshTimer();
      _refresherState?.handleRefreshSettled();
    }
  }

  void _onFooterModeChanged() {
    if (_isDisposed) return;
    if (footerMode?.value == LoadStatus.loading) {
      _startLoadTimer();
    } else {
      _cancelLoadTimer();
    }
  }

  void _startRefreshTimer() {
    _cancelRefreshTimer();
    if (_refreshTimeout == null) return;
    _refreshTimer = Timer(_refreshTimeout!, () {
      if (!_isDisposed && headerMode?.value == RefreshStatus.refreshing) {
        refreshFailed();
      }
    });
  }

  void _startLoadTimer() {
    _cancelLoadTimer();
    if (_loadTimeout == null) return;
    _loadTimer = Timer(_loadTimeout!, () {
      if (!_isDisposed && footerMode?.value == LoadStatus.loading) {
        loadFailed();
      }
    });
  }

  void _cancelRefreshTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
  }

  void _cancelLoadTimer() {
    _loadTimer?.cancel();
    _loadTimer = null;
  }

  void updateTimeouts({
    required Duration? refreshTimeout,
    required Duration? loadTimeout,
  }) {
    final bool refreshChanged = _refreshTimeout != refreshTimeout;
    final bool loadChanged = _loadTimeout != loadTimeout;
    _refreshTimeout = refreshTimeout;
    _loadTimeout = loadTimeout;

    if (refreshChanged && headerMode?.value == RefreshStatus.refreshing) {
      _startRefreshTimer();
    }
    if (loadChanged && footerMode?.value == LoadStatus.loading) {
      _startLoadTimer();
    }
  }

  /// Internal bridge for SmartScroll widget
  void internalUpdateTimeouts({
    required Duration? refreshTimeout,
    required Duration? loadTimeout,
  }) =>
      updateTimeouts(refreshTimeout: refreshTimeout, loadTimeout: loadTimeout);

  /// Header status mode control.
  RefreshNotifier<RefreshStatus>? headerMode;

  /// Footer status mode control.
  RefreshNotifier<LoadStatus>? footerMode;

  /// The scrollable inner's position.
  ScrollPosition? position;

  RefreshStatus? get headerStatus => headerMode?.value;

  LoadStatus? get footerStatus => footerMode?.value;

  bool get isRefresh => headerMode?.value == RefreshStatus.refreshing;

  bool get isTwoLevel =>
      headerMode?.value == RefreshStatus.twoLeveling ||
      headerMode?.value == RefreshStatus.twoLevelOpening ||
      headerMode?.value == RefreshStatus.twoLevelClosing;

  bool get isLoading => footerMode?.value == LoadStatus.loading;

  final bool initialRefresh;

  /// Cached indicator states for O(1) direct access.
  RefreshIndicatorState? headerIndicatorState;
  LoadIndicatorState? footerIndicatorState;

  void bindState(SmartScrollState state) {
    if (_isDisposed) {
      throw StateError(
        'A disposed RefreshController cannot be bound to SmartScroll.',
      );
    }
    if (_refresherState != null &&
        _refresherState != state &&
        _refresherState!.mounted) {
      throw StateError(
        'A RefreshController can only be used with one SmartScroll widget at a time. '
        'Create a separate RefreshController for each SmartScroll (e.g. in TabBarView).',
      );
    }
    _refresherState = state;
  }

  /// Internal backward-compatible binding
  void internalBindState(SmartScrollState state) => bindState(state);

  /// Callback when indicator is built and binds the scroll position.
  void onPositionUpdated(ScrollPosition newPosition) {
    position?.isScrollingNotifier.removeListener(_listenScrollEnd);
    position = newPosition;
    position!.isScrollingNotifier.addListener(_listenScrollEnd);
  }

  void detachPosition() {
    _refresherState = null;
    position?.isScrollingNotifier.removeListener(_listenScrollEnd);
    position = null;
    headerIndicatorState = null;
    footerIndicatorState = null;
    if (_isDisposed) {
      _disposeNotifiers();
    }
  }

  /// Internal backward-compatible detach
  void internalDetachPosition() => detachPosition();

  void _listenScrollEnd() {
    if (position != null && position!.outOfRange) {
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      position?.activity?.applyNewDimensions();
    }
  }

  bool get _reduceMotionEnabled =>
      _refresherState?.mounted == true &&
      (MediaQuery.maybeDisableAnimationsOf(_refresherState!.context) ?? false);

  /// Requests the header to enter the refreshing state with animated scroll into view.
  Future<void>? requestRefresh({
    bool needMove = true,
    bool needCallback = true,
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.easeOutCubic,
  }) {
    if (_isDisposed) return null;
    assert(position != null,
        'Try not to call requestRefresh() before build; please call after the UI is rendered.');
    if (isRefresh) {
      return Future.value();
    }
    if (headerIndicatorState == null ||
        !headerIndicatorState!.mounted ||
        _refresherState == null) {
      return null;
    }
    headerIndicatorState!
      ..cancelPendingCompletion()
      ..floating = true;

    final bool animateMove = needMove && !_reduceMotionEnabled;
    if (animateMove && _refresherState!.mounted) {
      _refresherState!.setCanDrag(false);
    }
    if (animateMove) {
      return Future<void>.delayed(const Duration(milliseconds: 50))
          .then((_) async {
        if (_isDisposed) return;
        await position
            ?.animateTo(position!.minScrollExtent - 0.0001,
                duration: duration, curve: curve)
            .then((_) {
          if (_isDisposed) return;
          if (_refresherState != null && _refresherState!.mounted) {
            _refresherState!.setCanDrag(true);
            if (needCallback) {
              headerMode?.value = RefreshStatus.refreshing;
            } else {
              headerMode?.setValueWithNoNotify(RefreshStatus.refreshing);
              if (headerIndicatorState != null &&
                  headerIndicatorState!.mounted) {
                headerIndicatorState!.update();
              }
            }
          }
        });
      });
    } else {
      return Future<void>.value().then((_) {
        if (_isDisposed) return;
        if (needCallback) {
          headerMode?.value = RefreshStatus.refreshing;
        } else {
          headerMode?.setValueWithNoNotify(RefreshStatus.refreshing);
          if (headerIndicatorState != null && headerIndicatorState!.mounted) {
            headerIndicatorState!.update();
          }
        }
      });
    }
  }

  /// Opens the secondary floor (TwoLevel mode).
  Future<void> requestTwoLevel({
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.easeOutCubic,
  }) {
    if (_isDisposed) return Future.value();
    assert(position != null,
        'Try not to call requestTwoLevel() before build; please call after UI is rendered.');
    headerMode?.value = RefreshStatus.twoLevelOpening;
    return Future<void>.delayed(const Duration(milliseconds: 50))
        .then((_) async {
      if (_isDisposed) return;
      await position?.animateTo(position!.minScrollExtent,
          duration: duration, curve: curve);
    });
  }

  /// Requests the footer to enter the loading state with animated scroll into view.
  Future<void>? requestLoading({
    bool needMove = true,
    bool needCallback = true,
    Duration duration = const Duration(milliseconds: 300),
    Curve curve = Curves.easeOutCubic,
  }) {
    if (_isDisposed) return null;
    assert(position != null,
        'Try not to call requestLoading() before build; please call after UI is rendered.');
    if (isLoading) {
      return Future.value();
    }
    if (footerIndicatorState == null ||
        !footerIndicatorState!.mounted ||
        _refresherState == null) {
      return null;
    }
    footerIndicatorState!.floating = true;
    final bool animateMove = needMove && !_reduceMotionEnabled;
    if (animateMove && _refresherState!.mounted) {
      _refresherState!.setCanDrag(false);
    }
    if (animateMove) {
      return Future<void>.delayed(const Duration(milliseconds: 50))
          .then((_) async {
        if (_isDisposed) return;
        await position
            ?.animateTo(position!.maxScrollExtent,
                duration: duration, curve: curve)
            .then((_) {
          if (_isDisposed) return;
          if (_refresherState != null && _refresherState!.mounted) {
            _refresherState!.setCanDrag(true);
            if (needCallback) {
              footerMode?.value = LoadStatus.loading;
            } else {
              footerMode?.setValueWithNoNotify(LoadStatus.loading);
              if (footerIndicatorState != null &&
                  footerIndicatorState!.mounted) {
                footerIndicatorState!.update();
              }
            }
          }
        });
      });
    } else {
      return Future<void>.value().then((_) {
        if (_isDisposed) return;
        if (needCallback) {
          footerMode?.value = LoadStatus.loading;
        } else {
          footerMode?.setValueWithNoNotify(LoadStatus.loading);
          if (footerIndicatorState != null && footerIndicatorState!.mounted) {
            footerIndicatorState!.update();
          }
        }
      });
    }
  }

  /// Marks refresh as successfully completed.
  void refreshCompleted({bool resetFooterState = false}) {
    if (_isDisposed) return;
    headerMode?.value = RefreshStatus.completed;
    if (resetFooterState) {
      resetNoData();
    }
  }

  /// Completes two-level mode and returns to first floor.
  Future<void>? twoLevelComplete({
    Duration duration = const Duration(milliseconds: 500),
    Curve curve = Curves.easeOutCubic,
  }) {
    if (_isDisposed) return null;
    headerMode?.value = RefreshStatus.twoLevelClosing;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed || position == null) return;
      position!
          .animateTo(0.0, duration: duration, curve: curve)
          .whenComplete(() {
        if (_isDisposed) return;
        headerMode?.value = RefreshStatus.idle;
      });
    });
    return null;
  }

  /// Marks refresh as failed (displays error state on header).
  void refreshFailed() {
    if (_isDisposed) return;
    headerMode?.value = RefreshStatus.failed;
  }

  /// Resets header state to idle immediately.
  void refreshToIdle() {
    if (_isDisposed) return;
    headerMode?.value = RefreshStatus.idle;
  }

  /// Internal: footer status that takes effect after the current frame, so a
  /// controller replaced in that frame can hand it over.
  LoadStatus? get pendingFooterStatus => _pendingFooterStatus;
  LoadStatus? _pendingFooterStatus;

  /// Applies [status] once new content is laid out.
  void _settleFooter(LoadStatus status) {
    _pendingFooterStatus = status;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDisposed) return;
      _pendingFooterStatus = null;
      footerMode?.value = status;
    });
  }

  /// Marks loading as complete and resets footer to idle.
  void loadComplete() {
    if (_isDisposed) return;
    _settleFooter(LoadStatus.idle);
  }

  /// Marks loading as failed (e.g. network error, allows retry on click).
  void loadFailed() {
    if (_isDisposed) return;
    _settleFooter(LoadStatus.failed);
  }

  /// Internal: incremented by [loadNoData] so an async refresh can tell whether
  /// its handler already reported the refreshed list as exhausted.
  int get noDataRevision => _noDataRevision;
  int _noDataRevision = 0;

  /// Marks loading complete with no more data available.
  void loadNoData() {
    if (_isDisposed) return;
    _noDataRevision++;
    _settleFooter(LoadStatus.noMore);
  }

  /// Resets footer from [LoadStatus.noMore] back to [LoadStatus.idle].
  void resetNoData() {
    if (_isDisposed) return;
    if (footerMode?.value == LoadStatus.noMore) {
      footerMode?.value = LoadStatus.idle;
    }
  }

  /// Resets both header and footer back to idle resting states.
  void resetAll() {
    if (_isDisposed) return;
    headerMode?.value = RefreshStatus.idle;
    footerMode?.value = LoadStatus.idle;
  }

  /// Requests disposal of this controller.
  /// Public operations become safe no-ops immediately.
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _cancelRefreshTimer();
    _cancelLoadTimer();
    if (_refresherState == null) {
      _disposeNotifiers();
    }
  }

  void _disposeNotifiers() {
    if (_notifiersDisposed) return;
    _notifiersDisposed = true;
    headerMode?.removeListener(_onHeaderModeChanged);
    footerMode?.removeListener(_onFooterModeChanged);
    headerMode?.dispose();
    footerMode?.dispose();
    headerOffsetNotifier.dispose();
    footerOffsetNotifier.dispose();
    fastFlingShieldActive.dispose();
    headerMode = null;
    footerMode = null;
  }
}
