import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'window_extent_index.dart';

part 'sliver_windowed_list.dart';

/// Loads [count] consecutive items starting at [startVirtualIndex].
///
/// The result must hold exactly [count] items. Fewer are accepted only for the
/// last range of the list, which then becomes shorter.
typedef WindowedRangeLoader<T> = Future<List<T>> Function(
  int startVirtualIndex,
  int count,
);

/// A sliding-window controller for very long lists of rich items.
///
/// At most [maxItemsInMemory] item models are retained. Items outside the window
/// are evicted, but keep their place and their measured extent, so scroll offsets
/// and scrollbar proportions stay stable.
///
/// Provide [loadRange] whenever users can scroll back: it is how evicted items
/// return. Without it the evicted ranges stay empty until the app restores them
/// with [prependPage], [appendPage] or [setWindowAt].
class WindowedPaginationController<T> extends ChangeNotifier {
  WindowedPaginationController({
    List<T>? initialItems,
    this.maxItemsInMemory = 120,
    this.estimatedItemExtent = 120.0,
    this.loadRange,
    int? restorePageSize,
  })  : assert(maxItemsInMemory >= 10, 'maxItemsInMemory must be at least 10'),
        assert(estimatedItemExtent > 0, 'estimatedItemExtent must be positive'),
        assert(restorePageSize == null || restorePageSize > 0,
            'restorePageSize must be positive'),
        restorePageSize = restorePageSize ?? maxItemsInMemory ~/ 4 {
    if (initialItems != null && initialItems.isNotEmpty) {
      _window.addAll(initialItems);
      _trim(preferLeading: false);
      _peakVirtualCount = totalVirtualCount;
    }
  }

  /// Maximum number of item models kept in RAM.
  ///
  /// With [loadRange] the limit rises temporarily when the viewport alone shows
  /// more items than this.
  final int maxItemsInMemory;

  /// Fallback extent (pixels) for items whose exact extent was not measured.
  final double estimatedItemExtent;

  /// Brings evicted items back when the user scrolls to them.
  ///
  /// Called with one range at a time. A failed load is retried with increasing
  /// delays, or at once with [retryRestore].
  final WindowedRangeLoader<T>? loadRange;

  /// Ranges passed to [loadRange] start at a multiple of this and span whole
  /// pages, so they map directly to a page-based API. Defaults to a quarter of
  /// [maxItemsInMemory].
  final int restorePageSize;

  final List<T> _window = <T>[];
  late final WindowExtentIndex _extents =
      WindowExtentIndex(estimatedItemExtent);

  int _leadingEvictedCount = 0;
  int _trailingEvictedCount = 0;
  int _peakVirtualCount = 0;

  /// Items ever inserted before index 0, so the sliver can hold its position.
  int _frontInsertions = 0;

  // Items on screen, `[start, end)`, as last reported by the sliver.
  int _visibleStart = 0;
  int _visibleEnd = 0;

  // Raised whenever indices stop meaning what an in-flight load assumed.
  int _generation = 0;
  bool _isRestoring = false;
  Object? _restoreError;
  Timer? _retryTimer;
  int _failures = 0;
  bool _disposed = false;

  /// Read-only view of the items currently resident in RAM.
  UnmodifiableListView<T> get activeItems => UnmodifiableListView<T>(_window);

  /// Number of items currently resident in RAM.
  int get activeCount => _window.length;

  /// Virtual index of the first item currently in [activeItems].
  int get windowStartIndex => _leadingEvictedCount;

  /// Exclusive virtual end index of [activeItems].
  int get windowEndIndex => _leadingEvictedCount + _window.length;

  /// Number of leading items evicted from the top/start of the list.
  int get leadingEvictedCount => _leadingEvictedCount;

  /// Number of trailing items evicted from the bottom/end of the list.
  int get trailingEvictedCount => _trailingEvictedCount;

  /// Total virtual item count across leading evicted, active window, and trailing evicted slices.
  int get totalVirtualCount => windowEndIndex + _trailingEvictedCount;

  /// Highest virtual item count reached during the session.
  int get peakVirtualCount => math.max(_peakVirtualCount, totalVirtualCount);

  /// Accumulated pixel extent of all evicted leading items.
  double get leadingEvictedExtent => _extents.offsetOf(_leadingEvictedCount);

  /// Accumulated pixel extent of all evicted trailing items.
  double get trailingEvictedExtent => _trailingEvictedCount == 0
      ? 0.0
      : _extents.offsetOf(totalVirtualCount) -
          _extents.offsetOf(windowEndIndex);

  /// Memory reduction ratio (`0.0` to `1.0`): fraction of total items evicted from RAM.
  double get memorySavingsRatio {
    final int total = totalVirtualCount;
    if (total <= 0 || total <= _window.length) return 0.0;
    return ((total - _window.length) / total).clamp(0.0, 1.0);
  }

