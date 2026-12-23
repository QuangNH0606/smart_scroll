import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

void main() {
  group(
      'O(1) Windowed Pagination, Bidirectional Anchor & Memory Governor Tests',
      () {
    test(
        'WindowedPaginationController enforces O(1) memory cap and virtual spacer accounting',
        () {
      final windowCtrl = WindowedPaginationController<int>(
        initialItems: List<int>.generate(40, (i) => i),
        maxItemsInMemory: 80,
        estimatedItemExtent: 100.0,
      );

      for (int batch = 0; batch < 20; batch++) {
        final int base = 40 + batch * 50;
        windowCtrl.appendPage(List<int>.generate(50, (i) => base + i));
      }

      expect(windowCtrl.activeCount, 80);
      expect(windowCtrl.totalVirtualCount, 1040);
      expect(windowCtrl.leadingEvictedCount, 960);
      expect(windowCtrl.leadingEvictedExtent, 960 * 100.0);
      expect(windowCtrl.memorySavingsRatio, greaterThan(0.92));

      windowCtrl.dispose();
    });

    testWidgets(
        'WindowedSliverBuilder auto-measures variable-height items via RenderProxyBox and preserves exact spacer height',
        (WidgetTester tester) async {
      // 12 items with wildly variable heights (not matching estimatedItemExtent = 100.0)
      final List<double> variableHeights = <double>[
        72.0,
        184.0,
        256.0,
        94.0,
        140.0,
        210.0,
        88.0,
        130.0,
        160.0,
        110.0,
        95.0,
        125.0,
      ];
      final windowCtrl = WindowedPaginationController<int>(
        initialItems: List<int>.generate(10, (i) => i),
        maxItemsInMemory: 10,
        estimatedItemExtent: 100.0, // Intentionally inaccurate fallback!
      );
      final refreshCtrl = RefreshController();

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: windowCtrl,
            builder: (context, _) {
              return SmartScroll(
                controller: refreshCtrl,
                slivers: WindowedSliverBuilder.buildSlivers<int>(
                  controller: windowCtrl,
                  // itemExtent omitted -> variable-height SliverList + _MeasuredWindowItem!
                  keyOf: (item, _) => item,
                  itemBuilder: (context, itemIdx, _, __) {
                    return SizedBox(
                      height: variableHeights[itemIdx],
                      child: Text('Post #$itemIdx'),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ));

      // Items 0 and 1 (72.0 + 184.0 = 256.0px) were laid out on screen and auto-measured!
      // Now append items 10 and 11, which evicts items 0 and 1 from the 10-item RAM window.
      windowCtrl.appendPage(<int>[10, 11]);
      await tester.pump();

      // Exact measured sum (72 + 184 = 256.0), NOT fallback (100 + 100 = 200.0)!
      expect(windowCtrl.leadingEvictedCount, 2);
      expect(windowCtrl.leadingEvictedExtent, equals(72.0 + 184.0));

      refreshCtrl.dispose();
      windowCtrl.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
        'SmartBidirectionalScroll preserves exact 0.0px screen coordinate when prepending variable-height items & cancels timers',
        (WidgetTester tester) async {
      final List<double> olderHeights = <double>[];
      final List<double> newerHeights = <double>[90.0, 120.0, 80.0, 140.0];
      late StateSetter outerSetState;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              outerSetState = setState;
              return SmartBidirectionalScroll<double>(
                leadingItems: olderHeights,
                trailingItems: newerHeights,
                onLoadOlder: () {},
                itemBuilder: (context, h, relIdx) {
                  return SizedBox(
                    key: ValueKey<String>('msg_$relIdx'),
                    height: h,
                    child: Text('Msg $relIdx'),
                  );
                },
              );
            },
          ),
        ),
      ));

      final double anchorScreenYBefore =
          tester.getTopLeft(find.byKey(const ValueKey<String>('msg_0'))).dy;

      outerSetState(() {
        olderHeights.addAll(<double>[65.0, 210.0, 145.0]);
      });
      await tester.pump();

      final double anchorScreenYAfter =
          tester.getTopLeft(find.byKey(const ValueKey<String>('msg_0'))).dy;
      expect(anchorScreenYAfter, equals(anchorScreenYBefore));

      final SmartBidirectionalScrollState<double> state =
          tester.state<SmartBidirectionalScrollState<double>>(
        find.byType(SmartBidirectionalScroll<double>),
      );
      state.completeLoadOlder();
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'SmartScrollMemoryGovernor stack preserves active route cache limits across overlapping transitions',
        (WidgetTester tester) async {
      final ImageCache cache = PaintingBinding.instance.imageCache;
      final int baseline = cache.maximumSize;

      bool mountA = true;
      bool mountB = false;
      late StateSetter updateRoutes;

      await tester.pumpWidget(StatefulBuilder(
        builder: (context, setState) {
          updateRoutes = setState;
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                if (mountA)
                  const SmartScrollMemoryGovernor(
                    key: ValueKey<String>('gov_a'),
                    maxCacheImages: 120,
                    child: SizedBox.shrink(),
                  ),
                if (mountB)
                  const SmartScrollMemoryGovernor(
                    key: ValueKey<String>('gov_b'),
                    maxCacheImages: 60,
                    child: SizedBox.shrink(),
                  ),
              ],
            ),
          );
        },
      ));

      expect(cache.maximumSize, 120);
      updateRoutes(() => mountB = true);
      await tester.pump();
      expect(cache.maximumSize, 60);

      updateRoutes(() => mountA = false);
      await tester.pump();
      expect(cache.maximumSize, 60);

      updateRoutes(() => mountB = false);
      await tester.pump();
      expect(cache.maximumSize, baseline);
    });
  });
}
