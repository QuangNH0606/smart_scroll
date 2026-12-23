// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

import 'dart:async';

import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

const _both = TargetPlatformVariant(
    <TargetPlatform>{TargetPlatform.iOS, TargetPlatform.android});

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

ListView _list([int count = 40]) => ListView.builder(
      itemCount: count,
      itemExtent: 50,
      itemBuilder: (_, i) => Text('Row $i'),
    );

ScrollPosition _positionOf(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

RefreshController _controllerOf(WidgetTester tester) => tester
    .state<SmartScrollState>(find.byType(SmartScroll))
    .effectiveController;

Future<void> _advance(WidgetTester tester, [int frames = 80]) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _move(
    WidgetTester tester, TestGesture gesture, double dy, int steps) async {
  for (int i = 0; i < steps; i++) {
    await gesture.moveBy(Offset(0, dy));
    await tester.pump(const Duration(milliseconds: 8));
  }
}

Future<void> _pull(WidgetTester tester) async {
  final gesture = await tester.startGesture(const Offset(200, 150));
  await _move(tester, gesture, 20, 15);
  await gesture.up();
  await _advance(tester);
}

final Map<String, Widget Function()> _headers = <String, Widget Function()>{
  'ClassicHeader': () => const ClassicHeader(),
  'MaterialClassicHeader': () => const MaterialClassicHeader(),
  'PlatformHeader': () => PlatformHeader(),
  'WaterDropHeader': () => const WaterDropHeader(),
};

void main() {
  group('A held drag survives completion', () {
    _headers.forEach((name, header) {
      testWidgets('$name keeps following the finger after refresh completes',
          (tester) async {
        int refreshes = 0;
        final controller = RefreshController();
        await tester.pumpWidget(_app(SmartScroll(
          controller: controller,
          header: header(),
          onRefresh: () => refreshes++,
          child: _list(),
        )));
        controller.requestRefresh(needMove: false);
        await _advance(tester, 30);

        final position = _positionOf(tester);
        final gesture = await tester.startGesture(const Offset(200, 150));
        await _move(tester, gesture, 15, 14);
        expect(position.activity, isA<DragScrollActivity>());
        final activity = position.activity;
        final double rowBefore = tester.getTopLeft(find.text('Row 2')).dy;

        controller.refreshCompleted();
        await _advance(tester);
        expect(position.activity, same(activity));
        expect(tester.getTopLeft(find.text('Row 2')).dy,
            moreOrLessEquals(rowBefore, epsilon: 0.5));

        // Wiggling the same finger must not arm a second refresh.
        await _move(tester, gesture, 1, 3);
        expect(controller.headerStatus, RefreshStatus.completed);

        await _move(tester, gesture, -20, 20);
        expect(position.pixels, greaterThan(50));
        expect(controller.headerStatus, RefreshStatus.idle);
        await gesture.up();
        await _advance(tester);
        expect(refreshes, 1);

        // The next pull works normally.
        position.jumpTo(0);
        await _advance(tester, 5);
        await _pull(tester);
        expect(refreshes, 2);
        controller.refreshCompleted();
        await _advance(tester);
        expect(controller.headerStatus, RefreshStatus.idle);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      }, variant: _both);

      testWidgets('$name settles smoothly when released after completion',
          (tester) async {
        int refreshes = 0;
        final controller = RefreshController();
        await tester.pumpWidget(_app(SmartScroll(
          controller: controller,
          header: header(),
          onRefresh: () => refreshes++,
          child: _list(),
        )));
        controller.requestRefresh(needMove: false);
        await _advance(tester, 30);
        final gesture = await tester.startGesture(const Offset(200, 150));
        await _move(tester, gesture, 15, 14);
        controller.refreshCompleted();
        await _advance(tester);
        await tester.pump(const Duration(milliseconds: 300));
        await gesture.up();
        double previous = tester.getTopLeft(find.text('Row 2')).dy;
        double biggestStep = 0;
        for (int i = 0; i < 150; i++) {
          await tester.pump(const Duration(milliseconds: 8));
          final double y = tester.getTopLeft(find.text('Row 2')).dy;
          biggestStep = biggestStep > (y - previous).abs()
              ? biggestStep
              : (y - previous).abs();
          previous = y;
        }
        expect(biggestStep, lessThan(12));
        expect(_positionOf(tester).pixels, 0);
        expect(controller.headerStatus, RefreshStatus.idle);
        expect(refreshes, 1);
        await tester.pumpWidget(const SizedBox());
        controller.dispose();
      }, variant: _both);
    });

    testWidgets('load completion does not steal an overscrolled drag',
        (tester) async {
      final controller = RefreshController();
      await tester.pumpWidget(_app(SmartScroll(
        controller: controller,
        enablePullUp: true,
        onLoading: () {},
        child: _list(),
      )));
      final position = _positionOf(tester);
      position.jumpTo(position.maxScrollExtent);
      controller.requestLoading(needMove: false);
      await _advance(tester, 5);
      final gesture = await tester.startGesture(const Offset(200, 400));
      await _move(tester, gesture, -15, 10);
      expect(position.outOfRange, isTrue);
      final activity = position.activity;
      controller.loadComplete();
      await _advance(tester);
      expect(position.activity, same(activity));
      await _move(tester, gesture, 20, 15);
      expect(position.pixels, lessThan(position.maxScrollExtent - 50));
      await gesture.up();
      await _advance(tester);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('Refreshing again while the previous one is closing', () {
    _headers.forEach((name, header) {
      for (final bool needMove in <bool>[true, false]) {
        testWidgets('$name keeps the second refresh (needMove: $needMove)',
            (tester) async {
          int refreshes = 0;
          final second = Completer<void>();
          await tester.pumpWidget(_app(SmartScroll.async(
            header: header(),
            onAsyncRefresh: () {
              refreshes++;
              return refreshes == 1 ? Future<void>.value() : second.future;
            },
            child: _list(),
          )));
          final controller = _controllerOf(tester);
          controller.requestRefresh(needMove: false);
          await _advance(tester, 3);
          expect(controller.headerStatus, RefreshStatus.completed);

          controller.requestRefresh(needMove: needMove);
          await _advance(tester, 120);
          expect(refreshes, 2);
          expect(controller.headerStatus, RefreshStatus.refreshing);
          expect(controller.headerIndicatorState!.floating, isTrue);
          // The exit animation of the first refresh must not hide the spinner.
          for (final fade in tester.widgetList<FadeTransition>(find.descendant(
              of: find.byWidgetPredicate((w) => w is RefreshIndicator),
              matching: find.byType(FadeTransition)))) {
            expect(fade.opacity.value, 1.0);
          }
          for (final scale in tester.widgetList<ScaleTransition>(
              find.descendant(
                  of: find.byWidgetPredicate((w) => w is RefreshIndicator),
                  matching: find.byType(ScaleTransition)))) {
            expect(scale.scale.value, 1.0);
          }

          second.complete();
          await _advance(tester);
          expect(controller.headerStatus, RefreshStatus.idle);
          expect(controller.headerIndicatorState!.floating, isFalse);
        }, variant: _both);
      }
    });
  });

  group('Replacing the controller', () {
    for (final bool constHeader in <bool>[true, false]) {
      testWidgets('gestures and requests reach it (const: $constHeader)',
          (tester) async {
        int refreshes = 0;
        int loads = 0;
        final first = RefreshController();
        final second = RefreshController();
        Widget build(RefreshController controller) => _app(SmartScroll(
              controller: controller,
              enablePullUp: true,
              header: constHeader
                  ? const ClassicHeader()
                  // ignore: prefer_const_constructors
                  : ClassicHeader(),
              onRefresh: () => refreshes++,
              onLoading: () => loads++,
              child: _list(),
            ));
        await tester.pumpWidget(build(first));
        _positionOf(tester).jumpTo(120);
        await tester.pumpWidget(build(second));
        first.dispose();
        expect(_positionOf(tester).pixels, 120);
        expect(second.position, same(_positionOf(tester)));

        _positionOf(tester).jumpTo(0);
        await _advance(tester, 5);
        await _pull(tester);
        expect(refreshes, 1);
        second.refreshCompleted();
        await _advance(tester);
        second.requestRefresh();
        await _advance(tester);
        expect(refreshes, 2);
        second.refreshCompleted();
        await _advance(tester);
        second.requestLoading();
        await _advance(tester);
        expect(loads, 1);
        second.loadComplete();
        await _advance(tester);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        second.dispose();
      }, variant: _both);
    }

    testWidgets('an async refresh in flight completes on the new controller',
        (tester) async {
      final refresh = Completer<void>();
      final second = RefreshController();
      Widget build(RefreshController? controller) => _app(SmartScroll.async(
            controller: controller,
            onAsyncRefresh: () => refresh.future,
            child: _list(),
          ));
      await tester.pumpWidget(build(null));
      _controllerOf(tester).requestRefresh(needMove: false);
      await _advance(tester, 3);
      await tester.pumpWidget(build(second));
      await _advance(tester, 3);
      expect(second.headerStatus, RefreshStatus.refreshing);
      refresh.complete();
      await _advance(tester);
      expect(second.headerStatus, RefreshStatus.idle);
      await tester.pumpWidget(const SizedBox());
      second.dispose();
    });

    testWidgets('swapping during requestRefresh never locks dragging',
        (tester) async {
      final first = RefreshController();
      final second = RefreshController();
      Widget build(RefreshController controller) =>
          _app(SmartScroll(controller: controller, child: _list()));
      await tester.pumpWidget(build(first));
      _positionOf(tester).jumpTo(600);
      first.requestRefresh();
      await _advance(tester, 8);
      expect(first.headerStatus, RefreshStatus.idle);
      await tester.pumpWidget(build(second));
      await _advance(tester);
      expect(second.headerIndicatorState!.floating, isFalse);
      await tester.drag(find.byType(SmartScroll), const Offset(0, -200));
      await _advance(tester);
      expect(_positionOf(tester).pixels, greaterThan(100));
      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });
  });

  testWidgets('swapping while a restarted refresh is pending closes the header',
      (tester) async {
    final first = RefreshController();
    final second = RefreshController();
    Widget build(RefreshController controller) =>
        _app(SmartScroll(controller: controller, child: _list()));
    await tester.pumpWidget(build(first));
    _positionOf(tester).jumpTo(600);
    first.requestRefresh(needMove: false);
    await _advance(tester, 3);
    first.refreshCompleted();
    await _advance(tester, 2);
    first.requestRefresh();
    await _advance(tester, 6);
    expect(first.headerStatus, RefreshStatus.completed);
    await tester.pumpWidget(build(second));
    await _advance(tester);
    expect(second.headerStatus, RefreshStatus.idle);
    expect(second.headerIndicatorState!.floating, isFalse);
    await tester.pumpWidget(const SizedBox());
    first.dispose();
    second.dispose();
  }, variant: _both);

  for (final bool interruptedByRefresh in <bool>[false, true]) {
    testWidgets(
        'swapping in the frame a load settles keeps its result '
        '(interruptedByRefresh: $interruptedByRefresh)', (tester) async {
      final load = Completer<bool>();
      final refresh = Completer<void>();
      final first = RefreshController();
      final second = RefreshController();
      Widget build(RefreshController controller) => _app(SmartScroll.async(
            controller: controller,
            onAsyncRefresh: () => refresh.future,
            onAsyncLoading: () => load.future,
            child: _list(),
          ));
      await tester.pumpWidget(build(first));
      first.requestLoading(needMove: false);
      await _advance(tester, 3);
      expect(first.isLoading, isTrue);
      if (interruptedByRefresh) {
        first.requestRefresh(needMove: false);
        await _advance(tester, 3);
        refresh.complete();
      } else {
        load.complete(false);
      }
      // Let the handler finish without producing a frame, then swap.
      await tester.idle();
      await tester.pumpWidget(build(second));
      await _advance(tester);
      expect(second.footerStatus,
          interruptedByRefresh ? LoadStatus.idle : LoadStatus.noMore);
      await tester.pumpWidget(const SizedBox());
      first.dispose();
      second.dispose();
    });
  }

  testWidgets('a drag cancelled during layout cannot freeze the footer',
      (tester) async {
    int loads = 0;
    final controller = RefreshController();
    await tester.pumpWidget(_app(SmartScroll(
      controller: controller,
      enablePullUp: true,
      onLoading: () {
        loads++;
        controller.loadComplete();
      },
      child: _list(),
    )));
    final position = _positionOf(tester);
    position.jumpTo(position.maxScrollExtent - 40);
    await _advance(tester, 5);
    final gesture = await tester.startGesture(const Offset(200, 500));
    await _move(tester, gesture, -15, 6);
    final int before = loads;
    // Locks dragging for its scroll animation, which cancels the held drag.
    controller.requestRefresh();
    await _advance(tester, 3);
    expect(tester.takeException(), isNull);
    await gesture.up();
    await _advance(tester);
    controller.refreshCompleted();
    await _advance(tester);
    expect(loads, greaterThan(before));

    // The footer still follows the live scroll position.
    final int settled = loads;
    controller.requestLoading();
    await _advance(tester);
    expect(tester.takeException(), isNull);
    expect(loads, greaterThan(settled));
    expect(controller.footerStatus, LoadStatus.idle);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  }, variant: _both);

  group('Rubber band is independent of event rate', () {
    for (final double start in <double>[0, 30]) {
      testWidgets('pulling 130px from pixels=$start', (tester) async {
        final results = <double>[];
        for (final int events in <int>[1, 10, 50]) {
          final controller = RefreshController();
          await tester.pumpWidget(_app(SmartScroll(
            key: UniqueKey(),
            controller: controller,
            header: const ClassicHeader(),
            child: _list(),
          )));
          final gesture = await tester.startGesture(const Offset(200, 100));
          await gesture.moveBy(const Offset(0, 25));
          _positionOf(tester).correctPixels(start);
          for (int i = 0; i < events; i++) {
            await gesture.moveBy(Offset(0, 130 / events));
          }
          results.add(_positionOf(tester).pixels);
          await gesture.up();
          await _advance(tester);
          await tester.pumpWidget(const SizedBox());
          controller.dispose();
        }
        final double expected = -RubberBandMath.computeRubberBandOffset(
            rawOffset: 130 - start, dimension: 600);
        for (final double result in results) {
          expect(result, moreOrLessEquals(expected, epsilon: 0.01));
        }
      }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
    }

    testWidgets('Android stretch still receives the full drag at a hard edge',
        (tester) async {
      final controller = RefreshController();
      double overscroll = 0;
      await tester.pumpWidget(_app(NotificationListener<OverscrollNotification>(
        onNotification: (n) {
          overscroll += n.overscroll;
          return false;
        },
        child: SmartScroll(
          controller: controller,
          enablePullUp: true,
          child: _list(),
        ),
      )));
      final position = _positionOf(tester);
      final gesture = await tester.startGesture(const Offset(200, 500));
      await gesture.moveBy(const Offset(0, -25));
      position.correctPixels(position.maxScrollExtent);
      for (int i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(0, -10));
      }
      expect(position.pixels, position.maxScrollExtent);
      expect(overscroll, moreOrLessEquals(100, epsilon: 0.01));
      await gesture.up();
      await _advance(tester);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  });
}
