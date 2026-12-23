import 'dart:async';

import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

const _both = TargetPlatformVariant(
    <TargetPlatform>{TargetPlatform.iOS, TargetPlatform.android});

Future<void> _advance(WidgetTester tester, [int frames = 90]) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Widget _app(Widget body) => MaterialApp(home: Scaffold(body: body));

ScrollPosition _positionOf(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

LoadStatus? _footerOf(WidgetTester tester) => tester
    .state<SmartScrollState>(find.byType(SmartScroll))
    .effectiveController
    .footerStatus;

/// A feed of 50px rows. The test viewport is 600px high, so it takes 12 rows
/// (without a footer) to fill it.
class _Feed extends StatefulWidget {
  const _Feed({
    super.key,
    this.initialCount = 3,
    this.pageSize = 3,
    this.maxCount = 1000,
    this.onLoad,
    this.failLoads = false,
    this.footer,
    this.controller,
    this.predictive,
    this.isInitialLoading = false,
    this.hideFooterWhenNotFull = false,
    this.refreshDuration = Duration.zero,
    this.refreshedCount,
    this.appBar = false,
  });

  final int initialCount;
  final int pageSize;
  final int maxCount;
  final ValueChanged<int>? onLoad;
  final bool failLoads;
  final Widget? footer;
  final RefreshController? controller;
  final bool? predictive;
  final bool isInitialLoading;
  final bool hideFooterWhenNotFull;
  final Duration refreshDuration;
  final int? refreshedCount;
  final bool appBar;

  @override
  State<_Feed> createState() => _FeedState();
}

class _FeedState extends State<_Feed> {
  late int count = widget.initialCount;
  int loads = 0;
  int maxParallel = 0;
  int _parallel = 0;

  Future<bool> _load() async {
    loads++;
    widget.onLoad?.call(count);
    _parallel++;
    if (_parallel > maxParallel) maxParallel = _parallel;
    await Future<void>.delayed(const Duration(milliseconds: 40));
    _parallel--;
    if (widget.failLoads) throw StateError('offline');
    if (mounted) {
      setState(
          () => count = (count + widget.pageSize).clamp(0, widget.maxCount));
    }
    return count < widget.maxCount;
  }

  @override
  Widget build(BuildContext context) {
    return _app(RefreshConfiguration(
      hideFooterWhenNotFull: widget.hideFooterWhenNotFull,
      child: SmartScroll.async(
        controller: widget.controller,
        footer: widget.footer,
        enablePredictiveLoading: widget.predictive,
        isInitialLoading: widget.isInitialLoading,
        onAsyncRefresh: () async {
          await Future<void>.delayed(widget.refreshDuration);
          if (mounted) {
            setState(() => count = widget.refreshedCount ?? count);
          }
        },
        onAsyncLoading: _load,
        child: CustomScrollView(
          slivers: [
            if (widget.appBar)
              const SliverAppBar(pinned: true, title: Text('Feed')),
            SliverFixedExtentList(
              itemExtent: 50,
              delegate: SliverChildBuilderDelegate(
                (_, i) => Text('Row $i'),
                childCount: count,
              ),
            ),
          ],
        ),
      ),
    ));
  }
}

_FeedState _feedOf(WidgetTester tester) =>
    tester.state<_FeedState>(find.byType(_Feed));

void main() {
  group('short first page', () {
    for (final LoadStyle style in LoadStyle.values) {
      testWidgets('loads one page at a time until the list scrolls ($style)',
          (tester) async {
        await tester.pumpWidget(_Feed(footer: ClassicFooter(loadStyle: style)));
        await _advance(tester, 200);
        final feed = _feedOf(tester);
        // Rows 3, 6, 9, 12 do not scroll; 15 do.
        expect(feed.count, 15);
        expect(feed.loads, 4);
        expect(feed.maxParallel, 1);
        expect(_positionOf(tester).maxScrollExtent, greaterThan(0));
        expect(_positionOf(tester).pixels, closeTo(0, 0.01));

        await _advance(tester, 200);
        expect(feed.loads, 4);
        expect(_footerOf(tester), LoadStatus.idle);
        expect(tester.takeException(), isNull);
      }, variant: _both);
    }

    testWidgets('stops at the last page', (tester) async {
      await tester.pumpWidget(const _Feed(maxCount: 5));
      await _advance(tester, 200);
      expect(_feedOf(tester).loads, 1);
      expect(_footerOf(tester), LoadStatus.noMore);
    });

    testWidgets('an empty page is not requested again, even while dragging',
        (tester) async {
      await tester.pumpWidget(const _Feed(pageSize: 0));
      await _advance(tester, 200);
      final feed = _feedOf(tester);
      expect(feed.loads, 1);

      // Short pulls down only: these ask for a refresh, not for more items.
      for (int i = 0; i < 4; i++) {
        await tester.drag(find.byType(SmartScroll), const Offset(0, 30));
        await _advance(tester);
      }
      expect(feed.loads, 1);
    }, variant: _both);

    testWidgets('a failed page waits for the user', (tester) async {
      await tester.pumpWidget(const _Feed(failLoads: true));
      await _advance(tester, 300);
      expect(_feedOf(tester).loads, 1);
      expect(_footerOf(tester), LoadStatus.failed);
    });

    testWidgets('an empty list is left alone until items arrive',
        (tester) async {
      await tester.pumpWidget(const _Feed(initialCount: 0, appBar: true));
      await _advance(tester);
      final feed = _feedOf(tester);
      expect(feed.loads, 0);

      // ignore: invalid_use_of_protected_member
      feed.setState(() => feed.count = 4);
      await _advance(tester, 200);
      expect(feed.loads, greaterThan(0));
      expect(_positionOf(tester).maxScrollExtent, greaterThan(0));
    });

    testWidgets('skeleton rows of the initial load do not trigger it',
        (tester) async {
      const key = ValueKey('feed');
      await tester.pumpWidget(const _Feed(key: key, isInitialLoading: true));
      await _advance(tester);
      expect(_feedOf(tester).loads, 0);

      await tester.pumpWidget(const _Feed(key: key));
      await _advance(tester, 200);
      expect(_feedOf(tester).loads, 4);
    });

    testWidgets('waits for the initial refresh, then fills the viewport',
        (tester) async {
      final controller = RefreshController(initialRefresh: true);
      addTearDown(controller.dispose);
      final List<RefreshStatus?> headerAtLoad = [];
      await tester.pumpWidget(_Feed(
        controller: controller,
        refreshDuration: const Duration(milliseconds: 500),
        refreshedCount: 6,
        onLoad: (_) => headerAtLoad.add(controller.headerStatus),
      ));
      await _advance(tester, 400);
      expect(headerAtLoad, hasLength(3));
      expect(headerAtLoad, everyElement(RefreshStatus.idle));
      expect(_feedOf(tester).count, 15);
    }, variant: _both);

    testWidgets('fills again after a refresh shortens the list',
        (tester) async {
      final controller = RefreshController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_Feed(
        controller: controller,
        initialCount: 30,
        refreshedCount: 3,
      ));
      await _advance(tester);
      final feed = _feedOf(tester);
      expect(feed.loads, 0);
      controller.requestRefresh();
      await _advance(tester, 400);
      expect(feed.loads, 4);
      expect(feed.count, 15);
    }, variant: _both);

    testWidgets('fills again when the viewport grows', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(400, 200);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(const _Feed(initialCount: 6));
      await _advance(tester);
      final feed = _feedOf(tester);
      expect(feed.loads, 0);

      tester.view.physicalSize = const Size(400, 800);
      await _advance(tester, 300);
      expect(feed.loads, greaterThan(0));
      expect(_positionOf(tester).maxScrollExtent, greaterThan(0));
    });

    testWidgets('stays off without predictive loading or with a hidden footer',
        (tester) async {
      await tester.pumpWidget(const _Feed(key: ValueKey(1), predictive: false));
      await _advance(tester);
      expect(_feedOf(tester).loads, 0);

      await tester.pumpWidget(
          const _Feed(key: ValueKey(2), hideFooterWhenNotFull: true));
      await _advance(tester);
      expect(_feedOf(tester).loads, 0);
    });
  });

  group('SmartBidirectionalScroll older items', () {
    late List<int> older;
    late int requests;
    late Future<void> Function() onLoadOlder;
    late StateSetter rebuild;

    Future<void> pumpChat(
      WidgetTester tester, {
      int olderCount = 20,
      double? preload,
      bool reverse = false,
    }) async {
      older = List<int>.generate(olderCount, (i) => -i - 1);
      requests = 0;
      await tester.pumpWidget(_app(StatefulBuilder(builder: (_, setState) {
        rebuild = setState;
        Widget row(BuildContext _, int id, int __) =>
            SizedBox(height: 60, child: Text('m$id'));
        Future<void> load() {
          requests++;
          return onLoadOlder();
        }

        final trailing = List<int>.generate(30, (i) => i);
        return preload == null
            ? SmartBidirectionalScroll<int>(
                leadingItems: older,
                trailingItems: trailing,
                reverse: reverse,
                onAsyncLoadOlder: load,
                itemBuilder: row,
              )
            : SmartBidirectionalScroll<int>(
                leadingItems: older,
                trailingItems: trailing,
                reverse: reverse,
                olderPreloadDistance: preload,
                onAsyncLoadOlder: load,
                itemBuilder: row,
              );
      })));
      await tester.pump();
    }

    Future<void> page({int size = 20}) async {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      rebuild(() {
        final int start = older.length;
        older.addAll(List<int>.generate(size, (i) => -(start + i) - 1));
      });
    }

    Future<void> scrollUp(WidgetTester tester, double distance,
        {bool reverse = false}) async {
      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(Scrollable)));
      for (double moved = 0; moved < distance; moved += 20) {
        await gesture.moveBy(Offset(0, reverse ? -20 : 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await _advance(tester, 60);
    }

    for (final bool reverse in [false, true]) {
      testWidgets('load before the oldest item is reached (reverse: $reverse)',
          (tester) async {
        onLoadOlder = page;
        await pumpChat(tester, reverse: reverse);
        await _advance(tester);
        expect(requests, 0);

        // 1200px of history: 400px up is still far from the oldest item.
        await scrollUp(tester, 400, reverse: reverse);
        expect(requests, 0);
        await scrollUp(tester, 500, reverse: reverse);
        expect(requests, 1);
        expect(older, hasLength(40));
        expect(_positionOf(tester).pixels, greaterThan(-1000));
      }, variant: _both);
    }

    testWidgets('new pages do not move what is on screen', (tester) async {
      onLoadOlder = page;
      await pumpChat(tester);
      final position = _positionOf(tester);
      position.jumpTo(-700);
      await tester.pump();
      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(Scrollable)));
      for (int i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(requests, 1);
      final double before = position.pixels;
      final double y = tester.getTopLeft(find.text('m-13')).dy;
      await _advance(tester, 40);
      expect(older, hasLength(40));
      expect(position.pixels, before);
      expect(tester.getTopLeft(find.text('m-13')).dy, y);
      await gesture.up();
      await _advance(tester);
    }, variant: _both);

    testWidgets('a fling keeps loading while history remains', (tester) async {
      onLoadOlder = page;
      await pumpChat(tester);
      for (int i = 0; i < 4; i++) {
        await tester.fling(find.byType(Scrollable), const Offset(0, 300), 4000);
        await _advance(tester, 180);
      }
      expect(requests, greaterThan(1));
      expect(older.length, 20 + requests * 20);
      expect(older.toSet(), hasLength(older.length));
      expect(tester.takeException(), isNull);
    }, variant: _both);

    testWidgets('the end of history is requested once, then only by pulling',
        (tester) async {
      onLoadOlder = () async {};
      await pumpChat(tester, olderCount: 5);
      for (int i = 0; i < 6; i++) {
        await scrollUp(tester, 60);
      }
      expect(requests, 1);

      final position = _positionOf(tester);
      position.jumpTo(position.minScrollExtent);
      await _advance(tester);
      expect(requests, 1);
      await scrollUp(tester, 400);
      expect(requests, 2);
    }, variant: _both);

    testWidgets('a failure is retried by the next drag, not in a loop',
        (tester) async {
      onLoadOlder = () async => throw StateError('offline');
      await pumpChat(tester, olderCount: 5);
      await scrollUp(tester, 200);
      expect(requests, 1);

      onLoadOlder = page;
      await scrollUp(tester, 40);
      expect(requests, 2);
      expect(older, hasLength(25));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the loading pill stays hidden until the edge is visible',
        (tester) async {
      final completer = Completer<void>();
      onLoadOlder = () => completer.future;
      await pumpChat(tester);
      final position = _positionOf(tester);
      await scrollUp(tester, 900);
      expect(requests, 1);
      expect(find.text('Loading history...'), findsNothing);

      position.jumpTo(position.minScrollExtent);
      await tester.pump();
      expect(find.text('Loading history...'), findsOneWidget);
      completer.complete();
      await _advance(tester);
      expect(find.text('Loading history...'), findsNothing);
    });

    testWidgets('a distance of zero keeps pull-only loading', (tester) async {
      onLoadOlder = page;
      await pumpChat(tester, olderCount: 5, preload: 0);
      final position = _positionOf(tester);
      await scrollUp(tester, 280);
      position.jumpTo(position.minScrollExtent);
      await _advance(tester);
      expect(requests, 0);
      await scrollUp(tester, 400);
      expect(requests, 1);
    });

    testWidgets('a page arriving while the edge springs back is safe',
        (tester) async {
      final completer = Completer<void>();
      onLoadOlder = () => completer.future;
      await pumpChat(tester, olderCount: 5);
      final position = _positionOf(tester);
      await scrollUp(tester, 60);
      expect(requests, 1);
      completer.completeError(StateError('offline'));
      await _advance(tester);

      // Pull past the edge, then insert the page as it starts to spring back.
      onLoadOlder = () async {};
      position.jumpTo(position.minScrollExtent);
      await tester.pump();
      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(Scrollable)));
      for (int i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.moveBy(const Offset(0, 1));
      await tester.pump(const Duration(milliseconds: 400));
      // Released without speed, so the new page ends the spring back at once.
      await gesture.up();
      expect(position.pixels, lessThan(position.minScrollExtent));
      rebuild(() => older.addAll(List<int>.generate(20, (i) => -100 - i)));
      await tester.pump(const Duration(milliseconds: 500));
      expect(tester.takeException(), isNull);
      await _advance(tester);
      expect(position.outOfRange, isFalse);
      expect(tester.takeException(), isNull);
    }, variant: _both);

    testWidgets('a load right after another is not cut short', (tester) async {
      onLoadOlder = () => page(size: 2);
      await pumpChat(tester, olderCount: 5);
      final position = _positionOf(tester);
      final gesture =
          await tester.startGesture(tester.getCenter(find.byType(Scrollable)));
      for (int i = 0; i < 60; i++) {
        await gesture.moveBy(const Offset(0, 4));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await _advance(tester);
      expect(requests, greaterThan(1));
      // One request at a time, and each of them delivered its page.
      expect(older, hasLength(5 + requests * 2));
      expect(position.outOfRange, isFalse);
    });
  });
}
