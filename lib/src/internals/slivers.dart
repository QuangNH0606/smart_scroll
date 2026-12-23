// ignore_for_file: constant_identifier_names, always_declare_return_types

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../smart_refresher.dart';

///  Render header sliver widget
class SliverRefresh extends SingleChildRenderObjectWidget {
  const SliverRefresh({
    super.key,
    this.mode,
    this.paintOffsetY,
    this.refreshIndicatorLayoutExtent = 0.0,
    this.floating = false,
    super.child,
    this.refreshStyle,
    this.scrollPosition,
  }) : assert(refreshIndicatorLayoutExtent >= 0.0);

  final RefreshStatus? mode;

  /// The amount of space the indicator should occupy in the sliver in a
  /// resting state when in the refreshing mode.
  final double refreshIndicatorLayoutExtent;

  /// _RenderSliverRefresh will paint the child in the available
  /// space either way but this instructs the _RenderSliverRefresh
  /// on whether to also occupy any layoutExtent space or not.
  final bool floating;

  /// header indicator display style
  final RefreshStyle? refreshStyle;

  /// headerOffset	Head indicator layout deviation coordinates, mostly for FrontStyle
  final double? paintOffsetY;

  /// Direct ScrollPosition reference to avoid O(D) Element tree walk in performLayout.
  final ScrollPosition? scrollPosition;

  @override
  RenderSliverRefresh createRenderObject(BuildContext context) {
    return RenderSliverRefresh(
      refreshIndicatorExtent: refreshIndicatorLayoutExtent,
      hasLayoutExtent: floating,
      paintOffsetY: paintOffsetY,
      refreshStyle: refreshStyle,
      scrollPosition: scrollPosition,
    )..context = context;
  }

  @override
  void updateRenderObject(
      BuildContext context, covariant RenderSliverRefresh renderObject) {
    final RefreshStatus? previousMode = renderObject.currentMode;
    final bool modeTransitionNeedsDimensionSync = previousMode != mode &&
        (mode == RefreshStatus.twoLevelOpening ||
            mode == RefreshStatus.twoLeveling ||
            mode == RefreshStatus.idle);
    renderObject
      ..refreshIndicatorLayoutExtent = refreshIndicatorLayoutExtent
      ..hasLayoutExtent = floating
      ..context = context
      ..scrollPosition = scrollPosition
      ..currentMode = mode
      ..refreshStyle = refreshStyle
      ..paintOffsetY = paintOffsetY;
    if (modeTransitionNeedsDimensionSync) {
      renderObject.updateFlag = true;
    }
  }
}

class RenderSliverRefresh extends RenderSliverSingleBoxAdapter {
  RenderSliverRefresh({
    required double refreshIndicatorExtent,
    required bool hasLayoutExtent,
    RenderBox? child,
    this.paintOffsetY,
    this.refreshStyle,
    this.scrollPosition,
  })  : assert(refreshIndicatorExtent >= 0.0),
        _refreshIndicatorExtent = refreshIndicatorExtent,
        _hasLayoutExtent = hasLayoutExtent {
    this.child = child;
  }

  RefreshStyle? refreshStyle;
  BuildContext? context;
  ScrollPosition? scrollPosition;
  RefreshStatus? currentMode;

  // The amount of layout space the indicator should occupy in the sliver in a
  // resting state when in the refreshing mode.
  double get refreshIndicatorLayoutExtent => _refreshIndicatorExtent;
  double _refreshIndicatorExtent;
  double? paintOffsetY;
  // need to trigger shouldAceppty user offset ,else it will not limit scroll when enter twolevel or exit
  // also it will crash if you call applyNewDimession when the state change
  // I don't know why flutter limit it, no choice
  bool _updateFlag = false;

  set refreshIndicatorLayoutExtent(double value) {
    assert(value >= 0.0);
    if (value == _refreshIndicatorExtent) {
      return;
    }
    _refreshIndicatorExtent = value;
    markNeedsLayout();
  }

  // The child box will be laid out and painted in the available space either
  // way but this determines whether to also occupy any
  // [SliverGeometry.layoutExtent] space or not.
  bool get hasLayoutExtent => _hasLayoutExtent;
  bool _hasLayoutExtent;

  set hasLayoutExtent(bool value) {
    if (value == _hasLayoutExtent) {
      return;
    }
    if (!value) {
      _updateFlag = true;
    }
    _hasLayoutExtent = value;
    markNeedsLayout();
  }

