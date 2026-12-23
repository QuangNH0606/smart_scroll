part of 'windowed_pagination_controller.dart';

/// Signature for building a keyed item inside [WindowedSliverList].
///
/// [virtualIndex] is the position in the whole list, [windowIndex] the position
/// in [WindowedPaginationController.activeItems].
typedef WindowedItemWidgetBuilder<T> = Widget Function(
  BuildContext context,
  T item,
  int virtualIndex,
  int windowIndex,
);

/// Extracts a stable unique identity key for [item] (e.g. `item.id`).
typedef WindowedItemKeyGetter<T> = Object Function(T item, int virtualIndex);

/// Builds the slivers for a [WindowedPaginationController].
///
/// Shorthand for a single [WindowedSliverList], for `SmartScroll(slivers: ...)`.
class WindowedSliverBuilder<T> {
  const WindowedSliverBuilder._();

  static List<Widget> buildSlivers<T>({
    required WindowedPaginationController<T> controller,
    required WindowedItemKeyGetter<T> keyOf,
    required WindowedItemWidgetBuilder<T> itemBuilder,
    IndexedWidgetBuilder? placeholderBuilder,
    double? itemExtent,
    bool addRepaintBoundaries = true,
    bool addAutomaticKeepAlives = false,
  }) {
    return <Widget>[
      WindowedSliverList<T>(
        controller: controller,
        keyOf: keyOf,
        itemBuilder: itemBuilder,
        placeholderBuilder: placeholderBuilder,
        itemExtent: itemExtent,
        addRepaintBoundaries: addRepaintBoundaries,
        addAutomaticKeepAlives: addAutomaticKeepAlives,
      ),
    ];
  }
}

/// A lazy list showing every item of a [WindowedPaginationController], resident
/// or evicted.
///
/// Items are addressed by their position in the whole list, so moving the window
/// neither recreates mounted items nor shifts them. Evicted items take up exactly
/// the space they had and show [placeholderBuilder] until
/// [WindowedPaginationController.loadRange] brings them back.
///
/// It listens to [controller] itself and follows the scroll axis of its viewport.
class WindowedSliverList<T> extends StatefulWidget {
  const WindowedSliverList({
    super.key,
    required this.controller,
    required this.keyOf,
    required this.itemBuilder,
    this.placeholderBuilder,
    this.itemExtent,
    this.addRepaintBoundaries = true,
    this.addAutomaticKeepAlives = false,
  }) : assert(itemExtent == null || itemExtent > 0);

  final WindowedPaginationController<T> controller;
  final WindowedItemKeyGetter<T> keyOf;
  final WindowedItemWidgetBuilder<T> itemBuilder;

  /// Builds the stand-in for an evicted item from its virtual index. It is
  /// forced to the extent of that item. Empty space when null.
  final IndexedWidgetBuilder? placeholderBuilder;

  /// Extent of every item, if they are all the same. Null measures each one.
  final double? itemExtent;

  final bool addRepaintBoundaries;
  final bool addAutomaticKeepAlives;

  @override
  State<WindowedSliverList<T>> createState() => _WindowedSliverListState<T>();
}

class _WindowedSliverListState<T> extends State<WindowedSliverList<T>> {
  int _start = 0;
  int _end = 0;
  bool _reportScheduled = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleChange);
  }

  @override
  void didUpdateWidget(WindowedSliverList<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleChange);
      widget.controller.addListener(_handleChange);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleChange);
    super.dispose();
  }

  void _handleChange() => setState(() {});

  /// Called during layout, so the controller is told once the frame is done.
  void _handleVisibleRange(int start, int end) {
    _start = start;
    _end = end;
    final WindowedPaginationController<T> controller = widget.controller;
    if (_reportScheduled ||
        (start == controller._visibleStart && end == controller._visibleEnd)) {
      return;
    }
    _reportScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reportScheduled = false;
      if (mounted) widget.controller._handleVisibleRange(_start, _end);
    });
  }

  @override
  Widget build(BuildContext context) {
    final WindowedPaginationController<T> controller = widget.controller;
    final WindowExtentIndex extents = controller._extents
      ..fixedExtent = widget.itemExtent;
    // The controller mutates its list in place; children are built during layout
    // of this same frame, or after the rebuild that a change always triggers.
    final List<T> items = controller._window;
    final int start = controller.windowStartIndex;
    final int total = controller.totalVirtualCount;
    final Map<Object, int> indexOfKey = <Object, int>{
      for (int i = 0; i < items.length; i++)
        widget.keyOf(items[i], start + i): start + i,
    };

    final AxisDirection? direction = Scrollable.maybeOf(context)?.axisDirection;
    final bool isHorizontal =
        direction != null && axisDirectionToAxis(direction) == Axis.horizontal;

    return _WindowedSliverAdaptor(
      extents: extents,
      itemCount: total,
      generation: controller._generation,
      frontInsertions: controller._frontInsertions,
      onVisibleRange: _handleVisibleRange,
      delegate: SliverChildBuilderDelegate(
        (BuildContext context, int index) {
          final int local = index - start;
          if (local >= 0 && local < items.length) {
            final T item = items[local];
            return KeyedSubtree(
              key: ValueKey<Object>(widget.keyOf(item, index)),
              child: widget.itemBuilder(context, item, index, local),
            );
          }
          final double extent = extents.extentOf(index);
          return SizedBox(
            key: _EvictedItemKey(index),
            width: isHorizontal ? extent : null,
            height: isHorizontal ? null : extent,
            child: widget.placeholderBuilder?.call(context, index),
          );
        },
        childCount: total,
        addRepaintBoundaries: widget.addRepaintBoundaries,
        addAutomaticKeepAlives: widget.addAutomaticKeepAlives,
        findChildIndexCallback: (Key key) =>
            key is ValueKey<Object> && key is! _EvictedItemKey
                ? indexOfKey[key.value]
                : null,
      ),
    );
  }
}

