import 'package:flutter/cupertino.dart' show CupertinoSliverNavigationBar;
import 'package:flutter/material.dart' hide RefreshIndicator;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

final TargetPlatformVariant _ios =
    TargetPlatformVariant.only(TargetPlatform.iOS);
const Key _centerKey = ValueKey<String>('center');

Widget _list({int count = 40, Key? key, String prefix = 'item'}) => SliverList(
      key: key,
      delegate: SliverChildBuilderDelegate(
        (_, int i) => SizedBox(height: 50, child: Text('$prefix $i')),
        childCount: count,
      ),
    );

const Widget _banner =
    SliverToBoxAdapter(child: SizedBox(height: 100, child: Text('banner')));

Widget _bar({bool pinned = true}) =>
    SliverAppBar(title: const Text('bar'), pinned: pinned, primary: false);

class _PinnedDelegate extends SliverPersistentHeaderDelegate {
  @override
  double get minExtent => 56;
  @override
  double get maxExtent => 56;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      const SizedBox.expand(child: Text('bar'));
  @override
  bool shouldRebuild(_PinnedDelegate oldDelegate) => false;
}

class _WrappedBar extends StatelessWidget {
  const _WrappedBar();
  @override
  Widget build(BuildContext context) => _bar();
}

Future<void> _frames(WidgetTester t, [int n = 60]) async {
  for (int i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 16));
  }
}

Future<TestGesture> _drag(WidgetTester t,
    {Offset step = const Offset(0, 12)}) async {
  final TestGesture g = await t.startGesture(const Offset(400, 300));
  for (int i = 0; i < 20; i++) {
    await g.moveBy(step);
    await t.pump(const Duration(milliseconds: 16));
  }
  return g;
}

Future<void> _pump(WidgetTester t, Widget child) =>
    t.pumpWidget(MaterialApp(home: Scaffold(body: child)));

double _top(WidgetTester t, String text) => t.getTopLeft(find.text(text)).dy;

/// Where the header content is on screen.
Rect _header(WidgetTester t, Type type) => t.getRect(find
    .descendant(of: find.byType(type), matching: find.byType(RepaintBoundary))
    .first);