  // This keeps track of the previously applied scroll offsets to the scrollable
  // so that when [refreshIndicatorLayoutExtent] or [hasLayoutExtent] changes,
  // the appropriate delta can be applied to keep everything in the same place
  // visually.
  double layoutExtentOffsetCompensation = 0.0;

  /// Scroll offset at which the content after this header touches the leading edge
  /// of the viewport. Below zero if a `center` sliver follows further down.
  double get leadingEdge => _leadingEdge;
  double _leadingEdge = 0.0;

  /// Whether this header lies before the `center` of the viewport, where slivers
  /// are laid out away from it. It then extends the scroll range backwards, so
  /// opening it moves nothing and needs no scroll offset correction.
  bool get growsBackward => _growsBackward;
  bool _growsBackward = false;

  @override
  double get centerOffsetAdjustment {
    if (refreshStyle == RefreshStyle.Front) {
      final RenderViewportBase renderViewport =
          parent as RenderViewportBase<ContainerParentDataMixin<RenderSliver>>;
      return math.max(0.0, -renderViewport.offset.pixels);
    }
    return 0.0;
  }

  @override
  void layout(Constraints constraints, {bool parentUsesSize = false}) {
    if (refreshStyle == RefreshStyle.Front) {
      final RenderViewportBase renderViewport =
          parent as RenderViewportBase<ContainerParentDataMixin<RenderSliver>>;
      super.layout(
          (constraints as SliverConstraints)
              .copyWith(overlap: math.min(0.0, renderViewport.offset.pixels)),
          parentUsesSize: true);
    } else {
      super.layout(constraints, parentUsesSize: parentUsesSize);
    }
  }

  set updateFlag(bool u) {
    if (_updateFlag == u) {
      return;
    }
    _updateFlag = u;
    if (u) {
      markNeedsLayout();
    }
  }

  @override
  void debugAssertDoesMeetConstraints() {
    assert(geometry!.debugAssertIsValid(informationCollector: () sync* {
      yield describeForError(
          'The RenderSliver that returned the offending geometry was');
    }));
    assert(() {
      if (geometry!.paintExtent > constraints.remainingPaintExtent) {
        throw FlutterError.fromParts(<DiagnosticsNode>[
          ErrorSummary(
              'SliverGeometry has a paintOffset that exceeds the remainingPaintExtent from the constraints.'),
          describeForError(
              'The render object whose geometry violates the constraints is the following'),
          ErrorDescription(
            'The paintExtent must cause the child sliver to paint within the viewport, and so '
            'cannot exceed the remainingPaintExtent.',
          ),
        ]);
      }
      return true;
    }());
  }

