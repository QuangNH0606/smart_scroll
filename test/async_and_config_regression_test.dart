// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

ListView _list(int count) => ListView.builder(
      itemCount: count,
      itemExtent: 50,
      itemBuilder: (_, i) => Text('Row $i'),
    );

RefreshController _controllerOf(WidgetTester tester) => tester
    .state<SmartScrollState>(find.byType(SmartScroll))
    .effectiveController;

ScrollPosition _positionOf(WidgetTester tester) =>
    tester.state<ScrollableState>(find.byType(Scrollable).first).position;

/// Advances frames without `pumpAndSettle`, which never returns while a
/// loading spinner is on screen.
Future<void> _advance(WidgetTester tester, [int frames = 80]) async {
  for (int i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _flingToEnd(WidgetTester tester) async {
  await tester.fling(find.byType(SmartScroll), const Offset(0, -1500), 4000);
  await _advance(tester, 200);
}

void main() {
  group('SmartScroll.async footer after refresh', () {
    testWidgets('a successful refresh makes an exhausted list loadable again',
        (tester) async {
      int loads = 0;
      await tester.pumpWidget(_app(SmartScroll.async(
        onAsyncRefresh: () async {},
        onAsyncLoading: () async {
          loads++;
          return false;
        },
        child: _list(30),
      )));
      final controller = _controllerOf(tester);

      controller.requestLoading(needMove: false);
      await _advance(tester);
      expect(controller.footerStatus, LoadStatus.noMore);
      expect(loads, 1);

      controller.requestRefresh(needMove: false);
      await _advance(tester);
      expect(controller.headerStatus, RefreshStatus.idle);
      expect(controller.footerStatus, LoadStatus.idle);

      await _flingToEnd(tester);
      expect(loads, 2);
    });

    testWidgets('a failed refresh keeps noMore', (tester) async {
      await tester.pumpWidget(_app(SmartScroll.async(
        onAsyncRefresh: () async => throw StateError('offline'),
        onAsyncLoading: () async => false,
        child: _list(30),
      )));
      final controller = _controllerOf(tester);
      controller.requestLoading(needMove: false);
      await _advance(tester);
      controller.requestRefresh(needMove: false);
      await _advance(tester);
      expect(controller.footerStatus, LoadStatus.noMore);
    });

    testWidgets('loadNoData called inside onAsyncRefresh is respected',
        (tester) async {
      final controller = RefreshController();
      await tester.pumpWidget(_app(SmartScroll.async(
        controller: controller,
        onAsyncRefresh: () async {
          controller.loadNoData();
          await Future<void>.delayed(const Duration(milliseconds: 100));
        },
        onAsyncLoading: () async => false,
        child: _list(30),
      )));
      controller.requestLoading(needMove: false);
      await _advance(tester);
      controller.requestRefresh(needMove: false);
      await _advance(tester);
      expect(controller.headerStatus, RefreshStatus.idle);
      expect(controller.footerStatus, LoadStatus.noMore);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });

    for (final bool loadFinishesFirst in <bool>[true, false]) {
      for (final bool refreshFails in <bool>[true, false]) {
        testWidgets(
            'load interrupted by a refresh never leaves the footer stuck '
            '(loadFinishesFirst: $loadFinishesFirst, '
            'refreshFails: $refreshFails)', (tester) async {
          int loads = 0;
          final load = Completer<bool>();
          final refresh = Completer<void>();
          await tester.pumpWidget(_app(SmartScroll.async(
            onAsyncRefresh: () => refresh.future,
            onAsyncLoading: () {
              loads++;
              return loads == 1 ? load.future : Future<bool>.value(true);
            },
            child: _list(30),
          )));
          final controller = _controllerOf(tester);

          controller.requestLoading(needMove: false);
          await _advance(tester, 2);
          controller.requestRefresh(needMove: false);
          await _advance(tester, 2);
          expect(controller.isRefresh, isTrue);

          void finishRefresh() => refreshFails
              ? refresh.completeError(StateError('offline'))
              : refresh.complete();

          if (loadFinishesFirst) {
            load.complete(false);
            await _advance(tester);
            finishRefresh();
            await _advance(tester);
          } else {
            finishRefresh();
            await _advance(tester);
            load.complete(false);
            await _advance(tester);
          }
          // The stale `false` must not mark the refreshed list as exhausted.
          expect(controller.footerStatus, LoadStatus.idle);

          await _flingToEnd(tester);
          expect(loads, greaterThan(1));
        });
      }
    }

    testWidgets('refreshTimeout also releases an interrupted load',
        (tester) async {
      await tester.pumpWidget(_app(SmartScroll.async(
        refreshTimeout: const Duration(milliseconds: 200),
        onAsyncRefresh: () => Completer<void>().future,
        onAsyncLoading: () => Completer<bool>().future,
        child: _list(30),
      )));
      final controller = _controllerOf(tester);
      controller.requestLoading(needMove: false);
      await _advance(tester, 2);
      controller.requestRefresh(needMove: false);
      await _advance(tester);
      expect(controller.footerStatus, LoadStatus.idle);
    });
  });

  group('Failed footer retry', () {
    for (final TargetPlatform platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.iOS,
    ]) {
      testWidgets('tapping PlatformFooter retries without onClick',
          (tester) async {
        int loads = 0;
        await tester.pumpWidget(_app(SmartScroll.async(
          footer: const PlatformFooter(),
          onAsyncLoading: () async {
            loads++;
            if (loads == 1) throw StateError('offline');
            return true;
          },
          enablePredictiveLoading: false,
          child: _list(30),
        )));
        final controller = _controllerOf(tester);
        controller.requestLoading(needMove: false);
        await _advance(tester);
        expect(controller.footerStatus, LoadStatus.failed);
        final int before = loads;

        _positionOf(tester).jumpTo(_positionOf(tester).maxScrollExtent);
        await _advance(tester, 2);
        await tester.tap(
            find.textContaining(RegExp('tap to retry', caseSensitive: false)));
        await _advance(tester);
        expect(loads, before + 1);
        expect(controller.footerStatus, LoadStatus.idle);
      }, variant: TargetPlatformVariant.only(platform));
    }

    testWidgets('an explicit onClick keeps full control of the tap',
        (tester) async {
      int loads = 0;
      int clicks = 0;
      final controller = RefreshController();
      await tester.pumpWidget(_app(SmartScroll(
        controller: controller,
        enablePullUp: true,
        footer: PlatformFooter(onClick: () => clicks++),
        onLoading: () {
          loads++;
          controller.loadFailed();
        },
        child: _list(30),
      )));
      controller.requestLoading(needMove: false);
      await _advance(tester);
      _positionOf(tester).jumpTo(_positionOf(tester).maxScrollExtent);
      await _advance(tester, 2);
      final int before = loads;
      await tester.tap(find.textContaining('tap to retry'));
      await _advance(tester);
      expect(clicks, 1);
      expect(loads, before);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });

    testWidgets('async errors are logged, including synchronous throws',
        (tester) async {
      final List<String> logs = <String>[];
      final DebugPrintCallback original = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) => logs.add('$message');
      try {
        await tester.pumpWidget(_app(SmartScroll.async(
          onAsyncRefresh: () => throw StateError('sync refresh boom'),
          onAsyncLoading: () async => throw StateError('load boom'),
          child: _list(30),
        )));
        final controller = _controllerOf(tester);
        controller.requestLoading(needMove: false);
        await _advance(tester);
        expect(controller.footerStatus, LoadStatus.failed);
        controller.requestRefresh(needMove: false);
        await _advance(tester);
        expect(controller.headerStatus, RefreshStatus.idle);
      } finally {
        debugPrint = original;
      }
      expect(logs.join('\n'), contains('load boom'));
      expect(logs.join('\n'), contains('sync refresh boom'));
    });
  });

  group('Auto-managed controller ownership', () {
    testWidgets('one SmartScroll.async instance can be unmounted and remounted',
        (tester) async {
      int refreshes = 0;
      final Widget page = SmartScroll.async(
        onAsyncRefresh: () async => refreshes++,
        child: _list(30),
      );
      for (int i = 1; i <= 2; i++) {
        await tester.pumpWidget(_app(page));
        expect(tester.takeException(), isNull);
        _controllerOf(tester).requestRefresh(needMove: false);
        await _advance(tester);
        expect(refreshes, i);
        await tester.pumpWidget(_app(const SizedBox()));
      }
    });

    testWidgets('one instance mounted twice gets independent controllers',
        (tester) async {
      final Widget page = SmartScroll.async(
        onAsyncRefresh: () async {},
        child: _list(30),
      );
      await tester.pumpWidget(_app(Column(
        children: [Expanded(child: page), Expanded(child: page)],
      )));
      expect(tester.takeException(), isNull);
      final states =
          tester.stateList<SmartScrollState>(find.byType(SmartScroll)).toList();
      expect(states[0].effectiveController,
          isNot(same(states[1].effectiveController)));
    });

    testWidgets('state survives rebuilds and explicit/auto controller swaps',
        (tester) async {
      final explicit = RefreshController();
      Widget build(RefreshController? controller) => _app(SmartScroll.async(
            controller: controller,
            onAsyncRefresh: () async {},
            child: _list(30),
          ));
      await tester.pumpWidget(build(null));
      final auto = _controllerOf(tester);
      await tester.pumpWidget(build(null));
      expect(_controllerOf(tester), same(auto));
      await tester.pumpWidget(build(explicit));
      expect(_controllerOf(tester), same(explicit));
      await tester.pumpWidget(build(null));
      expect(_controllerOf(tester), isNot(same(explicit)));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      explicit.dispose();
    });
  });

  group('hideFooterWhenNotFull', () {
    Widget build(RefreshController controller, int count, VoidCallback onLoad) {
      return _app(RefreshConfiguration(
        hideFooterWhenNotFull: true,
        enablePredictiveLoading: true,
        child: SmartScroll(
          controller: controller,
          enablePullUp: true,
          onLoading: onLoad,
          child: _list(count),
        ),
      ));
    }

    testWidgets('predictive loading cannot wedge a hidden footer',
        (tester) async {
      int loads = 0;
      final controller = RefreshController();
      void onLoad() {
        loads++;
        controller.loadNoData();
      }

      await tester.pumpWidget(build(controller, 3, onLoad));
      await tester.drag(find.byType(SmartScroll), const Offset(0, -200));
      await _advance(tester);
      expect(controller.footerStatus, LoadStatus.idle);
      expect(loads, 0);

      await tester.pumpWidget(build(controller, 60, onLoad));
      await _flingToEnd(tester);
      expect(loads, greaterThan(0));
      await _advance(tester);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('requestLoading on a hidden footer runs and completes',
        (tester) async {
      int loads = 0;
      final controller = RefreshController();
      void onLoad() {
        loads++;
        controller.loadComplete();
      }

      await tester.pumpWidget(build(controller, 3, onLoad));
      controller.requestLoading(needMove: false);
      await _advance(tester);
      expect(loads, 1);
      expect(controller.footerStatus, LoadStatus.idle);

      await tester.pumpWidget(build(controller, 60, onLoad));
      await _flingToEnd(tester);
      expect(loads, greaterThan(1));
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });

    testWidgets('a load that completes after the footer hides still finishes',
        (tester) async {
      int loads = 0;
      final controller = RefreshController();
      await tester.pumpWidget(build(controller, 60, () => loads++));
      controller.requestLoading(needMove: false);
      await _advance(tester, 2);
      expect(controller.isLoading, isTrue);
      await tester.pumpWidget(build(controller, 3, () => loads++));
      controller.loadComplete();
      await _advance(tester);
      expect(controller.footerIndicatorState!.floating, isFalse);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });
  });

  group('Live RefreshConfiguration', () {
    Widget build(
      RefreshController controller, {
      double ratio = 1,
      double stiffness = 100,
      double? maxOverScroll,
      Object? unrelated,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: RefreshConfiguration(
            dragSpeedRatio: ratio,
            maxOverScrollExtent: maxOverScroll,
            springDescription:
                SpringDescription(mass: 1, stiffness: stiffness, damping: 16),
            footerTriggerDistance: unrelated == null ? 15 : 20,
            child: SmartScroll(controller: controller, child: _list(40)),
          ),
        ),
      );
    }

    testWidgets('changes reach the active scroll position and keep the offset',
        (tester) async {
      final controller = RefreshController();
      RefreshPhysics live() => _positionOf(tester).physics as RefreshPhysics;

      await tester.pumpWidget(build(controller));
      expect(live().runtimeType, RefreshPhysics);
      _positionOf(tester).jumpTo(300);

      for (final double ratio in <double>[3, 2, 1]) {
        await tester.pumpWidget(build(controller, ratio: ratio));
        expect(live().dragSpeedRatio, ratio);
        expect(_positionOf(tester).pixels, 300);
      }
      await tester.pumpWidget(build(controller, stiffness: 250));
      expect(live().springDescription!.stiffness, 250);
      await tester
          .pumpWidget(build(controller, stiffness: 250, maxOverScroll: 42));
      expect(live().maxOverScrollExtent, 42);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });

    testWidgets('unrelated changes do not recreate the scroll position',
        (tester) async {
      final controller = RefreshController();
      await tester.pumpWidget(build(controller));
      await _advance(tester);
      final ScrollPosition before = _positionOf(tester);
      await tester.pumpWidget(build(controller, unrelated: 1));
      await _advance(tester);
      expect(_positionOf(tester), same(before));
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });
  });
}