  /// Error of the last [loadRange] call, or null once a load succeeds.
  Object? get restoreError => _restoreError;

  /// Records the measured main-axis pixel extent of a virtual index.
  ///
  /// [WindowedSliverList] does this on its own; call it only from a custom sliver.
  void recordItemExtent(int virtualIndex, double extent) {
    if (virtualIndex < 0 || extent <= 0) return;
    _extents.record(virtualIndex, extent);
  }

  /// Replaces the entire list (e.g. on pull-to-refresh) and forgets evicted items.
  void resetWithItems(List<T> items) {
    _window
      ..clear()
      ..addAll(items);
    _extents.clear();
    _leadingEvictedCount = 0;
    _trailingEvictedCount = 0;
    _trim(preferLeading: false);
    _didChange(indicesChanged: true);
  }

  /// Appends a newly fetched page at the end and evicts the oldest leading items
  /// if [activeCount] exceeds [maxItemsInMemory].
  ///
  /// With [loadRange], [newItems] always extend the list and items on screen are
  /// never evicted. Without it, they first fill evicted trailing items.
  void appendPage(List<T> newItems) {
    if (newItems.isEmpty) return;
    if (_trailingEvictedCount > 0 && loadRange != null) {
      // The window does not reach the end; these load once scrolled to.
      _trailingEvictedCount += newItems.length;
    } else {
      _trailingEvictedCount =
          math.max(0, _trailingEvictedCount - newItems.length);
      _window.addAll(newItems);
      _trim(preferLeading: true);
    }
    _didChange();
  }

  /// Inserts older items before the window and evicts excess trailing items if
  /// [activeCount] exceeds [maxItemsInMemory].
  ///
  /// With [loadRange], [olderItems] are new items at the very start of the list.
  /// Without it, they first fill evicted leading items. The position on screen is
  /// kept unless the list is scrolled to its very start.
  void prependPage(List<T> olderItems) {
    if (olderItems.isEmpty) return;
    final int restored = loadRange != null
        ? 0
        : math.min(olderItems.length, _leadingEvictedCount);
    final int inserted = olderItems.length - restored;
    if (inserted > 0) {
      _extents.insertAtFront(inserted, totalVirtualCount);
      _frontInsertions += inserted;
      if (_visibleEnd > 0) {
        _visibleStart += inserted;
        _visibleEnd += inserted;
      }
    }
    if (loadRange != null && _leadingEvictedCount > 0) {
      // The window does not reach the start; these load once scrolled to.
      _leadingEvictedCount += inserted;
    } else {
      _leadingEvictedCount -= restored;
      _window.insertAll(0, olderItems);
    }
    _trim(preferLeading: false);
    _didChange(indicesChanged: inserted > 0);
  }

  /// Positions the window directly at [startVirtualIndex] within a list of
  /// [totalCount] items.
  ///
  /// Use it when the items for any position are available synchronously, for
  /// example from a local database. Otherwise prefer [loadRange].
  void setWindowAt({
    required int startVirtualIndex,
    required List<T> items,
    required int totalCount,
  }) {
    _window
      ..clear()
      ..addAll(items.take(maxItemsInMemory));
    _leadingEvictedCount = math.max(0, startVirtualIndex);
    _trailingEvictedCount = math.max(0, totalCount - windowEndIndex);
    _extents.truncate(totalVirtualCount);
    _didChange(indicesChanged: true);
  }

