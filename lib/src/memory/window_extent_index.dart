import 'dart:math' as math;
import 'dart:typed_data';

/// Main-axis extents of a virtual list, with `O(log n)` offset lookups.
///
/// Items start at [estimate] and are corrected as they are measured. Only the
/// difference from the estimate is stored, in a Fenwick tree, so the cost is 16
/// bytes per item and scrolling never walks the whole list.
class WindowExtentIndex {
  WindowExtentIndex(this.estimate);

  /// Extent assumed for items that were never measured.
  final double estimate;

  /// When set, every item has this extent and measurements are ignored.
  double? fixedExtent;

  // [_deltas] has a power-of-two length n; [_tree] is one-based with n + 1 slots.
  Float64List _deltas = Float64List(64);
  Float64List _tree = Float64List(65);

  double extentOf(int index) {
    final double? fixed = fixedExtent;
    if (fixed != null) return fixed;
    return index < _deltas.length ? estimate + _deltas[index] : estimate;
  }

  void record(int index, double extent) {
    if (fixedExtent != null || extent == extentOf(index)) return;
    if (index >= _deltas.length) {
      int capacity = _deltas.length;
      while (capacity <= index) {
        capacity *= 2;
      }
      _rebuild(Float64List(capacity)..setAll(0, _deltas));
    }
    final double delta = extent - estimate;
    final double change = delta - _deltas[index];
    _deltas[index] = delta;
    for (int i = index + 1; i < _tree.length; i += i & -i) {
      _tree[i] += change;
    }
  }

  /// Offset of the leading edge of [index], which is also the summed extent of
  /// every item before it.
  double offsetOf(int index) {
    final double? fixed = fixedExtent;
    if (fixed != null) return index * fixed;
    double sum = 0.0;
    for (int i = math.min(index, _deltas.length); i > 0; i -= i & -i) {
      sum += _tree[i];
    }
    return index * estimate + sum;
  }

  /// Last index in `[0, count)` whose leading edge is at or before [offset].
  int indexAt(double offset, int count) {
    if (count <= 0 || offset <= 0.0) return 0;
    final double? fixed = fixedExtent;
    if (fixed != null) return math.min(offset ~/ fixed, count - 1);
    int index = 0;
    double remaining = offset;
    for (int step = _deltas.length; step > 0; step >>= 1) {
      final int next = index + step;
      if (next > _deltas.length) continue;
      final double block = step * estimate + _tree[next];
      if (block <= remaining) {
        index = next;
        remaining -= block;
      }
    }
    if (index == _deltas.length) {
      index += remaining ~/ estimate;
    }
    return math.min(index, count - 1);
  }

  /// Makes room for [count] unmeasured items at the front.
  void insertAtFront(int count, int previousTotal) {
    int capacity = _deltas.length;
    while (capacity < previousTotal + count) {
      capacity *= 2;
    }
    final int kept = math.min(previousTotal, _deltas.length);
    _rebuild(Float64List(capacity)..setRange(count, count + kept, _deltas));
  }

  /// Forgets everything measured at or after [count].
  void truncate(int count) {
    if (count >= _deltas.length) return;
    _rebuild(_deltas..fillRange(count, _deltas.length, 0.0));
  }

  void clear() {
    _deltas = Float64List(64);
    _tree = Float64List(65);
  }

  void _rebuild(Float64List deltas) {
    _deltas = deltas;
    final Float64List tree = Float64List(deltas.length + 1)..setAll(1, deltas);
    for (int i = 1; i < tree.length; i++) {
      final int parent = i + (i & -i);
      if (parent < tree.length) tree[parent] += tree[i];
    }
    _tree = tree;
  }
}
