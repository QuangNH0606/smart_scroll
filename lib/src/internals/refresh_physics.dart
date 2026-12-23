// ignore_for_file: avoid_bool_literals_in_conditional_expressions
// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/gestures.dart' show kMinFlingVelocity;
import 'package:flutter/widgets.dart';
import 'package:smart_scroll/smart_scroll.dart';
import 'package:smart_scroll/src/internals/slivers.dart';

/// A [ScrollPhysics] for configuring refresh and overscroll effects across platforms.
///
/// Features:
/// - iOS UIKit standard non-linear rubber-band friction curve (0.55 elasticity coefficient).
/// - Platform-calibrated fling momentum and velocity thresholds (supporting 120Hz ProMotion).
/// - Clean physics composition without modifying [runtimeType].
/// - Ballistic simulation integration with custom [SpringDescription].
// ignore: MUST_BE_IMMUTABLE
class RefreshPhysics extends ScrollPhysics {
  final double? maxOverScrollExtent, maxUnderScrollExtent;
  final double? topHitBoundary, bottomHitBoundary;
  final SpringDescription? springDescription;
  final double? dragSpeedRatio;
  final bool? enableScrollWhenTwoLevel, enableScrollWhenRefreshCompleted;
  final RefreshController? controller;

  /// `0` makes [applyTo] return an equivalent physics of a different type, which
  /// forces [Scrollable] to adopt changed settings on its live [ScrollPosition].
  final int? updateFlag;

  /// Cached config values to avoid per-frame InheritedWidget lookup.
  /// Populated from RefreshConfiguration in _getScrollPhysics() and
  /// preserved through applyTo().
  final bool enableLoadingWhenNoData;
  final bool hideFooterWhenNotFull;

  const RefreshPhysics({
    super.parent,
    this.updateFlag,
    this.maxUnderScrollExtent,
    this.springDescription,
    this.controller,
    this.dragSpeedRatio,
    this.topHitBoundary,
    this.bottomHitBoundary,
    this.enableScrollWhenRefreshCompleted,
    this.enableScrollWhenTwoLevel,
    this.maxOverScrollExtent,
    this.enableLoadingWhenNoData = false,
    this.hideFooterWhenNotFull = false,
  });

  /// Whether every setting other than [parent], [controller] and [updateFlag]
  /// matches [other].
  bool hasSameSettingsAs(RefreshPhysics other) {
    final SpringDescription? a = springDescription;
    final SpringDescription? b = other.springDescription;
    return a?.mass == b?.mass &&
        a?.stiffness == b?.stiffness &&
        a?.damping == b?.damping &&
        dragSpeedRatio == other.dragSpeedRatio &&
        maxOverScrollExtent == other.maxOverScrollExtent &&
        maxUnderScrollExtent == other.maxUnderScrollExtent &&
        topHitBoundary == other.topHitBoundary &&
        bottomHitBoundary == other.bottomHitBoundary &&
        enableScrollWhenTwoLevel == other.enableScrollWhenTwoLevel &&
        enableScrollWhenRefreshCompleted ==
            other.enableScrollWhenRefreshCompleted &&
        enableLoadingWhenNoData == other.enableLoadingWhenNoData &&
        hideFooterWhenNotFull == other.hideFooterWhenNotFull;
  }

  /// Copies this physics with a different [updateFlag].
  RefreshPhysics withUpdateFlag(int flag) => _copy(parent, flag);

  @override
  RefreshPhysics applyTo(ScrollPhysics? ancestor) =>
      _copy(buildParent(ancestor), updateFlag);