  @override
  void performLayout() {
    if (_updateFlag) {
      // Defers physics recalculation to post-frame callback using cached ScrollPosition
      // (avoiding O(D) Scrollable.of(context) Element tree traversal during performLayout).
      final ScrollPosition? position = scrollPosition ??
          (context != null ? Scrollable.maybeOf(context!)?.position : null);
      if (position != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (position.hasPixels) {
            // ignore: INVALID_USE_OF_PROTECTED_MEMBER, INVALID_USE_OF_VISIBLE_FOR_TESTING_MEMBER
            position.activity?.applyNewDimensions();
          }
        });
      }
      _updateFlag = false;
    }
    // The new layout extent this sliver should now have.
    final double layoutExtent =
        (_hasLayoutExtent ? 1.0 : 0.0) * _refreshIndicatorExtent;
    _growsBackward = constraints.growthDirection == GrowthDirection.reverse;
    if (_growsBackward) {
      layoutExtentOffsetCompensation = layoutExtent;
      _layoutBackward(layoutExtent);
      return;
    }
    _leadingEdge = 0.0;
    // If the new layoutExtent instructive changed, the SliverGeometry's
    // layoutExtent will take that value (on the next performLayout run). Shift
    // the scroll offset first so it doesn't make the scroll position suddenly jump.
    if (refreshStyle != RefreshStyle.Front) {
      if (layoutExtent != layoutExtentOffsetCompensation) {
        geometry = SliverGeometry(
          scrollOffsetCorrection: layoutExtent - layoutExtentOffsetCompensation,
        );

        layoutExtentOffsetCompensation = layoutExtent;
        return;
      }
    }
    final bool active = constraints.overlap < 0.0 || layoutExtent > 0.0;
    final double overscrolledExtent =
        -(parent as RenderViewportBase).offset.pixels;
    if (refreshStyle == RefreshStyle.Behind) {
      child!.layout(
        constraints.asBoxConstraints(
            maxExtent: math.max(0, overscrolledExtent + layoutExtent)),
        parentUsesSize: true,
      );
    } else {
      child!.layout(
        constraints.asBoxConstraints(),
        parentUsesSize: true,
      );
    }
    final double boxExtent = (constraints.axisDirection == AxisDirection.up ||
            constraints.axisDirection == AxisDirection.down)
        ? child!.size.height
        : child!.size.width;

    if (active) {
      final double needPaintExtent = math.min(
          math.max(
            math.max(
                    (constraints.axisDirection == AxisDirection.up ||
                            constraints.axisDirection == AxisDirection.down)
                        ? child!.size.height
                        : child!.size.width,
                    layoutExtent) -
                constraints.scrollOffset,
            0.0,
          ),
          constraints.remainingPaintExtent);
      switch (refreshStyle) {
        case RefreshStyle.Follow:
          geometry = SliverGeometry(
            scrollExtent: layoutExtent,
            paintOrigin: -boxExtent - constraints.scrollOffset + layoutExtent,
            paintExtent: needPaintExtent,
            hitTestExtent: needPaintExtent,
            hasVisualOverflow: overscrolledExtent < boxExtent,
            maxPaintExtent: needPaintExtent,
            layoutExtent: math.min(needPaintExtent,
                math.max(layoutExtent - constraints.scrollOffset, 0.0)),
          );

          break;
        case RefreshStyle.Behind:
          geometry = SliverGeometry(
            scrollExtent: layoutExtent,
            paintOrigin: -overscrolledExtent - constraints.scrollOffset,
            paintExtent: needPaintExtent,
            maxPaintExtent: needPaintExtent,
            hasVisualOverflow: true,
            layoutExtent:
                math.max(layoutExtent - constraints.scrollOffset, 0.0),
          );
          break;
        case RefreshStyle.UnFollow:
          geometry = SliverGeometry(
            scrollExtent: layoutExtent,
            paintOrigin: math.min(
                -overscrolledExtent - constraints.scrollOffset,
                -boxExtent - constraints.scrollOffset + layoutExtent),
            paintExtent: needPaintExtent,
            hasVisualOverflow: overscrolledExtent < boxExtent,
            maxPaintExtent: needPaintExtent,
            layoutExtent: math.min(needPaintExtent,
                math.max(layoutExtent - constraints.scrollOffset, 0.0)),
          );

          break;
        case RefreshStyle.Front:
          geometry = SliverGeometry(
            paintOrigin: constraints.axisDirection == AxisDirection.up ||
                    constraints.crossAxisDirection == AxisDirection.left
                ? boxExtent
                : 0.0,
            visible: true,
            hasVisualOverflow: true,
          );
          break;
        case null:
          break;
      }
      setChildParentData(child!, constraints, geometry!);
    } else {
      geometry = SliverGeometry.zero;
    }
  }

  void _layoutBackward(double layoutExtent) {
    final RenderViewportBase viewport = parent as RenderViewportBase;
    final double anchor = viewport is RenderViewport ? viewport.anchor : 0.0;
    _leadingEdge = math.min(
        0.0,
        constraints.viewportMainAxisExtent * anchor -
            constraints.precedingScrollExtent);
    // Free space before the content, including the layout extent.
    final double gap = _leadingEdge - viewport.offset.pixels;
    child!.layout(
      refreshStyle == RefreshStyle.Behind
          ? constraints.asBoxConstraints(maxExtent: math.max(0.0, gap))
          : constraints.asBoxConstraints(),
      parentUsesSize: true,
    );
    if (gap <= 0.0 && layoutExtent <= 0.0) {
      geometry = SliverGeometry.zero;
      return;
    }
    if (refreshStyle == RefreshStyle.Front) {
      geometry = const SliverGeometry(visible: true, hasVisualOverflow: true);
      return;
    }
    final double boxExtent = _childExtent;
    final double paintExtent = math.min(
        math.max(
            math.max(boxExtent, layoutExtent) - constraints.scrollOffset, 0.0),
        constraints.remainingPaintExtent);
    geometry = SliverGeometry(
      scrollExtent: layoutExtent,
      // Follow stays attached to the content, the others to the viewport.
      paintOrigin: refreshStyle == RefreshStyle.Follow
          ? 0.0
          : math.max(0.0, gap - boxExtent),
      paintExtent: paintExtent,
      maxPaintExtent: math.max(paintExtent, boxExtent),
      hitTestExtent: paintExtent,
      hasVisualOverflow: true,
      layoutExtent: math.min(
          paintExtent, math.max(layoutExtent - constraints.scrollOffset, 0.0)),
    );
  }

  double get _childExtent => constraints.axis == Axis.vertical
      ? child!.size.height
      : child!.size.width;

  /// Distance of the child from the paint origin of this sliver, if it
  /// [growsBackward].
  double get _backwardChildOffset {
    if (refreshStyle == RefreshStyle.Front) {
      // Floats at the leading edge of the viewport, wherever the content is.
      final Offset origin =
          (parentData! as SliverPhysicalParentData).paintOffset;
      final bool startsAtEnd =
          axisDirectionIsReversed(constraints.axisDirection);
      return (startsAtEnd
              ? constraints.viewportMainAxisExtent - _childExtent
              : 0.0) -
          (constraints.axis == Axis.vertical ? origin.dy : origin.dx);
    }
    // The child touches the content, so what does not fit sticks out away from it.
    return axisDirectionIsReversed(applyGrowthDirectionToAxisDirection(
            constraints.axisDirection, constraints.growthDirection))
        ? geometry!.paintExtent - _childExtent
        : 0.0;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    double delta = paintOffsetY ?? 0.0;
    if (_growsBackward) {
      delta += _backwardChildOffset;
    }
    // Automatically shift Front-style indicators (e.g. Android PlatformHeader /
    // MaterialClassicHeader) below NestedScrollView's pinned SliverOverlapInjector
    // so the floating spinner is never trapped behind an outer SliverAppBar/TabBar.
    if (refreshStyle == RefreshStyle.Front && parent is RenderViewport) {
      final RenderSliver? next = (parent as RenderViewport).childAfter(this);
      if (next is RenderSliverOverlapInjector) {
        delta += next.geometry?.layoutExtent ?? 0.0;
      }
    }
    final Offset shifted = constraints.axis == Axis.horizontal
        ? Offset(offset.dx + delta, offset.dy)
        : Offset(offset.dx, offset.dy + delta);
    context.paintChild(child!, shifted);
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    if (_growsBackward) {
      final double delta = _backwardChildOffset;
      transform.multiply(constraints.axis == Axis.vertical
          ? Matrix4.translationValues(0.0, delta, 0.0)
          : Matrix4.translationValues(delta, 0.0, 0.0));
    }
  }
}

