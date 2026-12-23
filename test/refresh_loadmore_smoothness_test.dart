import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

/// Header that counts how often its visuals are reset.
class _CountingHeader extends RefreshIndicator {
  const _CountingHeader({required this.onReset}) : super(height: 60.0);

  final VoidCallback onReset;

  @override
  State<StatefulWidget> createState() => _CountingHeaderState();
}

class _CountingHeaderState extends RefreshIndicatorState<_CountingHeader> {
  @override
  void resetValue() {
    widget.onReset();
    super.resetValue();
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    return const SizedBox(height: 60.0);
  }
}

List<String> _captureHaptics(WidgetTester tester) {
  final List<String> log = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        log.add(call.arguments as String);
      }
      return null;
    },
  );
  addTearDown(() {
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });
  return log;
}

Widget _host({
  required RefreshController controller,
  Widget? header,
  VoidCallback? onRefresh,
  VoidCallback? onLoading,
  bool enablePullUp = false,
}) {
  return MaterialApp(
    home: Scaffold(
      body: SmartScroll(
        controller: controller,
        enablePullUp: enablePullUp,
        header: header ?? const ClassicHeader(),
        footer: const ClassicFooter(),
        onRefresh: onRefresh,
        onLoading: onLoading,
        child: ListView.builder(
          itemCount: 40,
          itemBuilder: (_, i) => SizedBox(height: 60, child: Text('Row $i')),
        ),
      ),
    ),
  );
}

void main() {
  group('Pull-to-refresh smoothness', () {
    testWidgets(
        'crossing the trigger threshold back and forth while dragging never '
        'resets indicator visuals (no one-frame flicker)', (tester) async {
      final controller = RefreshController();
      addTearDown(controller.dispose);
      int resets = 0;

      await tester.pumpWidget(_host(
        controller: controller,
        header: _CountingHeader(onReset: () => resets++),
      ));
      await tester.pump();
      resets = 0;

      final TestGesture gesture =
          await tester.startGesture(tester.getCenter(find.byType(Scaffold)));

      // Pull well past the trigger distance.
      for (int i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      expect(controller.headerStatus, RefreshStatus.canRefresh);

      // Ease back below the trigger while still holding.
      for (int i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, -18));
        await tester.pump();
      }
      expect(controller.headerStatus, RefreshStatus.idle);

      // And past it once more.
      for (int i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, 18));
        await tester.pump();
      }
      expect(controller.headerStatus, RefreshStatus.canRefresh);

      expect(resets, 0,
          reason: 'Threshold toggles during an active drag must not reset '
              'the indicator; doing so causes a visible flash.');

      await gesture.up();
      await tester.pumpAndSettle();
      controller.refreshCompleted();
      await tester.pumpAndSettle(const Duration(seconds: 1));
      expect(controller.headerStatus, RefreshStatus.idle);
      expect(resets, greaterThan(0),
          reason: 'Visuals must still reset once the refresh cycle finishes.');
    });

    testWidgets('a full drag-to-refresh cycle emits exactly one impact haptic',
        (tester) async {
      final haptics = _captureHaptics(tester);
      final controller = RefreshController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(_host(
        controller: controller,
        onRefresh: () {},
      ));
      await tester.pump();

      final TestGesture gesture =
          await tester.startGesture(tester.getCenter(find.byType(Scaffold)));
      for (int i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump();
      }
      await gesture.up();
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(controller.headerStatus, RefreshStatus.refreshing);

      controller.refreshCompleted();
      for (int i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }

      final impacts =
          haptics.where((h) => h == 'HapticFeedbackType.mediumImpact').toList();
      expect(impacts.length, 1,
          reason:
              'Only the trigger crossing should buzz, not refreshing start.');
    });
  });

  group('Spring-back settling', () {
    test('LeadingEdgeSettlingSimulation never overshoots into content', () {
      final sim = LeadingEdgeSettlingSimulation(
        // Default 1.0.4 spring is underdamped (ratio 0.8) and would overshoot.
        spring: const SpringDescription(mass: 1, stiffness: 100, damping: 16),
        position: -120.0,
        velocity: 0.0,
        leadingExtent: 0.0,
        trailingExtent: 2000.0,
      );
      double t = 0;
      bool done = false;
      while (t < 3.0) {
        expect(sim.x(t), lessThanOrEqualTo(0.0));
        if (sim.isDone(t)) {
          done = true;
          expect(sim.dx(t), 0.0);
          break;
        }
        t += 1 / 120;
      }
      expect(done, isTrue);
    });

    testWidgets(
        'Front-style header release never nudges list content past its rest',
        (tester) async {
      final controller = RefreshController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_host(
        controller: controller,
        header: const MaterialClassicHeader(),
        onRefresh: () {},
      ));
      await tester.pump();
      final double rest = tester.getTopLeft(find.text('Row 0')).dy;

      final TestGesture gesture =
          await tester.startGesture(tester.getCenter(find.byType(Scaffold)));
      for (int i = 0; i < 30; i++) {
        await gesture.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(microseconds: 8333));
      }
      await gesture.up();
      double minDy = rest;
      for (int i = 0; i < 120; i++) {
        await tester.pump(const Duration(microseconds: 8333));
        final double dy = tester.getTopLeft(find.text('Row 0')).dy;
        if (dy < minDy) minDy = dy;
      }
      expect(rest - minDy, lessThan(0.01),
          reason: 'Content must not wobble upward after releasing a '
              'Front-style pull.');

      controller.refreshCompleted();
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
  });

  group('Load-more smoothness', () {
    testWidgets(
        'programmatic / predictive load-more is silent (no haptic on every page)',
        (tester) async {
      final haptics = _captureHaptics(tester);
      final controller = RefreshController();
      addTearDown(controller.dispose);
      int loads = 0;

      await tester.pumpWidget(_host(
        controller: controller,
        enablePullUp: true,
        onLoading: () => loads++,
      ));
      await tester.pump();

      for (int page = 0; page < 3; page++) {
        controller.requestLoading(needMove: false);
        await tester.pump();
        expect(controller.footerStatus, LoadStatus.loading);
        controller.loadComplete();
        await tester.pumpAndSettle();
      }

      expect(loads, 3);
      expect(haptics, isEmpty,
          reason: 'Silent loads must not vibrate the device on each page.');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
    });
  });
}