  RefreshPhysics _copy(ScrollPhysics? parent, int? updateFlag) {
    final create =
        updateFlag == 0 ? _AlternateRefreshPhysics.new : RefreshPhysics.new;
    return create(
      parent: parent,
      updateFlag: updateFlag,
      springDescription: springDescription,
      dragSpeedRatio: dragSpeedRatio,
      enableScrollWhenTwoLevel: enableScrollWhenTwoLevel,
      topHitBoundary: topHitBoundary,
      bottomHitBoundary: bottomHitBoundary,
      controller: controller,
      enableScrollWhenRefreshCompleted: enableScrollWhenRefreshCompleted,
      maxUnderScrollExtent: maxUnderScrollExtent,
      maxOverScrollExtent: maxOverScrollExtent,
      enableLoadingWhenNoData: enableLoadingWhenNoData,
      hideFooterWhenNotFull: hideFooterWhenNotFull,
    );
  }

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) {
    if (parent is NeverScrollableScrollPhysics) {
      return false;
    }
    return true;
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (controller?.headerMode == null) {
      return super.applyPhysicsToUserOffset(position, offset);
    }
    final headerModeValue = controller!.headerMode!.value;
    if (headerModeValue == RefreshStatus.twoLeveling) {
      if (offset > 0.0) {
        return parent!.applyPhysicsToUserOffset(position, offset);
      }
    } else {
      if ((offset > 0.0 && controller?.headerIndicatorState == null) ||
          (offset < 0 && controller?.footerIndicatorState == null)) {
        return parent!.applyPhysicsToUserOffset(position, offset);
      }
    }
    if (headerModeValue != RefreshStatus.twoLeveling) {
      return _applyRubberBand(position, offset);
    }
    // The secondary floor treats everything below its top edge as overscroll.
    final double pastStart =
        math.max(0.0, position.minScrollExtent - position.pixels);
    final double pastEnd = math.max(0.0, position.pixels);
    return offset.sign *
        RubberBandMath.applyExactRubberBandDelta(
          extentOutside: math.max(pastStart, pastEnd),
          absDelta: offset.abs(),
          dimension: position.viewportDimension,
          isEasing: (pastStart > 0.0 && offset < 0.0) ||
              (pastEnd > 0.0 && offset > 0.0),
        ) *
        (dragSpeedRatio ?? 1.0);
  }

  /// Splits [offset] at the edges it crosses, so the result only depends on how far
  /// the finger moved and not on how many events reported that movement:
  /// returning from the opposite edge (1:1), moving through content, then
  /// stretching past the edge with resistance.
  double _applyRubberBand(ScrollMetrics position, double offset) {
    if (offset == 0.0) return 0.0;
    final double min = position.minScrollExtent;
    final double max = position.maxScrollExtent;
    final double pixels = position.pixels;
    final bool towardStart = offset > 0.0;
    final double ratio = dragSpeedRatio ?? 1.0;

    final double returning =
        math.max(0.0, towardStart ? pixels - max : min - pixels);
    final double inside = math.max(
        0.0,
        towardStart
            ? math.min(pixels, max) - min
            : max - math.max(pixels, min));
    final double outside =
        math.max(0.0, towardStart ? min - pixels : pixels - max);

    double finger = offset.abs();
    if (returning == 0.0 && finger <= inside) {
      return super.applyPhysicsToUserOffset(position, offset);
    }

    double moved = 0.0;
    if (returning > 0.0) {
      final double used = math.min(finger, returning / ratio);
      moved += used * ratio;
      finger -= used;
    }
    final double through = math.min(finger, inside);
    moved += through;
    finger -= through;

    if (finger > 0.0) {
      // Edges that cannot stretch (e.g. Android's trailing edge) report the whole
      // drag as overscroll, which drives the platform glow / stretch effect.
      final bool canStretch = outside > 0.0 ||
          applyBoundaryConditions(
                  position, towardStart ? min - 1.0 : max + 1.0) ==
              0.0;
      moved += canStretch
          ? ratio *
              RubberBandMath.applyExactRubberBandDelta(
                extentOutside: outside,
                absDelta: finger,
                dimension: position.viewportDimension,
              )
          : finger;
    }
    return offset.sign * moved;
  }

  /// Calculates the friction factor for overscroll.
  /// Deprecated: Use [RubberBandMath.frictionFactor] instead.
  @Deprecated('Use RubberBandMath.frictionFactor directly')
  double frictionFactor(double overScrollFraction) {
    final double val = (1.0 - overScrollFraction).clamp(0.0, 1.0);
    return 0.55 * val * val;
  }

  // ─── Fling and momentum behavior ──────────────────────────────────────

  /// iOS momentum stacking: repeated quick flings accumulate speed.
  /// Uses empirical Apple UIScrollView momentum formula via [RubberBandMath].
  @override
  double carriedMomentum(double existingVelocity) {
    return RubberBandMath.computeCarriedMomentum(existingVelocity);
  }

  /// Minimum velocity required to trigger a fling animation.
  /// iOS requires a higher threshold (2x) for more deliberate fling gestures.
  @override
  double get minFlingVelocity {
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return kMinFlingVelocity * 2.0;
      default:
        return kMinFlingVelocity;
    }
  }

  /// Filters out unintentional scroll from natural finger-lift motion.
  /// 3.5 pixels is the calibrated threshold from BouncingScrollPhysics.
  @override
  double get dragStartDistanceMotionThreshold => 3.5;

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    if (controller?.headerMode == null) {
      return 0.0;
    }
    final ScrollPosition? scrollPosition =
        position is ScrollPosition ? position : null;
    final headerModeValue = controller!.headerMode!.value;
    final bool notFull = position.minScrollExtent == position.maxScrollExtent;

    final bool enablePullDown = controller?.headerIndicatorState != null;
    final bool enablePullUp = controller?.footerIndicatorState != null;

    if (headerModeValue == RefreshStatus.twoLeveling) {
      if (position.pixels - value > 0.0) {
        return parent!.applyBoundaryConditions(position, value);
      }
    } else {
      if ((position.pixels - value > 0.0 && !enablePullDown) ||
          (position.pixels - value < 0 && !enablePullUp)) {
        return parent!.applyBoundaryConditions(position, value);
      }
    }
    double topExtra = 0.0;
    double bottomExtra = 0.0;

    if (enablePullDown) {
      final RenderSliverRefresh? sliverHeader =
          controller?.headerIndicatorState?.mounted == true
              ? controller!.headerIndicatorState!.renderSliver
                  as RenderSliverRefresh?
              : null;
      if (sliverHeader != null) {
        topExtra = sliverHeader.hasLayoutExtent
            ? 0.0
            : sliverHeader.refreshIndicatorLayoutExtent;
      }
    }

    if (enablePullUp) {
      final RenderSliverLoading? sliverFooter =
          controller?.footerIndicatorState?.mounted == true
              ? controller!.footerIndicatorState!.renderSliver
                  as RenderSliverLoading?
              : null;
      if (sliverFooter != null) {
        bottomExtra =
            (!notFull && (sliverFooter.geometry?.scrollExtent ?? 0.0) != 0.0) ||
                    (notFull &&
                        controller!.footerStatus == LoadStatus.noMore &&
                        !enableLoadingWhenNoData) ||
                    (notFull && hideFooterWhenNotFull)
                ? 0.0
                : sliverFooter.layoutExtent!;
      }
    }

    final double topBoundary =
        position.minScrollExtent - (maxOverScrollExtent ?? 0.0) - topExtra;
    final double bottomBoundary =
        position.maxScrollExtent + (maxUnderScrollExtent ?? 0.0) + bottomExtra;

    if (scrollPosition != null &&
        scrollPosition.activity is BallisticScrollActivity) {
      if (topHitBoundary != null && topHitBoundary != double.infinity) {
        final double boundary = position.minScrollExtent - topHitBoundary!;
        if (value < boundary && boundary <= position.pixels) {
          return value - boundary;
        }
      }
      if (bottomHitBoundary != null && bottomHitBoundary != double.infinity) {
        if (position.pixels < bottomHitBoundary! + position.maxScrollExtent &&
            bottomHitBoundary! + position.maxScrollExtent < value) {
          return value - bottomHitBoundary! - position.maxScrollExtent;
        }
      }
    }
    if (maxOverScrollExtent != null &&
        maxOverScrollExtent != double.infinity &&
        value < topBoundary &&
        topBoundary < position.pixels) {
      return value - topBoundary;
    }
    if (maxUnderScrollExtent != null &&
        maxUnderScrollExtent != double.infinity &&
        position.pixels < bottomBoundary &&
        bottomBoundary < value) {
      return value - bottomBoundary;
    }

    if (scrollPosition != null &&
        scrollPosition.activity is DragScrollActivity) {
      if (maxOverScrollExtent != null &&
          maxOverScrollExtent != double.infinity &&
          value < position.pixels &&
          position.pixels <= topBoundary) {
        return value - position.pixels;
      }
      if (maxUnderScrollExtent != null &&
          maxUnderScrollExtent != double.infinity &&
          bottomBoundary <= position.pixels &&
          position.pixels < value) {
        return value - position.pixels;
      }
    }
    return 0.0;
  }

  @override
  Simulation? createBallisticSimulation(
      ScrollMetrics position, double velocity) {
    if (controller?.headerMode == null) {
      return super.createBallisticSimulation(position, velocity);
    }
    final bool enablePullDown = controller?.headerIndicatorState != null;
    final bool enablePullUp = controller?.footerIndicatorState != null;

    final headerModeValue = controller!.headerMode!.value;
    if (headerModeValue == RefreshStatus.twoLeveling) {
      if (velocity < 0.0) {
        return parent!.createBallisticSimulation(position, velocity);
      }
    } else if (!position.outOfRange) {
      if ((velocity < 0.0 && !enablePullDown) ||
          (velocity > 0 && !enablePullUp)) {
        return parent!.createBallisticSimulation(position, velocity);
      }
    }
    if ((position.pixels > 0 && headerModeValue == RefreshStatus.twoLeveling) ||
        position.outOfRange) {
      // Front-style headers (Android PlatformHeader / MaterialClassicHeader)
      // pin content while overscrolled, so the ONLY visible motion of the list
      // is the spring overshooting past the leading edge into content after
      // release (~2px wobble with the default underdamped spring). Settle
      // exactly at the edge instead; the configured spring is kept intact.
      final bool frontStyleLeadingReturn =
          headerModeValue != RefreshStatus.twoLeveling &&
              position.pixels < position.minScrollExtent &&
              controller?.headerIndicatorState?.widget.refreshStyle ==
                  RefreshStyle.Front;
      if (frontStyleLeadingReturn) {
        return LeadingEdgeSettlingSimulation(
          spring: springDescription ?? spring,
          position: position.pixels,
          velocity: velocity,
          leadingExtent: position.minScrollExtent,
          trailingExtent: position.maxScrollExtent,
          // ignore: deprecated_member_use
          tolerance: tolerance,
        );
      }
      return BouncingScrollSimulation(
        spring: springDescription ?? spring,
        position: position.pixels,
        velocity: velocity,
        leadingExtent: position.minScrollExtent,
        trailingExtent: headerModeValue == RefreshStatus.twoLeveling
            ? 0.0
            : position.maxScrollExtent,
        // ignore: deprecated_member_use
        tolerance: tolerance,
      );
    }
    return super.createBallisticSimulation(position, velocity);
  }
}

