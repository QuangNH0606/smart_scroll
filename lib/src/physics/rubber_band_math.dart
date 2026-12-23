import 'dart:math' as math;

/// Math utilities for Apple-standard rubber-banding and inertia calculations.
///
/// Implements the non-linear hyperbolic rubber-band formula calibrated against
/// native iOS `UIScrollView` and Android Stretch overscroll physics.
class RubberBandMath {
  const RubberBandMath._();

  /// Standard Apple rubber-band coefficient (dimensionless).
  /// Calibrated from iOS UIKit UIScrollView.
  static const double kDefaultRubberBandCoefficient = 0.55;

  /// Calculates the perceived overscroll offset from a raw unconstrained offset.
  ///
  /// Formula:
  /// ```
  /// f(x) = (x * dimension * c) / (dimension + c * x)
  /// ```
  /// where:
  /// - `rawOffset`: The cumulative user drag distance outside boundaries.
  /// - `dimension`: Viewport extent (width or height).
  /// - `c`: Rubber-band elasticity coefficient (default: 0.55).
  static double computeRubberBandOffset({
    required double rawOffset,
    required double dimension,
    double coefficient = kDefaultRubberBandCoefficient,
  }) {
    if (dimension <= 0 || rawOffset <= 0) return 0.0;
    return (rawOffset * dimension * coefficient) /
        (dimension + coefficient * rawOffset);
  }

  /// Exact analytical inverse of [computeRubberBandOffset]:
  /// recovers the raw unconstrained drag distance `x` from a perceived
  /// overscroll offset `y`:
  /// ```
  /// f⁻¹(y) = (dimension * y) / (c * (dimension - y))
  /// ```
  static double computeInverseRubberBandOffset({
    required double overscrollOffset,
    required double dimension,
    double coefficient = kDefaultRubberBandCoefficient,
  }) {
    if (dimension <= 0 || overscrollOffset <= 0 || coefficient <= 0) {
      return 0.0;
    }
    // Clamp slightly below dimension to avoid asymptote division by zero.
    final double clampedY = math.min(overscrollOffset, dimension * 0.999999);
    return (dimension * clampedY) / (coefficient * (dimension - clampedY));
  }

  /// Framerate-independent analytical rubber-band step.
  ///
  /// Guarantees that dragging a total finger distance `ΔX` produces the exact
  /// same final pixel offset whether delivered in 1 frame (60Hz spike) or
  /// 10 micro-frames (120Hz/240Hz ProMotion), with zero discontinuity near 0:
  /// - When pulling **further** into overscroll (`!isEasing`):
  ///   `Δy = f(f⁻¹(extentOutside) + absDelta) - extentOutside`
  /// - When returning **toward** the in-bounds range (`isEasing`):
  ///   provides responsive 1:1 release up to the boundary and seamlessly hands
  ///   remaining delta back to normal in-bounds scrolling.
  static double applyExactRubberBandDelta({
    required double extentOutside,
    required double absDelta,
    required double dimension,
    double coefficient = kDefaultRubberBandCoefficient,
    bool isEasing = false,
  }) {
    if (absDelta <= 0.0) return 0.0;
    if (isEasing || dimension <= 0.0) {
      return absDelta;
    }
    final double currentRaw = computeInverseRubberBandOffset(
      overscrollOffset: extentOutside,
      dimension: dimension,
      coefficient: coefficient,
    );
    final double nextOverscroll = computeRubberBandOffset(
      rawOffset: currentRaw + absDelta,
      dimension: dimension,
      coefficient: coefficient,
    );
    return math.max(0.0, nextOverscroll - extentOutside);
  }

  /// Calculates the instantaneous friction factor for a given overscroll distance.
  ///
  /// This represents the derivative df/dx of the rubber-band function:
  /// ```
  /// df/dx = c / (1 + (c * x) / d)^2
  /// ```
  ///
  /// Note: when expressed in terms of perceived overscroll `y = f(x)`,
  /// `1 / (1 + c*x/d) = 1 - y/d`, so `df/dx = c * (1 - y/d)^2`.
  static double frictionFactor({
    required double overscrollPast,
    required double dimension,
    double coefficient = kDefaultRubberBandCoefficient,
    bool isEasing = false,
  }) {
    // When returning toward boundary (easing), provide immediate responsiveness
    if (isEasing) return 1.0;

    if (dimension <= 0) return coefficient;
    final double remainingRatio =
        (1.0 - (overscrollPast.abs() / dimension)).clamp(0.0, 1.0);
    return coefficient * remainingRatio * remainingRatio;
  }

  /// Applies incremental friction over a delta offset.
  ///
  /// When [isEasing] is false (pulling further out of bounds), applies
  /// continuous damping `absDelta * gamma` without jumping to 1:1 ratio.
  /// When [isEasing] is true (returning toward bounds), hands off cleanly across
  /// the 0.0 boundary.
  static double applyFriction({
    required double extentOutside,
    required double absDelta,
    required double gamma,
    bool isEasing = false,
  }) {
    if (absDelta <= 0) return 0.0;
    if (!isEasing) {
      return absDelta * gamma;
    }
    if (extentOutside <= 0 || gamma <= 0) return absDelta;

    final double deltaToLimit = extentOutside / gamma;
    if (absDelta < deltaToLimit) {
      return absDelta * gamma;
    }
    return extentOutside + (absDelta - deltaToLimit);
  }

  /// Momentum stacking formula matching native iOS 120Hz ProMotion feel:
  /// `velocity_carry = sign * min(0.000816 * |v|^1.967, 40000)`
  static double computeCarriedMomentum(double existingVelocity) {
    if (existingVelocity == 0.0) return 0.0;
    final double magnitude = math.min(
      0.000816 * math.pow(existingVelocity.abs(), 1.967).toDouble(),
      40000.0,
    );
    return existingVelocity.sign * magnitude;
  }
}
