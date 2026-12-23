import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';
import 'package:smart_scroll/src/memory/window_extent_index.dart';

double _heightOf(int id) => 40.0 + (id * 37) % 90;

/// Counts how often each row's element is created, to detect lost state.
class _Row extends StatefulWidget {
  const _Row(this.id, this.mounts, {this.height});

  final int id;
  final Map<int, int> mounts;
  final double? height;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  @override
  void initState() {
    super.initState();
    widget.mounts[widget.id] = (widget.mounts[widget.id] ?? 0) + 1;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: widget.height ?? _heightOf(widget.id),
        child: Text('row ${widget.id}'),
      );
}

List<int> _ids(int start, int count) =>
    List<int>.generate(count, (int i) => start + i);

Widget _windowed(
  WindowedPaginationController<int> window,
  ScrollController scroll,
  Map<int, int> mounts, {
  double? itemExtent,
}) {
  return MaterialApp(
    home: Scaffold(
      body: ListenableBuilder(
        listenable: window,
        builder: (context, _) => CustomScrollView(
          controller: scroll,
          slivers: WindowedSliverBuilder.buildSlivers<int>(
            controller: window,
            itemExtent: itemExtent,
            keyOf: (item, _) => item,
            itemBuilder: (context, item, _, __) =>
                _Row(item, mounts, height: itemExtent),
          ),
        ),
      ),
    ),
  );
}

