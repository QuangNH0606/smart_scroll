import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

void main() {
  group('Physics, RubberBandMath & Velocity-Adaptive Prefetch Tests', () {
    test(
        'RefreshConfiguration keeps the default spring and adaptive prefetch defaults',
        () {
      const configuration = RefreshConfiguration(child: SizedBox.shrink());

      expect(configuration.springDescription.mass, 1.0);
      expect(configuration.springDescription.stiffness, 100);
      expect(configuration.springDescription.damping, 16);
      expect(configuration.enableVelocityAdaptivePrefetch, isTrue);
    });

    test(
        'RefreshPhysics respects custom spring and preserves exact Dart runtimeType',
        () {
      final controller = RefreshController();
      const customSpring = SpringDescription(
        mass: 2,
        stiffness: 250,
        damping: 30,
      );
      final physics = RefreshPhysics(
        parent: const BouncingScrollPhysics(),
        controller: controller,
        springDescription: customSpring,
        updateFlag: 1,
      );

      expect(physics.runtimeType, RefreshPhysics);
      expect(physics, isA<RefreshPhysics>());

      final metrics = FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: 100,
        pixels: -20,
        viewportDimension: 400,
        axisDirection: AxisDirection.down,
        devicePixelRatio: 1,
      );

      final simulation = physics.createBallisticSimulation(metrics, 0);
      expect(simulation, isA<BouncingScrollSimulation>());
      expect(
          (simulation! as BouncingScrollSimulation).spring, same(customSpring));
      controller.dispose();
    });

    test(
        'RubberBandMath: analytical inverse round-trip and framerate independence',
        () {
      const double dimension = 844.0;
      expect(
          RubberBandMath.computeRubberBandOffset(
              rawOffset: 0, dimension: dimension),
          0.0);
      expect(
          RubberBandMath.computeRubberBandOffset(rawOffset: 100, dimension: 0),
          0.0);

      for (final double raw in <double>[0.0, 12.5, 80.0, 240.0, 900.0]) {
        final double y = RubberBandMath.computeRubberBandOffset(
          rawOffset: raw,
          dimension: dimension,
        );
        final double recovered = RubberBandMath.computeInverseRubberBandOffset(
          overscrollOffset: y,
          dimension: dimension,
        );
        expect(recovered, closeTo(raw, 1e-6));
      }

      // Framerate independence: 1 big 120px frame == 12 micro-frames of 10px
      final double singleStep = RubberBandMath.applyExactRubberBandDelta(
        extentOutside: 0.0,
        absDelta: 120.0,
        dimension: dimension,
      );

      double multiStepAccumulated = 0.0;
      for (int i = 0; i < 12; i++) {
        multiStepAccumulated += RubberBandMath.applyExactRubberBandDelta(
          extentOutside: multiStepAccumulated,
          absDelta: 10.0,
          dimension: dimension,
        );
      }
      expect(multiStepAccumulated, closeTo(singleStep, 1e-9));
      expect(RubberBandMath.computeCarriedMomentum(1000), greaterThan(0.0));
      expect(RubberBandMath.computeCarriedMomentum(-1000), lessThan(0.0));
    });

    testWidgets(
        'Predictive Pre-fetching: triggers onLoading before reaching bottom',
        (WidgetTester tester) async {
      final controller = RefreshController();
      bool onLoadingCalled = false;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: RefreshConfiguration(
            enablePredictiveLoading: true,
            preloadThreshold: 1500.0,
            child: SmartScroll(
              controller: controller,
              enablePullUp: true,
              onLoading: () => onLoadingCalled = true,
              child: ListView.builder(
                itemCount: 50,
                itemExtent: 50.0,
                itemBuilder: (context, index) => Text('Item $index'),
              ),
            ),
          ),
        ),
      ));

      await tester.fling(
          find.byType(CustomScrollView), const Offset(0, -600), 1000);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(controller.footerMode?.value, LoadStatus.loading);
      expect(onLoadingCalled, isTrue);

      controller.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets(
        'Nested horizontal scroll does not false-trigger vertical predictive loading (depth == 0)',
        (WidgetTester tester) async {
      final controller = RefreshController();
      int parentLoadCount = 0;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: RefreshConfiguration(
            enablePredictiveLoading: true,
            preloadThreshold: 400.0,
            child: SmartScroll(
              controller: controller,
              enablePullUp: true,
              onLoading: () => parentLoadCount++,
              child: ListView.builder(
                itemCount: 30,
                itemBuilder: (_, index) {
                  if (index == 0) {
                    return SizedBox(
                      height: 120,
                      child: ListView.builder(
                        key: const Key('nested_carousel'),
                        scrollDirection: Axis.horizontal,
                        itemCount: 10,
                        itemExtent: 80,
                        itemBuilder: (_, j) => Text('Slide $j'),
                      ),
                    );
                  }
                  return SizedBox(height: 80, child: Text('Feed $index'));
                },
              ),
            ),
          ),
        ),
      ));

      await tester.drag(
          find.byKey(const Key('nested_carousel')), const Offset(-500, 0));
      await tester.pumpAndSettle();

      expect(parentLoadCount, 0);

      controller.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets(
        'Desktop/Web DrivenScrollActivity (animateTo / smooth mouse wheel) triggers footer loading',
        (WidgetTester tester) async {
      final controller = RefreshController();
      final scrollController = ScrollController();
      int loadCount = 0;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartScroll(
            controller: controller,
            scrollController: scrollController,
            enablePullUp: true,
            enablePredictiveLoading: false,
            onLoading: () => loadCount++,
            child: ListView.builder(
              itemCount: 30,
              itemExtent: 60.0,
              itemBuilder: (_, i) => Text('Row $i'),
            ),
          ),
        ),
      ));

      // DrivenScrollActivity toward maxScrollExtent (simulating Desktop/Web smooth wheel)
      scrollController.animateTo(
        scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.linear,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 120));

      expect(loadCount, 1);

      controller.loadComplete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      scrollController.dispose();
      controller.dispose();
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