/// Wraps the `center` sliver of a viewport that starts with a refresh header.
///
/// Only the center can hold the content in place while a [RefreshStyle.Front]
/// header is pulled.
class SliverRefreshCenter extends SingleChildRenderObjectWidget {
  const SliverRefreshCenter({super.key, required Widget sliver})
      : super(child: sliver);

  @override
  RenderSliverRefreshCenter createRenderObject(BuildContext context) =>
      RenderSliverRefreshCenter();
}

class RenderSliverRefreshCenter extends RenderProxySliver {
  @override
  double get centerOffsetAdjustment {
    final RenderObject? viewport = parent;
    if (viewport is RenderViewport) {
      final RenderSliver? header = viewport.firstChild;
      if (header is RenderSliverRefresh &&
          header.refreshStyle == RefreshStyle.Front) {
        return math.max(0.0, header.leadingEdge - viewport.offset.pixels);
      }
    }
    return 0.0;
  }
}

/// Render footer sliver widget
class SliverLoading extends SingleChildRenderObjectWidget {
  const SliverLoading({
    super.key,
    this.mode,
    this.floating,
    this.shouldFollowContent,
    this.layoutExtent,
    this.hideWhenNotFull,
    this.onHideChanged,
    this.onContentLayout,
    super.child,
  });

  /// when not full one page,whether it should be hide and disable loading
  final bool? hideWhenNotFull;
  final bool? floating;

  /// load state
  final LoadStatus? mode;
  final double? layoutExtent;

  /// when not full one page,whether it should follow content
  final bool? shouldFollowContent;

  /// Direct O(1) visibility callback replacing expensive LayoutBuilder wrapper.
  final ValueChanged<bool>? onHideChanged;

