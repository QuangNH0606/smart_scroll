import 'package:example/main.dart';
import 'package:example/screens/catalog_search_screen.dart';
import 'package:example/screens/chat_bidirectional_screen.dart';
import 'package:example/screens/crypto_market_screen.dart';
import 'package:example/screens/custom_builder_link_screen.dart';
import 'package:example/screens/device_photos_screen.dart';
import 'package:example/screens/ecommerce_store_screen.dart';
import 'package:example/screens/empty_error_recovery_screen.dart';
import 'package:example/screens/horizontal_gallery_screen.dart';
import 'package:example/screens/indicators_gallery_screen.dart';
import 'package:example/screens/mailbox_inbox_screen.dart';
import 'package:example/screens/memory_benchmark_screen.dart';
import 'package:example/screens/nested_tab_profile_screen.dart';
import 'package:example/screens/physics_studio_screen.dart';
import 'package:example/screens/platform_adaptive_screen.dart';
import 'package:example/screens/predictive_feed_screen.dart';
import 'package:example/screens/quick_start_async_screen.dart';
import 'package:example/screens/sliver_hero_screen.dart';
import 'package:example/screens/two_level_screen.dart';
import 'package:example/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_scroll/smart_scroll.dart';

void main() {
  testWidgets(
      'SmartScrollDemoApp renders grouped showcase, filters tabs, and toggles theme',
      (WidgetTester tester) async {
    await tester.pumpWidget(const SmartScrollDemoApp());
    await tester.pumpAndSettle();

    expect(find.text('SmartScroll'), findsOneWidget);
    expect(find.text('Quick Start (SmartScroll.async)'), findsOneWidget);
    expect(find.text('Custom Builder & Offset Notifier'), findsOneWidget);
    expect(find.text('O(1) Memory Stress Benchmark'), findsOneWidget);

    // Toggle dark -> light theme
    await tester.tap(find.byIcon(Icons.light_mode_outlined));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

    // Switch to Patterns tab
    await tester.tap(find.text('Patterns'));
    await tester.pumpAndSettle();

    expect(find.text('Storefront & Flash Deals'), findsOneWidget);
    expect(find.text('Mailbox Inbox'), findsOneWidget);
  });

  final Map<String, Widget Function()> allScreens = <String, Widget Function()>{
    'QuickStartAsyncScreen': () => const QuickStartAsyncScreen(),
    'IndicatorsGalleryScreen': () => const IndicatorsGalleryScreen(),
    'CustomBuilderLinkScreen': () => const CustomBuilderLinkScreen(),
    'PlatformAdaptiveScreen': () => const PlatformAdaptiveScreen(),
    'MemoryBenchmarkScreen': () => const MemoryBenchmarkScreen(),
    'ChatBidirectionalScreen': () => const ChatBidirectionalScreen(),
    'PredictiveFeedScreen': () => const PredictiveFeedScreen(),
    'PhysicsStudioScreen': () => const PhysicsStudioScreen(),
    'DevicePhotosScreen': () => const DevicePhotosScreen(),
    'EcommerceStoreScreen': () => const EcommerceStoreScreen(),
    'CryptoMarketScreen': () => const CryptoMarketScreen(),
    'MailboxInboxScreen': () => const MailboxInboxScreen(),
    'CatalogSearchScreen': () => const CatalogSearchScreen(),
    'EmptyErrorRecoveryScreen': () => const EmptyErrorRecoveryScreen(),
    'NestedTabProfileScreen': () => const NestedTabProfileScreen(),
    'SliverHeroScreen': () => const SliverHeroScreen(),
    'HorizontalGalleryScreen': () => const HorizontalGalleryScreen(),
    'TwoLevelScreen': () => const TwoLevelScreen(),
  };

  group('All 18 Showcase Screens Torture Test (360x800 Galaxy S21 viewport)',
      () {
    for (final entry in allScreens.entries) {
      testWidgets(
          '${entry.key} mounts, scrolls, refreshes, and disposes with zero overflows or leaks',
          (WidgetTester tester) async {
        // Test on compact 360x800 logical phone size (Galaxy S21 width) to catch any RenderFlex overflow!
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.dark,
            home: entry.value(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull,
            reason: '${entry.key} threw on initial mount');

        final Finder scrollables = find.byType(SmartScroll);
        expect(scrollables, findsWidgets,
            reason: '${entry.key} must contain SmartScroll');

        // Exercise drag / pull-to-refresh and scroll/load-more on primary scrollable
        final Finder targetScroll = find.byType(CustomScrollView).first;
        final bool isHorizontal = entry.key == 'HorizontalGalleryScreen';

        // 1. Pull-to-refresh gesture
        await tester.drag(
          targetScroll,
          isHorizontal ? const Offset(220, 0) : const Offset(0, 220),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1200));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull,
            reason: '${entry.key} threw during pull-to-refresh');

        // 2. Fling forward (scroll down / right)
        await tester.fling(
          targetScroll,
          isHorizontal ? const Offset(-500, 0) : const Offset(0, -700),
          2800.0,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 1200));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull,
            reason: '${entry.key} threw during high-velocity fling');

        // 3. Clean unmount & Ticker/Timer leak verification
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull,
            reason: '${entry.key} leaked timer/ticker on dispose');
      });
    }
  });

  testWidgets(
      'MemoryBenchmarkScreen stress-flings through 3,240+ virtual items while capping RAM at 60',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        home: const MemoryBenchmarkScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap '+500 Items' 6 times -> 240 + 3000 = 3240 virtual items
    for (int i = 0; i < 6; i++) {
      await tester.tap(find.text('+500 Items'));
      await tester.pump();
    }
    expect(find.text('3240'), findsOneWidget);
    expect(find.text('60 / 60'), findsOneWidget);

    // Perform 8 consecutive extreme 8,000 px/s flings deep past item 2,600+
    final Finder list = find.byType(CustomScrollView).first;
    for (int i = 0; i < 8; i++) {
      await tester.fling(list, const Offset(0, -1800), 8000.0);
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.takeException(), isNull);
      // Verify active RAM count never exceeds 60 at any point during sliding window!
      expect(find.text('60 / 60'), findsOneWidget);
    }

    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
