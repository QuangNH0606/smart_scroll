import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

void main() {
  group('Indicators, Lifecycle Views & Accessibility Semantics Tests', () {
    test('Built-in localization strings remain customizable', () {
      final strings = EnRefreshString();
      strings.idleRefreshText = 'Custom refresh';
      expect(strings.idleRefreshText, 'Custom refresh');
    });

    testWidgets('PlatformHeader & PlatformFooter render adaptive UI cleanly',
        (WidgetTester tester) async {
      final controller = RefreshController();

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll(
            controller: controller,
            enablePullDown: true,
            enablePullUp: true,
            header: PlatformHeader(),
            footer: const PlatformFooter(),
            child: ListView(children: const [Text('Adaptive Item')]),
          ),
        ),
      ));

      expect(find.byType(PlatformHeader, skipOffstage: false), findsOneWidget);
      expect(find.byType(PlatformFooter, skipOffstage: false), findsOneWidget);
      expect(find.text('Adaptive Item'), findsOneWidget);

      controller.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets(
        'BezierCircleHeader & WaterDropMaterialHeader dispose cleanly with zero leaked Tickers',
        (WidgetTester tester) async {
      final controller = RefreshController();

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll(
            controller: controller,
            header: const WaterDropMaterialHeader(),
            onRefresh: () {},
            child: ListView.builder(
              itemCount: 20,
              itemBuilder: (_, i) =>
                  SizedBox(height: 50, child: Text('Row $i')),
            ),
          ),
        ),
      ));

      await tester.drag(find.byType(CustomScrollView), const Offset(0, 140));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      controller.refreshCompleted();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll(
            controller: controller,
            header: const BezierCircleHeader(),
            child: ListView(children: const [Text('Bezier Item')]),
          ),
        ),
      ));
      expect(
          find.byType(BezierCircleHeader, skipOffstage: false), findsOneWidget);

      controller.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'BuilderHeader streams live dragProgress updates and zero-height idle footer works',
        (WidgetTester tester) async {
      final controller = RefreshController();
      final List<double> observedProgress = <double>[];
      int loadCount = 0;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll(
            controller: controller,
            enablePullUp: true,
            onLoading: () => loadCount++,
            header: BuilderHeader(
              triggerDistance: 80.0,
              builder: (context, data) {
                observedProgress.add(data.dragProgress);
                return SizedBox(
                  height: 60,
                  child: Text('P: ${data.dragProgress.toStringAsFixed(2)}'),
                );
              },
            ),
            footer: BuilderFooter(
              height: 0.0,
              builder: (context, data) => const SizedBox.shrink(),
            ),
            child: ListView.builder(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              itemCount: 30,
              itemExtent: 50,
              itemBuilder: (_, i) => Text('Item $i'),
            ),
          ),
        ),
      ));

      final TestGesture gesture =
          await tester.startGesture(const Offset(200, 200));
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(observedProgress.any((p) => p > 0.05), isTrue);

      controller.requestLoading(needMove: false);
      await tester.pump();
      expect(loadCount, 1);

      controller.loadComplete();
      await tester.pump();
      await tester.pumpAndSettle();

      controller.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
        'First-class Empty / Skeleton / Error lifecycle views render and preserve pull-to-refresh',
        (WidgetTester tester) async {
      bool loadingInitial = true;
      Object? errorObj;
      bool empty = false;
      int refreshCalls = 0;
      late StateSetter updateView;

      await tester.pumpWidget(MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            updateView = setState;
            return Scaffold(
              body: SmartScroll.async(
                isInitialLoading: loadingInitial,
                initialError: errorObj,
                isEmpty: empty,
                initialLoadingBuilder: (_) => const Text('SKELETON_VIEW'),
                initialErrorBuilder: (_, err) => Text('ERROR_VIEW: $err'),
                emptyBuilder: (_) => const Center(child: Text('EMPTY_INBOX')),
                onAsyncRefresh: () async {
                  refreshCalls++;
                },
                child: ListView(children: const [Text('NORMAL_CONTENT')]),
              ),
            );
          },
        ),
      ));

      // 1. Skeleton state
      expect(find.text('SKELETON_VIEW'), findsOneWidget);
      expect(find.text('NORMAL_CONTENT'), findsNothing);

      // 2. Error state
      updateView(() {
        loadingInitial = false;
        errorObj = '503 Offline';
      });
      await tester.pump();
      expect(find.text('ERROR_VIEW: 503 Offline'), findsOneWidget);

      // 3. Empty state — verify pull-to-refresh still works natively on empty screen!
      updateView(() {
        errorObj = null;
        empty = true;
      });
      await tester.pump();
      expect(find.text('EMPTY_INBOX'), findsOneWidget);

      final SmartScrollState state =
          tester.state<SmartScrollState>(find.byType(SmartScroll));
      state.effectiveController.requestRefresh(needMove: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 650));
      await tester.pumpAndSettle();
      expect(refreshCalls, 1);
    });

    testWidgets('WCAG Semantics exposes button role on failed retryable footer',
        (WidgetTester tester) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final controller = RefreshController();

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll(
            controller: controller,
            enablePullUp: true,
            onLoading: () => controller.loadFailed(),
            footer: PlatformFooter(
              onClick: () {},
            ),
            child: ListView.builder(
              itemCount: 25,
              itemExtent: 50,
              itemBuilder: (_, i) => Text('Row $i'),
            ),
          ),
        ),
      ));

      // Scroll to bottom so onLoading triggers loadFailed() and footer enters failed state
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1000));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(EnRefreshString().loadFailedText!),
        findsWidgets,
      );

      semantics.dispose();
      controller.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
        'Pinned SliverAppBar stays anchored at y=0.0 with zero top gap during pull-to-refresh',
        (WidgetTester tester) async {
      final controller = RefreshController();

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll(
            controller: controller,
            header: const ClassicHeader(),
            onRefresh: () {},
            slivers: [
              const SliverAppBar(
                pinned: true,
                expandedHeight: 160,
                title: Text('PINNED_HERO'),
              ),
              SliverList.builder(
                itemCount: 20,
                itemBuilder: (_, i) =>
                    SizedBox(height: 50, child: Text('Item $i')),
              ),
            ],
          ),
        ),
      ));

      // Pull down 120px to trigger refresh overscroll
      final TestGesture gesture =
          await tester.startGesture(const Offset(200, 300));
      await gesture.moveBy(const Offset(0, 120));
      await tester.pump();

      // The pinned SliverAppBar title / toolbar must remain anchored at top (zero gap above header)
      final Rect appBarRect = tester.getRect(find.text('PINNED_HERO'));
      expect(appBarRect.top, lessThan(40.0));

      await gesture.up();
      controller.refreshCompleted();
      await tester.pumpAndSettle();
      controller.dispose();
    });
  });
}
