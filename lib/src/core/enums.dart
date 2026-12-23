// ignore_for_file: constant_identifier_names

import 'package:flutter/widgets.dart';

import '../internals/refresh_physics.dart';

/// Callback when TwoLevel state transitions between opened and closed.
typedef OnTwoLevel = void Function(bool isOpen);

/// Decides whether the footer should follow content when viewport is not full.
typedef ShouldFollowContent = bool Function(LoadStatus? status);

/// Global default indicator builder.
typedef IndicatorBuilder = Widget Function();

/// A builder for attaching refresh function with the physics.
typedef RefresherBuilder = Widget Function(
    BuildContext context, RefreshPhysics physics);

/// Status of the pull-to-refresh header indicator.
enum RefreshStatus {
  /// Default resting state, ready to be pulled down.
  idle,

  /// Pulled far enough to trigger onRefresh when released.
  canRefresh,

  /// Currently executing the refresh callback.
  refreshing,

  /// Refresh operation successfully completed.
  completed,

  /// Refresh operation failed (e.g. network error, timeout).
  failed,

  /// Pulled far enough to trigger the two-level secondary floor.
  canTwoLevel,

  /// Transitioning into the two-level mode.
  twoLevelOpening,

  /// Two-level floor is open and interactive.
  twoLeveling,

  /// Two-level floor is retracting back to first floor.
  twoLevelClosing,
}

/// Status of the infinite scroll load-more footer indicator.
enum LoadStatus {
  /// Default resting state, ready to trigger loading.
  idle,

  /// Pulled far enough to trigger load-more when released.
  canLoading,

  /// Currently loading more items.
  loading,

  /// No more data to load (end of list reached).
  noMore,

  /// Load more failed, can be retried via tap or pull.
  failed,
}

/// Header indicator display and motion style.
enum RefreshStyle {
  /// Indicator box always follows content movement.
  Follow,

  /// Follows content until resting height, then remains static while content continues.
  UnFollow,

  /// Indicator reveals from behind the content via zoom/scale.
  Behind,

  /// Floats above the content like Material RefreshIndicator.
  Front,
}

/// Footer indicator layout and visibility style.
enum LoadStyle {
  /// Footer always occupies layout extent regardless of state.
  ShowAlways,

  /// Footer never occupies layout extent.
  HideAlways,

  /// Footer only occupies layout extent while in loading state.
  ShowWhenLoading,
}
