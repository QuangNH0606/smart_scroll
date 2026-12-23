import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../smart_refresher.dart';

/// Protects memory and 120Hz frame budgets during ultra-fast fling gestures
/// and OS memory-pressure warnings.
///
/// When an item enters the viewport while scroll velocity exceeds
/// [velocityThreshold] (default `4200 px/s`), [FastScrollShield] renders a
/// lightweight [placeholder] instead of decoding heavy network/file images or
/// mounting complex subtrees that will leave the screen in `< 16ms`. As soon as
/// scroll velocity decelerates below [velocityThreshold] (or scrolling stops),
/// visible items automatically hydrate into [child].
///
/// Once an item has hydrated, it stays hydrated while mounted so normal reading
/// never flickers.
class FastScrollShield extends StatefulWidget {
  const FastScrollShield({
    super.key,
    required this.child,
    required this.placeholder,
    this.velocityThreshold = 4200.0,
  }) : assert(velocityThreshold > 0);

  /// Heavy item widget (e.g. high-res image card, video preview, rich chart).
  final Widget child;

  /// Ultra-lightweight skeleton widget rendered if mounted mid-high-speed-fling.
  final Widget placeholder;

  /// Velocity threshold in logical pixels/second above which newly entering
  /// items defer hydration until deceleration.
  final double velocityThreshold;

  @override
  State<FastScrollShield> createState() => _FastScrollShieldState();
}

class _FastScrollShieldState extends State<FastScrollShield> {
  bool _isHydrated = false;
  ScrollPosition? _position;
  RefreshNotifier<bool>? _sharedFlingNotifier;
  SmartScrollState? _smartScrollState;

  double _readCurrentVelocityAbs() {
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    final ScrollActivity? activity = _position?.activity;
    if (activity is IdleScrollActivity) {
      return 0.0;
    }
    if (activity != null && activity.velocity != 0.0) {
      return activity.velocity.abs();
    }
    final double? controllerVelocity =
        _smartScrollState?.effectiveController.scrollVelocity;
    if (controllerVelocity != null) {
      return controllerVelocity.abs();
    }
    return 0.0;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isHydrated) return;

    _smartScrollState = SmartScroll.ofState(context);
    final ScrollPosition? newPosition = Scrollable.maybeOf(context)?.position;
    _position = newPosition;

    final RefreshNotifier<bool>? flingBus =
        _smartScrollState?.effectiveController.fastFlingShieldActive;

    // Fast path: 99% of frames are below ultra-fast fling threshold -> 0 listeners!
    final bool currentlyFast =
        flingBus != null && widget.velocityThreshold == 4200.0
            ? flingBus.value
            : (_readCurrentVelocityAbs() > widget.velocityThreshold);

    if (!currentlyFast) {
      _isHydrated = true;
      _detachListeners();
      return;
    }

    // Zero-per-pixel listener mode: subscribe ONLY to discrete transition signals
    // (shared hysteresis boolean + scroll-end notifier), NEVER ScrollPosition per-pixel!
    _detachListeners();
    _position = newPosition;
    _sharedFlingNotifier = flingBus;
    _sharedFlingNotifier?.addListener(_onFlingStateTransition);
    _position?.isScrollingNotifier.addListener(_onFlingStateTransition);
  }

  @override
  void didUpdateWidget(covariant FastScrollShield oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isHydrated &&
        widget.velocityThreshold != oldWidget.velocityThreshold) {
      _onFlingStateTransition();
    }
  }

  void _onFlingStateTransition() {
    if (_isHydrated || !mounted) {
      _detachListeners();
      return;
    }
    final bool scrollStopped = _position?.isScrollingNotifier.value == false;
    final bool busReleased = _sharedFlingNotifier != null &&
        widget.velocityThreshold == 4200.0 &&
        !_sharedFlingNotifier!.value;
    final bool belowThreshold = scrollStopped ||
        busReleased ||
        _readCurrentVelocityAbs() <= widget.velocityThreshold;

    if (belowThreshold) {
      _detachListeners();
      final phase = SchedulerBinding.instance.schedulerPhase;
      if (phase == SchedulerPhase.persistentCallbacks ||
          phase == SchedulerPhase.midFrameMicrotasks) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_isHydrated) {
            setState(() {
              _isHydrated = true;
            });
          }
        });
      } else {
        setState(() {
          _isHydrated = true;
        });
      }
    }
  }

  void _detachListeners() {
    _sharedFlingNotifier?.removeListener(_onFlingStateTransition);
    _sharedFlingNotifier = null;
    _position?.isScrollingNotifier.removeListener(_onFlingStateTransition);
    _position = null;
  }

  @override
  void dispose() {
    _detachListeners();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _isHydrated ? widget.child : widget.placeholder;
  }
}