/// Behaves exactly like [RefreshPhysics]; see [RefreshPhysics.updateFlag].
class _AlternateRefreshPhysics extends RefreshPhysics {
  const _AlternateRefreshPhysics({
    super.parent,
    super.updateFlag,
    super.maxUnderScrollExtent,
    super.springDescription,
    super.controller,
    super.dragSpeedRatio,
    super.topHitBoundary,
    super.bottomHitBoundary,
    super.enableScrollWhenRefreshCompleted,
    super.enableScrollWhenTwoLevel,
    super.maxOverScrollExtent,
    super.enableLoadingWhenNoData,
    super.hideFooterWhenNotFull,
  });
}

/// A [BouncingScrollSimulation] that springs back from leading overscroll but
/// never overshoots past the leading edge into content.
///
/// The configured [spring] is preserved; motion simply comes to rest exactly at
/// [leadingExtent] the moment the spring first reaches it.
class LeadingEdgeSettlingSimulation extends BouncingScrollSimulation {
  LeadingEdgeSettlingSimulation({
    required super.spring,
    required super.position,
    required super.velocity,
    required super.leadingExtent,
    required super.trailingExtent,
    super.tolerance,
  });

  @override
  double x(double time) => math.min(super.x(time), leadingExtent);

  @override
  double dx(double time) =>
      super.x(time) >= leadingExtent ? 0.0 : super.dx(time);

  @override
  bool isDone(double time) =>
      super.x(time) >= leadingExtent - tolerance.distance || super.isDone(time);
}
