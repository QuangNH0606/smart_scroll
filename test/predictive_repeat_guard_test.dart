import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

Future<void> _advance(WidgetTester tester, [int frames = 60]) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// A feed whose API answers with [pageSize] new rows (0 = empty page).
class _Feed extends StatefulWidget {
  const _Feed({
    required this.pageSize,
    required this.onLoad,
    this.onRefresh,
    this.footer,
  });

  final int pageSize;
  final VoidCallback onLoad;
  final Future<void> Function()? onRefresh;
  final Widget? footer;

  @override
  State<_Feed> createState() => _FeedState();
}

class _FeedState extends State<_Feed> {
  int count = 60;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: SmartScroll.async(
          footer: widget.footer,
          onAsyncRefresh: widget.onRefresh ?? () async {},
          onAsyncLoading: () async {
            widget.onLoad();
            if (widget.pageSize > 0) {
              setState(() => count += widget.pageSize);
            }
            return true;
          },
          child: ListView.builder(
            itemCount: count,
            itemExtent: 50,
            itemBuilder: (_, i) => Text('Row $i'),
          ),
        ),
      ),
    );
  }
}

RefreshController _controllerOf(WidgetTester tester) => tester
    .state<SmartScrollState>(find.byType(SmartScroll))
    .effectiveController;

ScrollPosition _positionOf(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

void main() {
  const both = TargetPlatformVariant(
      <TargetPlatform>{TargetPlatform.iOS, TargetPlatform.android});

  for (final LoadStyle style in LoadStyle.values) {
    testWidgets('empty pages do not cause endless requests at rest ($style)',
        (tester) async {
      int loads = 0;
      await tester.pumpWidget(_Feed(
        pageSize: 0,
        onLoad: () => loads++,
        footer: ClassicFooter(loadStyle: style),
      ));
      await tester.fling(
          find.byType(SmartScroll), const Offset(0, -1500), 4000);
      await _advance(tester, 180);
      final int settled = loads;
      expect(settled, inInclusiveRange(1, 6));

      await _advance(tester, 300);
      expect(loads, settled);
      expect(_controllerOf(tester).footerStatus, LoadStatus.idle);
    }, variant: both);
  }

  testWidgets('one slow drag inside the prefetch zone requests once',
      (tester) async {
    int loads = 0;
    await tester.pumpWidget(_Feed(pageSize: 0, onLoad: () => loads++));
    final position = _positionOf(tester);
    position.jumpTo(position.maxScrollExtent - 190);
    await _advance(tester, 5);
    loads = 0;

    Future<void> drag() async {
      final gesture = await tester.startGesture(const Offset(200, 400));
      for (int i = 0; i < 25; i++) {
        await gesture.moveBy(const Offset(0, -4));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await gesture.up();
      await _advance(tester);
    }

    await drag();
    expect(loads, 1);

    // A new gesture is a fresh request from the user, so it may try again.
    position.jumpTo(position.maxScrollExtent - 190);
    await _advance(tester, 5);
    loads = 0;
    await drag();
    expect(loads, 1);
  }, variant: both);

  testWidgets('one fling keeps prefetching while pages add content',
      (tester) async {
    int loads = 0;
    await tester.pumpWidget(_Feed(pageSize: 10, onLoad: () => loads++));
    final position = _positionOf(tester);
    position.jumpTo(position.maxScrollExtent - 900);
    await _advance(tester, 5);
    loads = 0;
    await tester.fling(find.byType(SmartScroll), const Offset(0, -300), 6000);
    await _advance(tester, 300);
    expect(loads, greaterThan(2));
    expect(position.outOfRange, isFalse);
  }, variant: both);

  testWidgets('mouse wheel can request again after an empty page',
      (tester) async {
    int loads = 0;
    await tester.pumpWidget(_Feed(pageSize: 0, onLoad: () => loads++));
    final position = _positionOf(tester);
    position.jumpTo(position.maxScrollExtent - 150);
    await _advance(tester, 5);
    loads = 0;

    final pointer = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(200, 300));
    for (int i = 1; i <= 2; i++) {
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 20)));
      await _advance(tester);
      expect(loads, i);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('prefetch waits for a running refresh, then works again',
      (tester) async {
    int loads = 0;
    final refresh = Completer<void>();
    await tester.pumpWidget(_Feed(
      pageSize: 0,
      onLoad: () => loads++,
      onRefresh: () => refresh.future,
    ));
    final controller = _controllerOf(tester);
    final position = _positionOf(tester);
    position.jumpTo(position.maxScrollExtent - 190);
    await _advance(tester, 5);
    controller.requestRefresh(needMove: false);
    await _advance(tester, 5);
    loads = 0;

    final gesture = await tester.startGesture(const Offset(200, 400));
    for (int i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -5));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(controller.isRefresh, isTrue);
    expect(loads, 0);

    // Same gesture continues once fresh data arrived.
    refresh.complete();
    await _advance(tester);
    for (int i = 0; i < 5; i++) {
      await gesture.moveBy(const Offset(0, -5));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(loads, 1);
    await gesture.up();
    await _advance(tester);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