Map<int, double> _visibleRows(WidgetTester tester) => <int, double>{
      for (final Element e in find.byType(_Row).evaluate())
        (e.widget as _Row).id:
            (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
    };

void main() {
  for (final double? extent in <double?>[null, 70.0]) {
    testWidgets(
        'appending keeps every mounted row and its position '
        '(itemExtent: $extent)', (tester) async {
      final window = WindowedPaginationController<int>(
        initialItems: _ids(0, 60),
        maxItemsInMemory: 60,
        estimatedItemExtent: 70,
      );
      final scroll = ScrollController();
      final mounts = <int, int>{};
      await tester
          .pumpWidget(_windowed(window, scroll, mounts, itemExtent: extent));
      while (!_visibleRows(tester).containsKey(50)) {
        scroll.jumpTo(scroll.offset + 200);
        await tester.pump();
      }
      final Map<int, double> before = _visibleRows(tester);
      mounts.clear();

      window.appendPage(_ids(60, 20));
      await tester.pump();

      expect(window.leadingEvictedCount, 20);
      final Map<int, double> after = _visibleRows(tester);
      for (final int id in before.keys) {
        expect(after[id], moreOrLessEquals(before[id]!, epsilon: 0.01),
            reason: 'row $id moved');
      }
      expect(mounts.keys.where(before.containsKey), isEmpty,
          reason: 'mounted rows were recreated');
      expect(mounts.length, lessThan(8), reason: 'off-screen rows were built');
      await tester.pumpWidget(const SizedBox());
      scroll.dispose();
      window.dispose();
    });
  }

  group('With loadRange', () {
    late ScrollController scroll;
    late Map<int, int> mounts;
    late List<(int, int)> requests;

    setUp(() {
      scroll = ScrollController();
      mounts = <int, int>{};
      requests = <(int, int)>[];
    });
    tearDown(() => scroll.dispose());

    /// 200 items, of which the last 60 are resident, scrolled to the end.
    Future<WindowedPaginationController<int>> pumpScrolledToEnd(
      WidgetTester tester, {
      Future<List<int>> Function(int start, int count)? loader,
      int? pageSize,
    }) async {
      bool ready = false;
      final window = WindowedPaginationController<int>(
        initialItems: _ids(0, 40),
        maxItemsInMemory: 60,
        estimatedItemExtent: 100,
        restorePageSize: pageSize,
        loadRange: (start, count) {
          requests.add((start, count));
          return (ready ? loader?.call(start, count) : null) ??
              Future<List<int>>.delayed(
                  const Duration(milliseconds: 50), () => _ids(start, count));
        },
      );
      await tester.pumpWidget(_windowed(window, scroll, mounts));
      while (window.totalVirtualCount < 200) {
        window.appendPage(_ids(window.totalVirtualCount, 20));
        for (int i = 0; i < 12; i++) {
          scroll.jumpTo(
              min(scroll.offset + 200, scroll.position.maxScrollExtent));
          await tester.pump(const Duration(milliseconds: 20));
        }
      }
      while (scroll.position.extentAfter > 0) {
        scroll
            .jumpTo(min(scroll.offset + 200, scroll.position.maxScrollExtent));
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump(const Duration(seconds: 1));
      expect(window.windowEndIndex, 200);
      expect(window.activeCount, 60);
      requests.clear();
      ready = true;
      return window;
    }

    Future<void> finish(
        WidgetTester tester, WindowedPaginationController<int> window) async {
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      window.dispose();
    }

    testWidgets('scrolling back to the top never shows a gap', (tester) async {
      final window = await pumpScrolledToEnd(tester);
      while (scroll.offset > 0) {
        scroll.jumpTo(max(0, scroll.offset - 100));
        await tester.pump(const Duration(milliseconds: 16));
        final List<int> rows = _visibleRows(tester).keys.toList()..sort();
        final double covered =
            rows.fold(0, (double sum, int id) => sum + _heightOf(id));
        expect(covered, greaterThanOrEqualTo(600),
            reason: 'gap at ${scroll.offset}');
        expect(window.activeCount, lessThanOrEqualTo(60));
      }
      expect(find.text('row 0').hitTestable(), findsOneWidget);
      expect(window.windowStartIndex, 0);
      await finish(tester, window);
    });

    testWidgets('a jump loads only the place it lands on', (tester) async {
      final window = await pumpScrolledToEnd(tester, pageSize: 25);
      scroll.jumpTo(scroll.position.maxScrollExtent / 2);
      await tester.pump();
      expect(find.byType(_Row), findsNothing);
      final double offset = scroll.offset;
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(_Row), findsWidgets);
      expect(scroll.offset, moreOrLessEquals(offset, epsilon: 0.01));
      expect(requests.length, lessThanOrEqualTo(2));
      for (final (int start, int count) in requests) {
        expect(start % 25, 0);
        expect(count % 25, 0);
      }
      await finish(tester, window);
    });

    testWidgets('placeholders take the place of evicted items', (tester) async {
      final load = Completer<List<int>>();
      final window =
          await pumpScrolledToEnd(tester, loader: (_, __) => load.future);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            controller: scroll,
            slivers: <Widget>[
              WindowedSliverList<int>(
                controller: window,
                keyOf: (item, _) => item,
                itemBuilder: (_, item, __, ___) => _Row(item, mounts),
                placeholderBuilder: (_, index) => Text('loading $index'),
              ),
            ],
          ),
        ),
      ));
      scroll.jumpTo(0);
      await tester.pump();
      expect(find.text('loading 0'), findsOneWidget);
      expect(tester.getSize(find.text('loading 1')).height, _heightOf(1));

      load.complete(_ids(requests.single.$1, requests.single.$2));
      await tester.pump();
      await tester.pump();
      expect(find.text('loading 0'), findsNothing);
      expect(find.text('row 0'), findsOneWidget);
      await finish(tester, window);
    });

    testWidgets('a failed load is retried, at once on demand', (tester) async {
      bool offline = true;
      final window = await pumpScrolledToEnd(tester, loader: (start, count) {
        return offline
            ? Future<List<int>>.error('offline')
            : Future<List<int>>.value(_ids(start, count));
      });
      scroll.jumpTo(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(requests, hasLength(1));
      expect(window.restoreError, 'offline');
      await tester.pump(const Duration(seconds: 1));
      expect(requests, hasLength(2));

      offline = false;
      window.retryRestore();
      await tester.pump();
      await tester.pump();
      expect(window.restoreError, isNull);
      expect(find.text('row 0'), findsOneWidget);
      await finish(tester, window);
    });

    testWidgets('a refresh discards the range still loading', (tester) async {
      final load = Completer<List<int>>();
      final window =
          await pumpScrolledToEnd(tester, loader: (_, __) => load.future);
      scroll.jumpTo(0);
      await tester.pump();
      window.resetWithItems(_ids(1000, 20));
      load.complete(_ids(requests.first.$1, requests.first.$2));
      await tester.pump();
      await tester.pump();
      expect(window.activeItems, _ids(1000, 20));
      expect(find.text('row 1000'), findsOneWidget);
      await finish(tester, window);
    });

    testWidgets('the list shrinks when its end no longer exists',
        (tester) async {
      final window = await pumpScrolledToEnd(tester,
          loader: (start, count) => Future<List<int>>.value(
              _ids(start, max(0, min(start + count, 190) - start))));
      scroll.jumpTo(0);
      for (int i = 0; i < 10; i++) {
        await tester.pump();
      }
      scroll.jumpTo(scroll.position.maxScrollExtent);
      for (int i = 0; i < 10; i++) {
        await tester.pump();
      }
      expect(window.totalVirtualCount, 190);
      expect(scroll.position.outOfRange, isFalse);
      expect(find.text('row 189'), findsOneWidget);
      await finish(tester, window);
    });

    testWidgets('a large page never evicts items on screen', (tester) async {
      final window = WindowedPaginationController<int>(
        initialItems: _ids(0, 60),
        maxItemsInMemory: 60,
        loadRange: (start, count) async => _ids(start, count),
      );
      await tester.pumpWidget(_windowed(window, scroll, mounts));
      final Map<int, double> before = _visibleRows(tester);
      window.appendPage(_ids(60, 100));
      await tester.pump();
      expect(_visibleRows(tester), before);
      expect(window.activeCount, 60);
      expect(window.totalVirtualCount, 160);
      await finish(tester, window);
    });

    testWidgets('new items at the start do not move the screen',
        (tester) async {
      final window = await pumpScrolledToEnd(tester);
      final Map<int, double> before = _visibleRows(tester);
      window.prependPage(_ids(-10, 10));
      await tester.pump();
      final Map<int, double> after = _visibleRows(tester);
      for (final int id in before.keys) {
        expect(after[id], moreOrLessEquals(before[id]!, epsilon: 0.01));
      }
      expect(window.totalVirtualCount, 210);
      await finish(tester, window);
    });

    testWidgets('a viewport larger than the window does not thrash',
        (tester) async {
      final window = WindowedPaginationController<int>(
        initialItems: _ids(0, 10),
        maxItemsInMemory: 10,
        loadRange: (start, count) async {
          requests.add((start, count));
          return _ids(start, count);
        },
      );
      await tester
          .pumpWidget(_windowed(window, scroll, mounts, itemExtent: 20));
      window.appendPage(_ids(10, 90));
      for (int i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final int settled = requests.length;
      expect(settled, lessThan(5));
      expect(window.activeCount, greaterThanOrEqualTo(30));
      for (int i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(requests.length, settled);
      await finish(tester, window);
    });
  });

  testWidgets('works along a horizontal axis', (tester) async {
    final window = WindowedPaginationController<int>(
      initialItems: _ids(0, 20),
      maxItemsInMemory: 20,
      estimatedItemExtent: 50,
    );
    final scroll = ScrollController();
    await tester.pumpWidget(MaterialApp(
      home: CustomScrollView(
        scrollDirection: Axis.horizontal,
        controller: scroll,
        slivers: <Widget>[
          WindowedSliverList<int>(
            controller: window,
            keyOf: (item, _) => item,
            itemBuilder: (_, item, __, ___) =>
                SizedBox(width: _heightOf(item), child: Text('row $item')),
          ),
        ],
      ),
    ));
    for (int i = 0; i < 6; i++) {
      scroll.jumpTo(min(scroll.offset + 150, scroll.position.maxScrollExtent));
      await tester.pump();
    }
    final double before = tester.getTopLeft(find.text('row 15')).dx;
    window.appendPage(_ids(20, 5));
    await tester.pump();
    expect(tester.getTopLeft(find.text('row 15')).dx, before);
    expect(window.leadingEvictedExtent,
        _ids(0, 5).fold<double>(0, (sum, id) => sum + _heightOf(id)));
    await tester.pumpWidget(const SizedBox());
    scroll.dispose();
    window.dispose();
  });

  test('extent index matches a plain sum', () {
    final random = Random(7);
    final index = WindowExtentIndex(100);
    List<double> plain = List<double>.filled(300, 100);
    for (int step = 0; step < 2000; step++) {
      switch (random.nextInt(40)) {
        case 0:
          final int added = random.nextInt(60);
          index.insertAtFront(added, plain.length);
          plain = <double>[...List<double>.filled(added, 100), ...plain];
        case 1:
          final int count = 100 + random.nextInt(300);
          index.truncate(count);
          plain = List<double>.generate(
              count, (i) => i < plain.length ? plain[i] : 100);
        default:
          final int i = random.nextInt(plain.length);
          plain[i] = random.nextInt(240).toDouble();
          index.record(i, plain[i]);
      }
      final int probe = random.nextInt(plain.length + 1);
      final double offset =
          plain.take(probe).fold(0, (double a, double b) => a + b);
      expect(index.offsetOf(probe), offset);
      final double at = random.nextDouble() * offset;
      int expected = 0;
      double end = plain[0];
      while (expected < plain.length - 1 && end <= at) {
        end += plain[++expected];
      }
      expect(index.indexAt(at, plain.length), expected);
    }
  });
}