void main() {
  late RefreshController controller;
  late int calls;
  setUp(() {
    controller = RefreshController();
    calls = 0;
  });
  tearDown(() => controller.dispose());

  /// Pulls twice, and checks that the header closes completely in between.
  Future<void> expectFullCycles(WidgetTester t, String first) async {
    final double rest = _top(t, first);
    for (int i = 1; i <= 2; i++) {
      final TestGesture g = await _drag(t);
      expect(controller.headerStatus, RefreshStatus.canRefresh);
      await g.up();
      await _frames(t);
      expect(calls, i);
      expect(controller.headerStatus, RefreshStatus.refreshing);
      controller.refreshCompleted();
      await _frames(t, 120);
      expect(controller.headerStatus, RefreshStatus.idle);
      expect(_top(t, first), moreOrLessEquals(rest, epsilon: 0.5));
    }
    expect(t.takeException(), isNull);
  }

  group('child together with slivers', () {
    Widget build(Widget header, {Widget first = _banner}) => SmartScroll(
          controller: controller,
          header: header,
          enablePullUp: true,
          onRefresh: () => calls++,
          slivers: <Widget>[first],
          child: ListView.builder(
            itemExtent: 50,
            itemCount: 40,
            itemBuilder: (_, int i) => Text('item $i'),
          ),
        );

    testWidgets('header opens above all of it', variant: _ios, (t) async {
      await _pump(t, build(const ClassicHeader()));
      final TestGesture g = await _drag(t);
      final Rect header = _header(t, ClassicHeader);
      expect(header.height, greaterThan(0));
      expect(header.top, greaterThanOrEqualTo(0));
      expect(header.bottom, moreOrLessEquals(_top(t, 'banner'), epsilon: 1));
      expect(_top(t, 'item 0') - _top(t, 'banner'),
          moreOrLessEquals(100, epsilon: 0.5));
      await g.up();
      await _frames(t);
      controller.refreshCompleted();
      await _frames(t, 120);
      calls = 0;
      await expectFullCycles(t, 'banner');
    });

    testWidgets('a floating header moves nothing', variant: _ios, (t) async {
      await _pump(t, build(const MaterialClassicHeader()));
      final TestGesture g = await _drag(t);
      expect(_top(t, 'banner'), 0);
      expect(_top(t, 'item 0'), 100);
      await g.up();
      await _frames(t);
    });

    testWidgets('a pinned bar stays at the top', variant: _ios, (t) async {
      await _pump(t, build(const ClassicHeader(), first: _bar()));
      final TestGesture g = await _drag(t);
      expect(t.getRect(find.byType(AppBar)).top, 0);
      expect(_top(t, 'item 0'), greaterThan(56 + 60));
      await g.up();
      await _frames(t);
    });

    testWidgets('the footer is last and there is one of each', (t) async {
      await _pump(t, build(const ClassicHeader()));
      final List<Widget> slivers =
          t.widget<CustomScrollView>(find.byType(CustomScrollView)).slivers;
      expect(slivers.first, isA<ClassicHeader>());
      expect(slivers[1], _banner);
      expect(slivers.whereType<LoadIndicator>(), hasLength(1));
      expect(slivers.last, isA<LoadIndicator>());
      expect(slivers, hasLength(4));
    });
  });

  group('first-page states', () {
    for (final (String name, bool loading, bool empty, Object? error)
        in <(String, bool, bool, Object?)>[
      ('loading', true, false, null),
      ('empty', false, true, null),
      ('error', false, false, 'offline'),
    ]) {
      for (final bool pinned in <bool>[true, false]) {
        testWidgets('$name keeps the app bar (pinned: $pinned)', (t) async {
          await _pump(
            t,
            SmartScroll(
              controller: controller,
              header: const ClassicHeader(),
              isInitialLoading: loading,
              isEmpty: empty,
              initialError: error,
              initialLoadingBuilder: (_) => const Text('state'),
              emptyBuilder: (_) => const Text('state'),
              initialErrorBuilder: (_, __) => const Text('state'),
              slivers: <Widget>[_bar(pinned: pinned), _banner, _list()],
            ),
          );
          expect(find.text('bar'), findsOneWidget);
          expect(find.text('state'), findsOneWidget);
          expect(find.text('banner'), findsNothing);
          expect(find.text('item 0'), findsNothing);
          expect(
              t
                  .state<ScrollableState>(find.byType(Scrollable))
                  .position
                  .maxScrollExtent,
              0);
        });
      }
    }

    testWidgets('empty can still be refreshed below the bar', variant: _ios,
        (t) async {
      await _pump(
        t,
        SmartScroll(
          controller: controller,
          header: const ClassicHeader(),
          isEmpty: true,
          emptyBuilder: (_) => const Text('state'),
          onRefresh: () => calls++,
          child: CustomScrollView(slivers: <Widget>[_bar(), _list()]),
        ),
      );
      final TestGesture g = await _drag(t);
      expect(t.getRect(find.byType(AppBar)).top, 0);
      await g.up();
      await _frames(t);
      controller.refreshCompleted();
      await _frames(t, 120);
      calls = 0;
      await expectFullCycles(t, 'state');
    });

    testWidgets('a center in the replaced content is ignored', (t) async {
      await _pump(
        t,
        SmartScroll(
          controller: controller,
          isEmpty: true,
          emptyBuilder: (_) => const Text('state'),
          child: CustomScrollView(
              center: _centerKey,
              slivers: <Widget>[_banner, _list(key: _centerKey)]),
        ),
      );
      expect(t.takeException(), isNull);
      expect(find.text('state'), findsOneWidget);
    });
  });

  group('pinned bars', () {
    final Map<String, (List<Widget>, int?)> cases =
        <String, (List<Widget>, int?)>{
      'SliverAppBar': (<Widget>[_bar(), _list()], null),
      'SliverPersistentHeader': (
        <Widget>[
          SliverPersistentHeader(pinned: true, delegate: _PinnedDelegate()),
          _list(),
        ],
        null
      ),
      'wrapped with leadingSliverCount': (
        <Widget>[const _WrappedBar(), _list()],
        1
      ),
    };
    cases.forEach((String name, (List<Widget>, int?) value) {
      testWidgets('$name stays while the header opens below', variant: _ios,
          (t) async {
        await _pump(
          t,
          SmartScroll(
            controller: controller,
            header: const ClassicHeader(),
            onRefresh: () => calls++,
            leadingSliverCount: value.$2,
            slivers: value.$1,
          ),
        );
        final double rest = _top(t, 'bar');
        final TestGesture g = await _drag(t);
        expect(_top(t, 'bar'), rest);
        expect(_header(t, ClassicHeader).bottom,
            moreOrLessEquals(_top(t, 'item 0'), epsilon: 1));
        await g.up();
        await _frames(t);
        expect(_top(t, 'bar'), rest);
        expect(_top(t, 'item 0'), moreOrLessEquals(56 + 60, epsilon: 1));
      });
    });

    testWidgets('leadingSliverCount keeps a wrapped bar when empty', (t) async {
      await _pump(
        t,
        SmartScroll(
          controller: controller,
          leadingSliverCount: 1,
          isEmpty: true,
          emptyBuilder: (_) => const Text('state'),
          slivers: <Widget>[const _WrappedBar(), _list()],
        ),
      );
      expect(find.text('bar'), findsOneWidget);
      expect(find.text('item 0'), findsNothing);
    });

    testWidgets('leadingSliverCount may exceed the slivers', (t) async {
      await _pump(
        t,
        SmartScroll(
          controller: controller,
          leadingSliverCount: 5,
          slivers: const <Widget>[
            CupertinoSliverNavigationBar(largeTitle: Text('bar'))
          ],
        ),
      );
      expect(t.takeException(), isNull);
    });
  });

  group('CustomScrollView.center', () {
    Widget build(Widget header,
            {bool reverse = false,
            Axis axis = Axis.vertical,
            double anchor = 0,
            bool pullUp = false,
            int count = 40}) =>
        SmartScroll(
          controller: controller,
          header: header,
          enablePullUp: pullUp,
          onRefresh: () => calls++,
          child: CustomScrollView(
            center: _centerKey,
            anchor: anchor,
            reverse: reverse,
            scrollDirection: axis,
            slivers: <Widget>[
              const SliverToBoxAdapter(
                child: SizedBox.square(dimension: 100, child: Text('banner')),
              ),
              axis == Axis.vertical
                  ? _list(key: _centerKey, count: count)
                  : const SliverToBoxAdapter(
                      key: _centerKey,
                      child: SizedBox(width: 3000, child: Text('item 0'))),
            ],
          ),
        );

    testWidgets('starts at the center, header beyond the first sliver',
        variant: _ios, (t) async {
      await _pump(t, build(const ClassicHeader()));
      expect(controller.position!.pixels, 0);
      expect(controller.position!.minScrollExtent, -100);
      expect(_top(t, 'item 0'), 0);

      // Scrolling back over content before the center is not a pull.
      controller.position!.jumpTo(-90);
      await t.pump();
      expect(controller.headerStatus, RefreshStatus.idle);
      controller.position!.jumpTo(-100);
      await t.pump();
      expect(_top(t, 'banner'), 0);

      final TestGesture g = await _drag(t);
      final Rect header = _header(t, ClassicHeader);
      expect(header.height, greaterThan(0));
      expect(header.top, greaterThanOrEqualTo(0));
      expect(header.bottom, moreOrLessEquals(_top(t, 'banner'), epsilon: 1));
      await g.up();
      await _frames(t);
      expect(_top(t, 'banner'), moreOrLessEquals(60, epsilon: 1));
      controller.refreshCompleted();
      await _frames(t, 120);
      expect(_top(t, 'banner'), moreOrLessEquals(0, epsilon: 0.5));
      calls = 0;
      await expectFullCycles(t, 'banner');
    });

    final Map<String, Widget> headers = <String, Widget>{
      'ClassicHeader': const ClassicHeader(),
      'WaterDropHeader': const WaterDropHeader(),
      'MaterialClassicHeader': const MaterialClassicHeader(),
      'Behind': const ClassicHeader(refreshStyle: RefreshStyle.Behind),
    };
    headers.forEach((String name, Widget header) {
      testWidgets('$name completes and closes', variant: _ios, (t) async {
        await _pump(t, build(header, pullUp: true));
        controller.position!.jumpTo(-100);
        await t.pump();
        await expectFullCycles(t, 'banner');
      });
    });

    testWidgets('a floating header shows at the top', variant: _ios, (t) async {
      await _pump(t, build(const MaterialClassicHeader()));
      controller.position!.jumpTo(-100);
      await t.pump();
      final TestGesture g = await _drag(t);
      expect(_top(t, 'banner'), 0);
      await g.up();
      await _frames(t);
      final Rect spinner = t.getRect(find.byType(RefreshProgressIndicator));
      expect(spinner.top, inInclusiveRange(0, 60));
      expect(spinner.height, greaterThan(20));
      expect(_top(t, 'banner'), 0);
      controller.refreshCompleted();
      await _frames(t, 120);
    });

    testWidgets('reverse', variant: _ios, (t) async {
      await _pump(t, build(const ClassicHeader(), reverse: true));
      controller.position!.jumpTo(-100);
      await t.pump();
      final double rest = _top(t, 'banner');
      final TestGesture g = await _drag(t, step: const Offset(0, -12));
      expect(controller.headerStatus, RefreshStatus.canRefresh);
      final Rect header = _header(t, ClassicHeader);
      expect(header.bottom, lessThanOrEqualTo(600.5));
      await g.up();
      await _frames(t);
      expect(calls, 1);
      controller.refreshCompleted();
      await _frames(t, 120);
      expect(controller.headerStatus, RefreshStatus.idle);
      expect(_top(t, 'banner'), moreOrLessEquals(rest, epsilon: 0.5));
      expect(t.takeException(), isNull);
    });

    testWidgets('horizontal', variant: _ios, (t) async {
      await _pump(t, build(const ClassicHeader(), axis: Axis.horizontal));
      controller.position!.jumpTo(-100);
      await t.pump();
      final TestGesture g = await _drag(t, step: const Offset(12, 0));
      expect(controller.headerStatus, RefreshStatus.canRefresh);
      await g.up();
      await _frames(t);
      expect(calls, 1);
      controller.refreshCompleted();
      await _frames(t, 120);
      expect(controller.headerStatus, RefreshStatus.idle);
      expect(t.getTopLeft(find.text('banner')).dx,
          moreOrLessEquals(0, epsilon: 0.5));
    });

    testWidgets('anchor', variant: _ios, (t) async {
      await _pump(t, build(const ClassicHeader(), anchor: 0.5));
      expect(_top(t, 'item 0'), 300);
      await expectFullCycles(t, 'item 0');
    });

    testWidgets('requestRefresh opens at the start', variant: _ios, (t) async {
      await _pump(t, build(const ClassicHeader()));
      controller.requestRefresh();
      await _frames(t);
      expect(calls, 1);
      expect(controller.headerStatus, RefreshStatus.refreshing);
      controller.refreshCompleted();
      await _frames(t, 120);
      expect(controller.headerStatus, RefreshStatus.idle);
      expect(_top(t, 'banner'), moreOrLessEquals(0, epsilon: 0.5));
    });

    testWidgets('center as the first sliver', variant: _ios, (t) async {
      await _pump(
        t,
        SmartScroll(
          controller: controller,
          header: const ClassicHeader(),
          onRefresh: () => calls++,
          child: CustomScrollView(
              center: _centerKey, slivers: <Widget>[_list(key: _centerKey)]),
        ),
      );
      await expectFullCycles(t, 'item 0');
    });
  });

  testWidgets('settings of a child CustomScrollView are kept', (t) async {
    final ScrollBehavior behavior =
        const ScrollBehavior().copyWith(scrollbars: false);
    await _pump(
      t,
      SmartScroll(
        controller: controller,
        child: CustomScrollView(
          scrollBehavior: behavior,
          hitTestBehavior: HitTestBehavior.deferToChild,
          slivers: <Widget>[_list()],
        ),
      ),
    );
    final CustomScrollView view = t.widget(find.byType(CustomScrollView));
    expect(view.scrollBehavior, same(behavior));
    expect(view.hitTestBehavior, HitTestBehavior.deferToChild);
  });
}