/// Distinct from item keys, which may be integers too.
class _EvictedItemKey extends ValueKey<int> {
  const _EvictedItemKey(super.value);
}

typedef _VisibleRangeCallback = void Function(int start, int end);

class _WindowedSliverAdaptor extends SliverMultiBoxAdaptorWidget {
  const _WindowedSliverAdaptor({
    required super.delegate,
    required this.extents,
    required this.itemCount,
    required this.generation,
    required this.frontInsertions,
    required this.onVisibleRange,
  });

  final WindowExtentIndex extents;
  final int itemCount;
  final int generation;
  final int frontInsertions;
  final _VisibleRangeCallback onVisibleRange;

  @override
  _RenderWindowedSliver createRenderObject(BuildContext context) {
    return _RenderWindowedSliver(
      childManager: context as SliverMultiBoxAdaptorElement,
      extents: extents,
      frontInsertions: frontInsertions,
      onVisibleRange: onVisibleRange,
    )
      ..itemCount = itemCount
      ..generation = generation;
  }

  @override
  void updateRenderObject(
      BuildContext context, _RenderWindowedSliver renderObject) {
    renderObject
      ..onVisibleRange = onVisibleRange
      ..update(extents, itemCount, generation, frontInsertions);
  }
}

/// Lays children out around the item at the leading edge of the viewport, which
/// stays where it is when items before it turn out to have another extent.
class _RenderWindowedSliver extends RenderSliverMultiBoxAdaptor {
  _RenderWindowedSliver({
    required super.childManager,
    required this.extents,
    required this.frontInsertions,
    required this.onVisibleRange,
  }) : _fixedExtent = extents.fixedExtent;

  WindowExtentIndex extents;
  int itemCount = 0;
  int generation = 0;
  int frontInsertions;
  _VisibleRangeCallback onVisibleRange;
  double? _fixedExtent;
  int _pendingInsertions = 0;

  void update(WindowExtentIndex newExtents, int newCount, int newGeneration,
      int newFrontInsertions) {
    final bool sameList = identical(newExtents, extents);
    if (sameList &&
        newCount == itemCount &&
        newGeneration == generation &&
        newExtents.fixedExtent == _fixedExtent) {
      return;
    }
    _pendingInsertions = sameList
        ? _pendingInsertions + newFrontInsertions - frontInsertions
        : 0;
    extents = newExtents;
    itemCount = newCount;
    generation = newGeneration;
    frontInsertions = newFrontInsertions;
    _fixedExtent = newExtents.fixedExtent;
    markNeedsLayout();
  }

  /// Drops every child that is not connected to [index] by consecutive indices,
  /// and returns the child at [index], creating it if needed.
  RenderBox? _obtainAnchor(int index, double layoutOffset) {
    RenderBox? anchor = firstChild;
    while (anchor != null && indexOf(anchor) != index) {
      anchor = childAfter(anchor);
    }
    if (anchor == null) {
      collectGarbage(childCount, 0);
      return addInitialChild(index: index, layoutOffset: layoutOffset)
          ? firstChild
          : null;
    }
    RenderBox first = anchor;
    RenderBox last = anchor;
    int connected = 1;
    for (RenderBox? c = childBefore(first);
        c != null && indexOf(c) == indexOf(first) - 1;
        c = childBefore(c)) {
      first = c;
      connected++;
    }
    for (RenderBox? c = childAfter(last);
        c != null && indexOf(c) == indexOf(last) + 1;
        c = childAfter(c)) {
      last = c;
      connected++;
    }
    if (connected != childCount) {
      final int before = _countBefore(first);
      collectGarbage(before, childCount - connected - before);
    }
    return anchor;
  }