/// Lifecycle memory governor that listens to OS `didHaveMemoryPressure` signals
/// and trims Flutter's [ImageCache] before iOS/Android terminates the process (OOM).
class SmartScrollMemoryGovernor extends StatefulWidget {
  const SmartScrollMemoryGovernor({
    super.key,
    required this.child,
    this.maxCacheImages = 100,
    this.maxCacheBytes = 50 << 20, // 50 MiB
    this.clearLiveImagesOnPressure = false,
    this.onMemoryPressure,
  });

  final Widget child;

  /// Target maximum cached decoded images during normal operation.
  final int maxCacheImages;

  /// Target maximum decoded image cache byte budget during normal operation.
  final int maxCacheBytes;

  /// Whether to also clear live image references under critical OS memory pressure.
  final bool clearLiveImagesOnPressure;

  /// Optional telemetry hook invoked when OS memory pressure is handled.
  final VoidCallback? onMemoryPressure;

  @override
  State<SmartScrollMemoryGovernor> createState() =>
      _SmartScrollMemoryGovernorState();
}

class _SmartScrollMemoryGovernorState extends State<SmartScrollMemoryGovernor>
    with WidgetsBindingObserver {
  static final List<_SmartScrollMemoryGovernorState> _activeGovernors =
      <_SmartScrollMemoryGovernorState>[];
  static int? _baselineMaxCount;
  static int? _baselineMaxBytes;

  static void _syncGlobalImageCache() {
    final ImageCache cache = PaintingBinding.instance.imageCache;
    if (_activeGovernors.isEmpty) {
      if (_baselineMaxCount != null) {
        cache.maximumSize = _baselineMaxCount!;
        _baselineMaxCount = null;
      }
      if (_baselineMaxBytes != null) {
        cache.maximumSizeBytes = _baselineMaxBytes!;
        _baselineMaxBytes = null;
      }
      return;
    }
    final _SmartScrollMemoryGovernorState top = _activeGovernors.last;
    cache.maximumSize = top.widget.maxCacheImages;
    cache.maximumSizeBytes = top.widget.maxCacheBytes;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_activeGovernors.isEmpty) {
      final ImageCache cache = PaintingBinding.instance.imageCache;
      _baselineMaxCount = cache.maximumSize;
      _baselineMaxBytes = cache.maximumSizeBytes;
    }
    _activeGovernors.add(this);
    _syncGlobalImageCache();
  }

  @override
  void didUpdateWidget(covariant SmartScrollMemoryGovernor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.maxCacheImages != oldWidget.maxCacheImages ||
        widget.maxCacheBytes != oldWidget.maxCacheBytes) {
      _syncGlobalImageCache();
    }
  }

  @override
  void didHaveMemoryPressure() {
    // Only the topmost active governor clears the global cache once per OS signal,
    // while every mounted governor notifies its own telemetry callback.
    if (_activeGovernors.isNotEmpty && identical(_activeGovernors.last, this)) {
      final ImageCache cache = PaintingBinding.instance.imageCache;
      cache.clear();
      if (_activeGovernors.any((g) => g.widget.clearLiveImagesOnPressure)) {
        cache.clearLiveImages();
      }
    }
    widget.onMemoryPressure?.call();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activeGovernors.remove(this);
    _syncGlobalImageCache();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
