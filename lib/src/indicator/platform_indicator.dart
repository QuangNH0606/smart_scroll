// ignore_for_file: sort_constructors_first

// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter/services.dart';
import '../internals/indicator_wrap.dart';
import '../smart_refresher.dart';

/// A platform-adaptive refresh indicator that automatically picks:
/// - **iOS/macOS**: Native Cupertino-style spinner with winding ticks and multi-tier haptics.
/// - **Android/others**: Material-style circular progress indicator with scale transitions.
///
/// Implements a **Zero-Rebuild** pipeline during touch drag: progress updates
/// pass directly to the inner renderer without triggering parent widget rebuilds,
/// ensuring silky smooth 120Hz ProMotion performance.
class PlatformHeader extends RefreshIndicator {
  PlatformHeader({
    super.key,
    super.height = 60.0,
    super.completeDuration = const Duration(milliseconds: 400),
    super.offset = 0.0,
    this.color,
    this.backgroundColor,
    this.distance = 50.0,
  }) : super(
          refreshStyle:
              _isApplePlatform() ? RefreshStyle.UnFollow : RefreshStyle.Front,
        );

  /// The primary color of the indicator.
  /// Defaults to theme primary on Android, secondary label on iOS.
  final Color? color;

  /// Background color (only applies to Material style on Android).
  final Color? backgroundColor;

  /// Distance from top when refreshing (Android only).
  final double distance;

  @override
  State<StatefulWidget> createState() => _PlatformHeaderState();
}

bool _isApplePlatform() {
  return defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
}

