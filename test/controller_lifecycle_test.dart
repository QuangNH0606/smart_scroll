import 'dart:async';

import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

void main() {
  group('RefreshController & Async Lifecycle Tests', () {
    test('Dispose safety: controller runs safely after calling dispose()', () {
      final controller = RefreshController();
      controller.dispose();
      controller.dispose();

      expect(() => controller.refreshCompleted(), returnsNormally);
      expect(() => controller.refreshFailed(), returnsNormally);
      expect(() => controller.refreshToIdle(), returnsNormally);
      expect(() => controller.loadComplete(), returnsNormally);
      expect(() => controller.loadFailed(), returnsNormally);
      expect(() => controller.loadNoData(), returnsNormally);
      expect(() => controller.resetNoData(), returnsNormally);
      expect(() => controller.requestRefresh(), returnsNormally);
      expect(() => controller.requestLoading(), returnsNormally);
      expect(() => controller.twoLevelComplete(), returnsNormally);
      expect(() => controller.requestTwoLevel(), returnsNormally);
    });

    testWidgets(
        'Dispose while mounted: outgoing route can rebuild its final frame',
        (WidgetTester tester) async {
      final controller = RefreshController();

      Widget buildApp() {
        return MaterialApp(
          home: SmartScroll(
            controller: controller,
            // ignore: prefer_const_constructors
            header: MaterialClassicHeader(),
            // ignore: prefer_const_constructors
            footer: ClassicFooter(),
            child: ListView(
              children: const [Text('Item')],
            ),
          ),
        );
      }

      await tester.pumpWidget(buildApp());
      expect(tester.takeException(), isNull);

      controller.dispose();
      expect(controller.headerMode, isNotNull);
      expect(controller.footerMode, isNotNull);

      await tester.pumpWidget(buildApp());
      expect(tester.takeException(), isNull);
      expect(find.text('Item'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
      expect(controller.headerMode, isNull);
      expect(controller.footerMode, isNull);
    });

    testWidgets('Controller replacement detaches the old controller safely',
        (WidgetTester tester) async {
      final oldController = RefreshController(
        initialRefreshStatus: RefreshStatus.completed,
        initialLoadStatus: LoadStatus.failed,
      );
      final newController = RefreshController();

      Widget buildApp(RefreshController controller) {
        return MaterialApp(
          home: SmartScroll(
            controller: controller,
            child: ListView(
              children: const [Text('Item')],
            ),
          ),
        );
      }

      await tester.pumpWidget(buildApp(oldController));
      await tester.pumpWidget(buildApp(newController));

      expect(tester.takeException(), isNull);
      expect(newController.headerStatus, RefreshStatus.idle);
      expect(newController.footerStatus, LoadStatus.failed);

      oldController.dispose();
      expect(oldController.headerMode, isNull);
      expect(oldController.footerMode, isNull);

      await tester.pump();
      expect(tester.takeException(), isNull);

      newController.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
        'Multi-bind protection: throws StateError when bound to multiple SmartScroll widgets',
        (WidgetTester tester) async {
      final controller = RefreshController();

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: SmartScroll(
                  controller: controller,
                  child: ListView(children: const [Text('Item 1')]),
                ),
              ),
              Expanded(
                child: SmartScroll(
                  controller: controller,
                  child: ListView(children: const [Text('Item A')]),
                ),
              ),
            ],
          ),
        ),
      ));

      final dynamic exception = tester.takeException();
      expect(exception, isA<StateError>());
      expect(
        exception.toString(),
        contains(
            'A RefreshController can only be used with one SmartScroll widget at a time.'),
      );

      while (tester.takeException() != null) {}
    });

    testWidgets(
        'Timeout mechanism: automatically fails after timeout when refreshing & loading',
        (WidgetTester tester) async {
      final controller = RefreshController();
      bool onRefreshCalled = false;
      bool onLoadingCalled = false;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll(
            controller: controller,
            enablePullDown: true,
            enablePullUp: true,
            refreshTimeout: const Duration(milliseconds: 50),
            loadTimeout: const Duration(milliseconds: 50),
            onRefresh: () => onRefreshCalled = true,
            onLoading: () => onLoadingCalled = true,
            child: ListView(children: const [Text('Item 1')]),
          ),
        ),
      ));

      controller.requestRefresh(needMove: false);
      await tester.pump();
      expect(controller.headerMode!.value, RefreshStatus.refreshing);
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.headerMode!.value, RefreshStatus.failed);
      expect(onRefreshCalled, isTrue);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      controller.requestLoading(needMove: false);
      await tester.pump();
      expect(controller.footerMode!.value, LoadStatus.loading);
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.footerMode!.value, LoadStatus.failed);
      expect(onLoadingCalled, isTrue);

      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      controller.dispose();
    });

    test('RefreshController.resetAll resets both header and footer', () {
      final controller = RefreshController(
        initialRefreshStatus: RefreshStatus.refreshing,
        initialLoadStatus: LoadStatus.loading,
      );

      controller.resetAll();
      expect(controller.headerStatus, RefreshStatus.idle);
      expect(controller.footerStatus, LoadStatus.idle);
      controller.dispose();
    });

    testWidgets(
        'SmartScroll.async manages controller lifecycle, auto-completes, and marks noMore',
        (WidgetTester tester) async {
      int refreshCalls = 0;
      int loadCalls = 0;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll.async(
            onAsyncRefresh: () async {
              refreshCalls++;
            },
            onAsyncLoading: () async {
              loadCalls++;
              return false;
            },
            child: ListView.builder(
              itemCount: 30,
              itemExtent: 50,
              itemBuilder: (_, i) => Text('Async Item $i'),
            ),
          ),
        ),
      ));

      final SmartScrollState state =
          tester.state<SmartScrollState>(find.byType(SmartScroll));

      state.effectiveController.requestRefresh(needMove: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pumpAndSettle();
      expect(refreshCalls, 1);
      expect(state.effectiveController.headerStatus, RefreshStatus.idle);

      state.effectiveController.requestLoading(needMove: false);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(loadCalls, 1);
      expect(state.effectiveController.footerStatus, LoadStatus.noMore);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'Async epoch guard prevents stale in-flight onAsyncLoading from clobbering a newer refresh',
        (WidgetTester tester) async {
      final Completer<bool> staleLoadCompleter = Completer<bool>();
      final controller = RefreshController();

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll.async(
            controller: controller,
            onAsyncRefresh: () async {
              controller.resetNoData();
            },
            onAsyncLoading: () => staleLoadCompleter.future,
            child: ListView.builder(
              itemCount: 25,
              itemExtent: 50,
              itemBuilder: (_, i) => Text('Row $i'),
            ),
          ),
        ),
      ));

      controller.requestLoading(needMove: false);
      await tester.pump();
      expect(controller.footerStatus, LoadStatus.loading);

      controller.requestRefresh(needMove: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      controller.resetAll();
      await tester.pump(const Duration(milliseconds: 350));
      expect(controller.footerStatus, LoadStatus.idle);

      staleLoadCompleter.complete(false);
      await tester.pump();
      await tester.pump();

      expect(controller.footerStatus, LoadStatus.idle);

      controller.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets(
        'Reduce Motion (MediaQuery.disableAnimations) skips scroll animation delays',
        (WidgetTester tester) async {
      final controller = RefreshController();
      bool refreshed = false;

      await tester.pumpWidget(MaterialApp(
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          );
        },
        home: Scaffold(
          body: SmartScroll(
            controller: controller,
            onRefresh: () => refreshed = true,
            child: ListView(children: const [Text('Accessible Item')]),
          ),
        ),
      ));

      // Even with needMove: true (default), disableAnimations transitions immediately
      controller.requestRefresh(needMove: true);
      await tester.pump();
      expect(controller.headerStatus, RefreshStatus.refreshing);
      expect(refreshed, isTrue);

      controller.refreshToIdle();
      await tester.pump();
      controller.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