  /// Reports the extent of the content before the footer (without the header) and
  /// whether it is larger than the viewport. Called during layout.
  final void Function(double extent, bool isFull)? onContentLayout;

  @override
  RenderSliverLoading createRenderObject(BuildContext context) {
    return RenderSliverLoading(
        hideWhenNotFull: hideWhenNotFull,
        mode: mode,
        hasLayoutExtent: floating,
        shouldFollowContent: shouldFollowContent,
        layoutExtent: layoutExtent,
        onHideChanged: onHideChanged,
        onContentLayout: onContentLayout);
  }

  @override
  void updateRenderObject(
      BuildContext context, covariant RenderSliverLoading renderObject) {
    renderObject
      ..mode = mode
      ..hasLayoutExtent = floating!
      ..layoutExtent = layoutExtent
      ..shouldFollowContent = shouldFollowContent
      ..hideWhenNotFull = hideWhenNotFull
      ..onHideChanged = onHideChanged
      ..onContentLayout = onContentLayout;
  }
}

class RenderSliverLoading extends RenderSliverSingleBoxAdapter {
  RenderSliverLoading({
    RenderBox? child,
    this.mode,
    double? layoutExtent,
    bool? hasLayoutExtent,
    this.shouldFollowContent,
    this.hideWhenNotFull,
    this.onHideChanged,
    this.onContentLayout,
  }) {
    _hasLayoutExtent = hasLayoutExtent;
    this.layoutExtent = layoutExtent;
    this.child = child;
  }

  bool? shouldFollowContent;
  bool? hideWhenNotFull;
  ValueChanged<bool>? onHideChanged;
  void Function(double extent, bool isFull)? onContentLayout;

  LoadStatus? mode;

  double? _layoutExtent;

  set layoutExtent(double? extent) {
    if (extent == _layoutExtent) {
      return;
    }
    _layoutExtent = extent;
    markNeedsLayout();
  }

  double? get layoutExtent => _layoutExtent;

  bool get hasLayoutExtent => _hasLayoutExtent!;
  bool? _hasLayoutExtent;

  set hasLayoutExtent(bool value) {
    if (value == _hasLayoutExtent) {
      return;
    }
    _hasLayoutExtent = value;
    markNeedsLayout();
  }

  /// Extent of the content before this footer, without the header.
  double _computeContentExtent(SliverConstraints cons) {
    final RenderViewport viewport = parent as RenderViewport;
    RenderSliver? sliverP = viewport.firstChild;
    double totalScrollExtent = cons.precedingScrollExtent;

    // SAFE LOOP: Stops gracefully if childAfter returns null (when sliver goes off-screen)
    // while accurately subtracting the dynamic Header expansion to prevent Footer flickering.
    while (sliverP != null && sliverP != this) {
      if (sliverP is RenderSliverRefresh) {
        // One before the `center` is not part of the preceding extent.
        if (!sliverP.growsBackward) {
          totalScrollExtent -= sliverP.geometry?.scrollExtent ?? 0.0;
        }
        break;
      }
      sliverP = viewport.childAfter(sliverP);
    }
    return totalScrollExtent;
  }

  //  many sitiuation: 1. reverse 2. not reverse
  // 3. follow content 4. unfollow content
  //5. not full 6. full
  double? computePaintOrigin(double? layoutExtent, bool reverse, bool follow) {
    if (follow) {
      if (reverse) {
        return layoutExtent;
      }
      return 0.0;
    } else {
      if (reverse) {
        return math.max(
                constraints.viewportMainAxisExtent -
                    constraints.precedingScrollExtent,
                0.0) +
            layoutExtent!;
      } else {
        return math.max(
            constraints.viewportMainAxisExtent -
                constraints.precedingScrollExtent,
            0.0);
      }
    }
  }

  @override
  void debugAssertDoesMeetConstraints() {
    assert(geometry!.debugAssertIsValid(informationCollector: () sync* {
      yield describeForError(
          'The RenderSliver that returned the offending geometry was');
    }));
    assert(() {
      if (geometry!.paintExtent > constraints.remainingPaintExtent) {
        throw FlutterError.fromParts(<DiagnosticsNode>[
          ErrorSummary(
              'SliverGeometry has a paintOffset that exceeds the remainingPaintExtent from the constraints.'),
          describeForError(
              'The render object whose geometry violates the constraints is the following'),
          ErrorDescription(
            'The paintExtent must cause the child sliver to paint within the viewport, and so '
            'cannot exceed the remainingPaintExtent.',
          ),
        ]);
      }
      return true;
    }());
  }