class _PlatformHeaderState extends RefreshIndicatorState<PlatformHeader>
    with TickerProviderStateMixin {
  // ─── Material (Android) animation controllers ───
  late AnimationController _materialScaleFactor;
  late AnimationController _materialPositionController;
  late AnimationController _materialValueAni;
  Animation<Offset>? _materialPositionFactor;
  Animation<Color?>? _materialValueColor;

  // ─── Cupertino (iOS) Zero-Rebuild state ───
  final ValueNotifier<double> _cupertinoProgress = ValueNotifier<double>(0.0);

  /// Raw overscroll distance, used to keep the spinner centred inside the
  /// revealed gap while it is smaller than the header (no top-edge clipping).
  final ValueNotifier<double> _cupertinoOffset = ValueNotifier<double>(0.0);
  int _lastHapticNotch = 0;

  /// Drives the graceful fade + scale-out of the spinner on completion
  /// (instead of an abrupt cut right before the header collapses).
  late AnimationController _cupertinoExit;

  bool get _isApple => _isAppleCached;

  /// Resolved once so controllers created in initState are always the ones
  /// disposed, even if the target platform is overridden at runtime.
  late final bool _isAppleCached = _isApplePlatform();

  @override
  void initState() {
    super.initState();

    _cupertinoExit = AnimationController(
      vsync: this,
      value: 1.0,
      duration: const Duration(milliseconds: 220),
    );

    if (!_isApple) {
      _initMaterialControllers();
    }
  }

  void _initMaterialControllers() {
    _materialValueAni = AnimationController(
      vsync: this,
      value: 0.0,
      lowerBound: 0.0,
      upperBound: 1.0,
      duration: const Duration(milliseconds: 500),
    );
    // True Zero-Rebuild on Android: progress is bound directly via AnimatedBuilder
    // in _buildMaterialContent instead of calling setState() at 120Hz.

    _materialPositionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _materialScaleFactor = AnimationController(
      vsync: this,
      value: 1.0,
      lowerBound: 0.0,
      upperBound: 1.0,
      duration: const Duration(milliseconds: 300),
    );
    _materialPositionFactor = _materialPositionController.drive(
      Tween<Offset>(
        begin: const Offset(0.0, -1.0),
        end: Offset(0.0, widget.height / 40.0),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (!_isApple) {
      final ThemeData theme = Theme.of(context);
      final Color indicatorColor = widget.color ?? theme.primaryColor;
      _materialValueColor = _materialPositionController.drive(
        ColorTween(
          begin: indicatorColor.withValues(alpha: 0.0),
          end: indicatorColor.withValues(alpha: 1.0),
        ).chain(
          CurveTween(curve: const Interval(0.0, 1.0 / 1.5)),
        ),
      );
    }
  }

  // ─── Offset change (Zero-Rebuild on iOS) ────────────
  @override
  void onOffsetChange(double offset) {
    if (_isApple) {
      _handleCupertinoOffset(offset);
    } else {
      _handleMaterialOffset(offset);
    }
  }

  void _handleCupertinoOffset(double offset) {
    if (!floating) {
      final double triggerDistance =
          configuration?.headerTriggerDistance ?? 80.0;
      final double progress = (offset / triggerDistance).clamp(0.0, 1.0);
      _cupertinoProgress.value = progress;
      _cupertinoOffset.value = offset;

      // Multi-tier haptic feedback: subtle mechanical tick at each 1/8th rotation,
      // only while pulling FURTHER (never while easing back), so the user feels a
      // clean ratchet instead of a buzz when their finger wobbles.
      final int notch = (progress * 8).floor();
      if (configuration?.enableRefreshVibrate == true &&
          notch > _lastHapticNotch &&
          notch > 0 &&
          progress < 1.0) {
        HapticFeedback.selectionClick();
      }
      _lastHapticNotch = notch;
    }
  }

  void _handleMaterialOffset(double offset) {
    if (!floating) {
      final double triggerDistance =
          configuration?.headerTriggerDistance ?? 80.0;
      final double progress = (offset / triggerDistance).clamp(0.0, 1.0);
      _materialValueAni.value = progress;
      _materialPositionController.value = progress;
    }
  }

  // ─── Mode change ────────────────────────────────────
  @override
  void onModeChange(RefreshStatus? mode) {
    if (_isApple) {
      if (mode == RefreshStatus.refreshing ||
          mode == RefreshStatus.canRefresh) {
        _cupertinoProgress.value = 1.0;
      }
    } else {
      if (mode == RefreshStatus.refreshing) {
        _materialPositionController.value = widget.distance / widget.height;
        _materialScaleFactor.value = 1;
      }
    }
    super.onModeChange(mode);
  }

  // ─── Ready to refresh ──────────────────────────────
  @override
  Future<void> readyToRefresh() {
    if (_isApple) {
      return Future.value();
    }
    return _materialPositionController.animateTo(
      widget.distance / widget.height,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  // ─── End refresh ────────────────────────────────────
  @override
  Future<void> endRefresh() {
    if (_isApple) {
      return _cupertinoExit.animateTo(0.0, curve: Curves.easeOutCubic);
    }
    return _materialScaleFactor.animateTo(
      0.0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInCubic,
    );
  }

  // ─── Reset ──────────────────────────────────────────
  @override
  void resetValue() {
    if (_isApple) {
      _cupertinoProgress.value = 0.0;
      _cupertinoOffset.value = 0.0;
      _lastHapticNotch = 0;
      _cupertinoExit.value = 1.0;
    } else {
      _materialScaleFactor.value = 1.0;
      _materialPositionController.value = 0.0;
      _materialValueAni.value = 0.0;
    }
    super.resetValue();
  }

  // ─── Build ──────────────────────────────────────────
  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    if (_isApple) {
      return _buildCupertinoContent(mode);
    }
    return _buildMaterialContent(context);
  }

  // ─── iOS: Cupertino-style spinner with Zero-Rebuild dragging ───
  Widget _buildCupertinoContent(RefreshStatus? mode) {
    final bool isRefreshing = mode == RefreshStatus.refreshing ||
        mode == RefreshStatus.completed ||
        mode == RefreshStatus.failed;

    return SizedBox(
      height: widget.height,
      child: Center(
        child: isRefreshing
            ? FadeTransition(
                opacity: _cupertinoExit,
                child: ScaleTransition(
                  scale: _cupertinoExit.drive(
                    Tween<double>(begin: 0.6, end: 1.0),
                  ),
                  child: const CupertinoActivityIndicator(radius: 14),
                ),
              )
            : ValueListenableBuilder<double>(
                valueListenable: _cupertinoOffset,
                builder: (context, offset, child) {
                  // The header box bottom tracks the content edge, so while the
                  // revealed gap is shorter than the header its centre sits above
                  // the visible area. Shift down so the spinner stays centred in
                  // the gap that is actually on screen.
                  final double shift = offset < widget.height
                      ? (widget.height - offset) / 2.0
                      : 0.0;
                  return Transform.translate(
                    offset: Offset(0.0, shift),
                    child: child,
                  );
                },
                child: ValueListenableBuilder<double>(
                  valueListenable: _cupertinoProgress,
                  builder: (context, progress, _) {
                    return Opacity(
                      opacity: progress.clamp(0.0, 1.0),
                      child: CupertinoActivityIndicator.partiallyRevealed(
                        radius: 14,
                        progress: progress,
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }

  // ─── Android: Material-style indicator (Zero-Rebuild 120Hz + Cached TransformLayer) ───
  Widget _buildMaterialContent(BuildContext context) {
    return SlideTransition(
      position: _materialPositionFactor!,
      child: ScaleTransition(
        scale: _materialScaleFactor,
        child: Align(
          alignment: Alignment.topCenter,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _materialValueAni,
              builder: (context, _) {
                return RefreshProgressIndicator(
                  semanticsLabel: MaterialLocalizations.of(context)
                      .refreshIndicatorSemanticLabel,
                  value: floating ? null : _materialValueAni.value,
                  valueColor: _materialValueColor,
                  backgroundColor: widget.backgroundColor ?? Colors.white,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _cupertinoProgress.dispose();
    _cupertinoOffset.dispose();
    _cupertinoExit.dispose();
    if (!_isApple) {
      _materialValueAni.dispose();
      _materialScaleFactor.dispose();
      _materialPositionController.dispose();
    }
    super.dispose();
  }
}

// ──────────────────────────────────────────────────────────────────────
// PlatformFooter — platform-adaptive footer with retry interaction
// ──────────────────────────────────────────────────────────────────────

/// A platform-adaptive load-more footer.
/// - **iOS**: Minimalist Apple design with CupertinoActivityIndicator and tap-to-retry.
/// - **Android**: Material 3 CircularProgressIndicator with clear status labels.
class PlatformFooter extends LoadIndicator {
  const PlatformFooter({
    super.key,
    super.height = 60.0,
    super.onClick,
    super.loadStyle = LoadStyle.ShowAlways,
    this.idleText,
    this.loadingText,
    this.noMoreText,
    this.failedText,
    this.color,
  });

  final String? idleText;
  final String? loadingText;
  final String? noMoreText;
  final String? failedText;
  final Color? color;

  @override
  State<StatefulWidget> createState() => _PlatformFooterState();
}

class _PlatformFooterState extends LoadIndicatorState<PlatformFooter> {
  bool get _isApple => _isAppleCached;

  /// Resolved once so controllers created in initState are always the ones
  /// disposed, even if the target platform is overridden at runtime.
  late final bool _isAppleCached = _isApplePlatform();

  @override
  Widget buildContent(BuildContext context, LoadStatus? mode) {
    return _isApple
        ? _buildCupertinoFooter(context, mode)
        : _buildMaterialFooter(context, mode);
  }

  // ─── iOS: Clean, minimal — spinner or subtle label ───
  Widget _buildCupertinoFooter(BuildContext context, LoadStatus? mode) {
    final Color secondaryColor =
        CupertinoColors.secondaryLabel.resolveFrom(context);

    Widget body;
    switch (mode) {
      case LoadStatus.loading:
        body = const CupertinoActivityIndicator(radius: 10);
        break;
      case LoadStatus.noMore:
        body = Text(
          widget.noMoreText ?? '— No more —',
          style: TextStyle(
            color: widget.color ?? secondaryColor,
            fontSize: 13,
            fontWeight: FontWeight.w400,
          ),
        );
        break;
      case LoadStatus.failed:
        body = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: handleFooterTap,
          child: Text(
            widget.failedText ?? 'Tap to retry',
            style: TextStyle(
              color: widget.color ?? secondaryColor,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        );
        break;
      case LoadStatus.idle:
      default:
        body = const SizedBox.shrink();
        break;
    }

    return SizedBox(
      height: widget.height,
      child: Center(child: body),
    );
  }

  // ─── Android: Material 3 style with text labels ───
  Widget _buildMaterialFooter(BuildContext context, LoadStatus? mode) {
    // Theme-aware default so the footer stays legible on dark surfaces
    // (a fixed grey.shade600 was nearly invisible on dark backgrounds).
    final Color textColor =
        widget.color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    final TextStyle style = TextStyle(
      color: textColor,
      fontSize: 14,
      fontWeight: FontWeight.w400,
    );

    Widget body;
    switch (mode) {
      case LoadStatus.loading:
        body = Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation(textColor),
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                widget.loadingText ?? 'Loading...',
                style: style,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
        break;
      case LoadStatus.noMore:
        body = Text(
          widget.noMoreText ?? 'No more data',
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
        break;
      case LoadStatus.failed:
        body = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: handleFooterTap,
          child: Text(
            widget.failedText ?? 'Load failed, tap to retry',
            style: style.copyWith(color: Theme.of(context).colorScheme.error),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        );
        break;
      case LoadStatus.idle:
      default:
        body = Text(
          widget.idleText ?? 'Pull up to load more',
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
        break;
    }

    return SizedBox(
      height: widget.height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Center(child: body),
      ),
    );
  }
}