  /// Loads a failed range again without waiting for the automatic retry.
  void retryRestore() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _failures = 0;
    _restoreMissing();
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    super.dispose();
  }

  void _didChange({bool indicesChanged = false}) {
    if (indicesChanged) _generation++;
    _visibleEnd = math.min(_visibleEnd, totalVirtualCount);
    _visibleStart = math.min(_visibleStart, _visibleEnd);
    _peakVirtualCount = math.max(_peakVirtualCount, totalVirtualCount);
    notifyListeners();
    _restoreMissing();
  }

  void _handleVisibleRange(int start, int end) {
    if (_disposed) return;
    _visibleEnd = math.min(end, totalVirtualCount);
    _visibleStart = math.min(start, _visibleEnd);
    _restoreMissing();
  }

  int get _capacity => math.max(maxItemsInMemory, _visibleEnd - _visibleStart);

  /// Items to keep resident, `(start, end)`: those on screen plus a margin that
  /// is loaded ahead. It never exceeds [_capacity], so loading one side can not
  /// evict what the other side needs.
  (int, int) get _wantedRange {
    final int visible = _visibleEnd - _visibleStart;
    final int margin = math.min(
      (_capacity - visible) ~/ 2,
      math.max(visible * 2, restorePageSize ~/ 2),
    );
    return (
      math.max(0, _visibleStart - margin),
      math.min(totalVirtualCount, _visibleEnd + margin),
    );
  }

  void _trim({required bool preferLeading}) {
    final bool protectVisible = loadRange != null && _visibleEnd > 0;
    final int overflow =
        _window.length - (protectVisible ? _capacity : maxItemsInMemory);
    if (overflow <= 0) return;

    int leading = preferLeading ? overflow : 0;
    if (protectVisible) {
      final (int start, int end) = _wantedRange;
      final int spareLeading = (start - windowStartIndex).clamp(0, overflow);
      final int spareTrailing = (windowEndIndex - end).clamp(0, overflow);
      leading = preferLeading ? spareLeading : overflow - spareTrailing;
    }
    final int trailing = overflow - leading;
    _window
      ..removeRange(_window.length - trailing, _window.length)
      ..removeRange(0, leading);
    _leadingEvictedCount += leading;
    _trailingEvictedCount += trailing;
  }

  /// Starts loading the wanted items that are not resident, if any.
  Future<void> _restoreMissing() async {
    final WindowedRangeLoader<T>? loader = loadRange;
    if (loader == null ||
        _disposed ||
        _isRestoring ||
        _retryTimer != null ||
        _visibleEnd <= _visibleStart) {
      return;
    }
    final (int wantedStart, int wantedEnd) = _wantedRange;
    int start = wantedStart;
    int end = wantedEnd;
    if (wantedStart < windowEndIndex && wantedEnd > windowStartIndex) {
      // Overlapping: fetch one missing side, the one on screen first.
      final bool missesLeading = wantedStart < windowStartIndex;
      final bool missesTrailing = wantedEnd > windowEndIndex;
      if (!missesLeading && !missesTrailing) return;
      final bool trailingFirst =
          missesTrailing && (!missesLeading || _visibleEnd > windowEndIndex);
      if (trailingFirst) {
        start = windowEndIndex;
      } else {
        end = windowStartIndex;
      }
    }
    final int page = restorePageSize;
    start = start ~/ page * page;
    end = math.min((end + page - 1) ~/ page * page, totalVirtualCount);

    final int generation = _generation;
    _isRestoring = true;
    try {
      final List<T> items =
          await Future<List<T>>.sync(() => loader(start, end - start));
      if (_disposed) return;
      if (generation == _generation) _merge(start, end, items);
      _restoreError = null;
      _failures = 0;
    } catch (error, stackTrace) {
      if (_disposed) return;
      if (generation == _generation) {
        _restoreError = error;
        final int seconds = math.min(1 << math.min(_failures++, 5), 30);
        _retryTimer = Timer(Duration(seconds: seconds), () {
          _retryTimer = null;
          _restoreMissing();
        });
        if (kDebugMode) {
          debugPrint('SmartScroll: loadRange($start, ${end - start}) failed, '
              'retrying in ${seconds}s: $error\n$stackTrace');
        }
      }
    } finally {
      _isRestoring = false;
    }
    notifyListeners();
    unawaited(_restoreMissing());
  }

  void _merge(int start, int requestedEnd, List<T> items) {
    final int requested = requestedEnd - start;
    if (items.length < requested) {
      if (requestedEnd < totalVirtualCount) {
        throw StateError('loadRange returned ${items.length} of $requested '
            'items for a range that is not the last one.');
      }
      // The list turned out to be shorter than expected.
      final int total = math.max(windowEndIndex, start + items.length);
      _trailingEvictedCount = total - windowEndIndex;
      _extents.truncate(total);
      _visibleEnd = math.min(_visibleEnd, total);
      _visibleStart = math.min(_visibleStart, _visibleEnd);
    }
    final int end = start + math.min(items.length, requested);
    final int total = totalVirtualCount;
    if (end <= start) return;

    final bool extendsLeading = start < windowStartIndex;
    if (start <= windowEndIndex && end >= windowStartIndex) {
      if (end > windowEndIndex) {
        _window.addAll(items.sublist(windowEndIndex - start, end - start));
      }
      if (extendsLeading) {
        _window.insertAll(0, items.sublist(0, windowStartIndex - start));
        _leadingEvictedCount = start;
      }
    } else {
      final (int wantedStart, int wantedEnd) = _wantedRange;
      // The user already scrolled elsewhere; the next load covers that place.
      if (start >= wantedEnd || end <= wantedStart) return;
      _window
        ..clear()
        ..addAll(items.sublist(0, end - start));
      _leadingEvictedCount = start;
    }
    _trailingEvictedCount = total - windowEndIndex;
    _trim(preferLeading: !extendsLeading);
  }
}