  @override
  void performLayout() {
    assert(constraints.growthDirection == GrowthDirection.forward);
    if (child == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    // Cache result to avoid redundant viewport child traversal (was called 4x)
    final double contentExtent = _computeContentExtent(constraints);
    final bool isFull = contentExtent > constraints.viewportMainAxisExtent;
    onContentLayout?.call(contentExtent, isFull);
    bool active;
    if (hideWhenNotFull! && mode != LoadStatus.noMore) {
      active = isFull;
    } else {
      active = true;
    }
    if (active) {
      child!.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    } else {
      child!.layout(
          constraints.asBoxConstraints(maxExtent: 0.0, minExtent: 0.0),
          parentUsesSize: true);
    }
    final double childExtent = constraints.axis == Axis.vertical
        ? child!.size.height
        : child!.size.width;
    onHideChanged?.call(!active);
    final double paintedChildSize =
        calculatePaintOffset(constraints, from: 0.0, to: childExtent);
    final double cacheExtent =
        calculateCacheOffset(constraints, from: 0.0, to: childExtent);
    assert(paintedChildSize.isFinite);
    assert(paintedChildSize >= 0.0);
    if (active) {
      final bool hasExtent = _hasLayoutExtent! && isFull;
      geometry = SliverGeometry(
        scrollExtent: hasExtent ? layoutExtent! : 0,
        paintExtent: paintedChildSize,
        paintOrigin: computePaintOrigin(
            hasExtent ? 0.0 : layoutExtent,
            constraints.axisDirection == AxisDirection.up ||
                constraints.axisDirection == AxisDirection.left,
            isFull || shouldFollowContent!)!,
        cacheExtent: cacheExtent,
        maxPaintExtent: childExtent,
        hitTestExtent: paintedChildSize,
        visible: true,
        hasVisualOverflow: true,
      );
      setChildParentData(child!, constraints, geometry!);
    } else {
      geometry = SliverGeometry.zero;
    }
  }
}

class SliverRefreshBody extends SingleChildRenderObjectWidget {
  /// Creates a sliver that contains a single box widget.
  const SliverRefreshBody({
    super.key,
    super.child,
  });

  @override
  RenderSliverRefreshBody createRenderObject(BuildContext context) =>
      RenderSliverRefreshBody();
}

class RenderSliverRefreshBody extends RenderSliverSingleBoxAdapter {
  /// Creates a [RenderSliver] that wraps a [RenderBox].
  RenderSliverRefreshBody({
    super.child,
  });

  /// Large finite value used to detect children with no intrinsic size.
  /// Children that expand to fill available space will reach this value,
  /// triggering a fallback layout constrained to the viewport extent.
  static const double _kUnboundedExtent = 100000.0;

  @override
  void performLayout() {
    if (child == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    // First layout: discover child's intrinsic size using a large max extent.
    child!.layout(
      constraints.asBoxConstraints(maxExtent: _kUnboundedExtent),
      parentUsesSize: true,
    );
    double childExtent = constraints.axis == Axis.vertical
        ? child!.size.height
        : child!.size.width;
    // If child expanded to fill (no intrinsic size), re-layout with viewport extent.
    if (childExtent >= _kUnboundedExtent) {
      child!.layout(
        constraints.asBoxConstraints(
            maxExtent: constraints.viewportMainAxisExtent),
        parentUsesSize: true,
      );
      childExtent = constraints.axis == Axis.vertical
          ? child!.size.height
          : child!.size.width;
    }
    final double paintedChildSize =
        calculatePaintOffset(constraints, from: 0.0, to: childExtent);
    final double cacheExtent =
        calculateCacheOffset(constraints, from: 0.0, to: childExtent);

    assert(paintedChildSize.isFinite);
    assert(paintedChildSize >= 0.0);
    geometry = SliverGeometry(
      scrollExtent: childExtent,
      paintExtent: paintedChildSize,
      cacheExtent: cacheExtent,
      maxPaintExtent: childExtent,
      hitTestExtent: paintedChildSize,
      hasVisualOverflow: childExtent > constraints.remainingPaintExtent ||
          constraints.scrollOffset > 0.0,
    );
    setChildParentData(child!, constraints, geometry!);
  }
}