  int _countBefore(RenderBox child) {
    int count = 0;
    for (RenderBox? c = childBefore(child); c != null; c = childBefore(c)) {
      count++;
    }
    return count;
  }

  @override
  void performLayout() {
    childManager
      ..didStartLayout()
      ..setDidUnderflow(false);
    _layoutChildren();
    childManager.didFinishLayout();
  }

  void _layoutChildren() {
    final double scrollOffset = constraints.scrollOffset;
    final int insertions = _pendingInsertions;
    _pendingInsertions = 0;
    if (insertions > 0 && scrollOffset > 0.0) {
      geometry =
          SliverGeometry(scrollOffsetCorrection: extents.offsetOf(insertions));
      return;
    }

    final int anchorIndex = extents.indexAt(scrollOffset, itemCount);
    final double anchorOffset = extents.offsetOf(anchorIndex);
    final RenderBox? anchor =
        itemCount == 0 ? null : _obtainAnchor(anchorIndex, anchorOffset);
    if (anchor == null) {
      collectGarbage(childCount, 0);
      geometry = SliverGeometry.zero;
      childManager.setDidUnderflow(true);
      return;
    }

    final BoxConstraints childConstraints = constraints.asBoxConstraints(
      minExtent: _fixedExtent ?? 0.0,
      maxExtent: _fixedExtent ?? double.infinity,
    );
    final double cacheStart = scrollOffset + constraints.cacheOrigin;
    final double cacheEnd = cacheStart + constraints.remainingCacheExtent;

    double measure(RenderBox child, int index) {
      final double extent = paintExtentOf(child);
      extents.record(index, extent);
      return extent;
    }

    anchor.layout(childConstraints, parentUsesSize: true);
    double end = anchorOffset + measure(anchor, anchorIndex);

    // Positions stay relative to the anchor until every extent is known, so one
    // pass finds all the children needed even when the estimates are far off.
    RenderBox first = anchor;
    int firstIndex = anchorIndex;
    for (double start = anchorOffset; firstIndex > 0 && start > cacheStart;) {
      RenderBox? child = childBefore(first);
      if (child == null) {
        child =
            insertAndLayoutLeadingChild(childConstraints, parentUsesSize: true);
        if (child == null) break;
      } else {
        child.layout(childConstraints, parentUsesSize: true);
      }
      first = child;
      firstIndex--;
      start -= measure(child, firstIndex);
    }

    RenderBox last = anchor;
    int lastIndex = anchorIndex;
    while (lastIndex < itemCount - 1 && end < cacheEnd) {
      RenderBox? child = childAfter(last);
      if (child == null) {
        child = insertAndLayoutChild(childConstraints,
            after: last, parentUsesSize: true);
        if (child == null) break;
      } else {
        child.layout(childConstraints, parentUsesSize: true);
      }
      last = child;
      lastIndex++;
      end += measure(child, lastIndex);
    }

    final int leadingGarbage = _countBefore(first);
    collectGarbage(leadingGarbage,
        childCount - leadingGarbage - (lastIndex - firstIndex + 1));

    final double leadingOffset = extents.offsetOf(firstIndex);
    final double visibleEnd = scrollOffset + constraints.remainingPaintExtent;
    double offset = leadingOffset;
    int visibleFirst = -1;
    int visibleLast = -1;
    int index = firstIndex;
    for (RenderBox? c = firstChild; c != null; c = childAfter(c)) {
      (c.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset = offset;
      final double next = offset + paintExtentOf(c);
      if (next > scrollOffset && offset < visibleEnd) {
        if (visibleFirst < 0) visibleFirst = index;
        visibleLast = index;
      }
      offset = next;
      index++;
    }

    final double correction = extents.offsetOf(anchorIndex) - anchorOffset;
    if (correction.abs() > 0.001) {
      geometry = SliverGeometry(scrollOffsetCorrection: correction);
      return;
    }

    if (visibleFirst >= 0) onVisibleRange(visibleFirst, visibleLast + 1);
    final double total = extents.offsetOf(itemCount);
    geometry = SliverGeometry(
      scrollExtent: total,
      paintExtent:
          calculatePaintOffset(constraints, from: leadingOffset, to: offset),
      cacheExtent:
          calculateCacheOffset(constraints, from: leadingOffset, to: offset),
      maxPaintExtent: total,
      hasVisualOverflow: offset > visibleEnd || scrollOffset > 0.0,
    );
    if (lastIndex == itemCount - 1) childManager.setDidUnderflow(true);
  }
}
