// ignore_for_file: constant_identifier_names

import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import 'package:flutter/physics.dart';
import 'package:smart_scroll/smart_scroll.dart';

enum BezierDismissType { None, RectSpread, ScaleToCenter }

enum BezierCircleType { Raidal, Progress }

/// bezier container,if you need to implements indicator with bezier ,you can use consider about use this
/// this will add the bezier container effect
///
/// See also:
///
/// [BezierCircleHeader], bezier container +circle progress indicator
class BezierHeader extends RefreshIndicator {
  const BezierHeader(
      {super.key,
      this.child = const Text(''),
      this.onOffsetChange,
      this.onModeChange,
      this.readyRefresh,
      this.enableChildOverflow = false,
      this.endRefresh,
      this.onResetValue,
      this.dismissType = BezierDismissType.RectSpread,
      this.rectHeight = 70,
      this.bezierColor})
      : super(refreshStyle: RefreshStyle.UnFollow, height: rectHeight);
  final OffsetCallBack? onOffsetChange;
  final ModeChangeCallBack<RefreshStatus>? onModeChange;
  final VoidFutureCallBack? readyRefresh, endRefresh;
  final VoidCallback? onResetValue;
  final Color? bezierColor;
  // decide how to behave when bezier is ready to dismiss
  final BezierDismissType dismissType;
  final bool enableChildOverflow;
  final Widget child;
  // container height(not contain bezier)
  final double rectHeight;

  @override
  State<StatefulWidget> createState() {
    return _BezierHeaderState();
  }
}

class _BezierHeaderState extends RefreshIndicatorState<BezierHeader>
    with TickerProviderStateMixin {
  late AnimationController _beizerBounceCtl, _bezierDismissCtl;
  late Listenable _mergedBezierAnimation;

  @override
  void initState() {
    _beizerBounceCtl = AnimationController(
        vsync: this, lowerBound: -10, upperBound: 50, value: 0);
    _bezierDismissCtl = AnimationController(vsync: this);
    _mergedBezierAnimation =
        Listenable.merge(<Listenable>[_beizerBounceCtl, _bezierDismissCtl]);
    super.initState();
  }

  @override
  void onOffsetChange(double offset) {
    if (widget.onOffsetChange != null) {
      widget.onOffsetChange!(offset);
    }
    if (!_beizerBounceCtl.isAnimating || (!floating)) {
      _beizerBounceCtl.value = math.max(0, offset - widget.rectHeight);
    }
  }

  @override
  void onModeChange(RefreshStatus? mode) {
    if (widget.onModeChange != null) {
      widget.onModeChange!(mode);
    }
    super.onModeChange(mode);
  }

  @override
  void dispose() {
    _bezierDismissCtl.dispose();
    _beizerBounceCtl.dispose();
    super.dispose();
  }

  @override
  Future<void> readyToRefresh() {
    final Simulation simulation = SpringSimulation(
        const SpringDescription(
          mass: 3.4,
          stiffness: 10000.5,
          damping: 6,
        ),
        _beizerBounceCtl.value,
        0,
        1000);
    _beizerBounceCtl.animateWith(simulation);
    if (widget.readyRefresh != null) {
      return widget.readyRefresh!();
    }
    return super.readyToRefresh();
  }

  @override
  Future<void> endRefresh() async {
    if (widget.endRefresh != null) {
      await widget.endRefresh!();
    }
    return _bezierDismissCtl.animateTo(1.0,
        duration: const Duration(milliseconds: 200));
  }

  @override
  void resetValue() {
    _bezierDismissCtl.reset();
    _beizerBounceCtl.value = 0;
    if (widget.onResetValue != null) {
      widget.onResetValue!();
    }
    super.resetValue();
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    final Color surfaceColor =
        widget.bezierColor ?? Theme.of(context).primaryColor;
    return Stack(
      children: <Widget>[
        Positioned(
          bottom: -50,
          top: 0,
          left: 0,
          right: 0,
          child: CustomPaint(
            painter: _CombinedBezierSurfacePainter(
              repaint: _mergedBezierAnimation,
              bounceCtl: _beizerBounceCtl,
              dismissCtl: _bezierDismissCtl,
              dismissType: widget.dismissType,
              startOffsetY: widget.rectHeight,
              color: surfaceColor,
            ),
            child: SizedBox(height: widget.rectHeight + 30),
          ),
        ),
        AnimatedBuilder(
          animation: _beizerBounceCtl,
          builder: (_, __) {
            final double containerHeight = (_beizerBounceCtl.isAnimating ||
                        mode == RefreshStatus.refreshing
                    ? 0
                    : math.max(0, _beizerBounceCtl.value)) +
                widget.rectHeight;
            if (!widget.enableChildOverflow) {
              return ClipRect(
                child: SizedBox(
                  height: containerHeight,
                  child: widget.child,
                ),
              );
            }
            return SizedBox(
              height: containerHeight,
              child: widget.child,
            );
          },
        ),
      ],
    );
  }
}

/// Zero-ClipPath, pooled-Path GPU painter replacing nested double [ClipPath] widgets.
class _CombinedBezierSurfacePainter extends CustomPainter {
  _CombinedBezierSurfacePainter({
    required Listenable repaint,
    required this.bounceCtl,
    required this.dismissCtl,
    required this.dismissType,
    required this.startOffsetY,
    required this.color,
  }) : super(repaint: repaint);

  final Animation<double> bounceCtl;
  final Animation<double> dismissCtl;
  final BezierDismissType dismissType;
  final double startOffsetY;
  final Color color;

  final Paint _paint = Paint();
  final Path _bezierPath = Path();
  final Path _dismissMaskPath = Path();

  @override
  void paint(Canvas canvas, Size size) {
    final double dismissVal = dismissCtl.value;
    if (dismissVal >= 1.0 && dismissType != BezierDismissType.None) {
      return;
    }

    _paint.color = color;
    _bezierPath.reset();
    _bezierPath.moveTo(0, 0);
    _bezierPath.lineTo(0, startOffsetY);
    _bezierPath.quadraticBezierTo(
      size.width / 2,
      startOffsetY + bounceCtl.value * 2,
      size.width,
      startOffsetY,
    );
    _bezierPath.lineTo(size.width, 0);
    _bezierPath.close();

    if (dismissType == BezierDismissType.None || dismissVal <= 0.0) {
      canvas.drawPath(_bezierPath, _paint);
      return;
    }

    _dismissMaskPath.reset();
    if (dismissType == BezierDismissType.RectSpread) {
      final double halfWidth = size.width / 2;
      final double leftEdge = halfWidth - dismissVal * halfWidth;
      final double rightEdge = halfWidth + dismissVal * halfWidth;
      _dismissMaskPath.addRect(Rect.fromLTRB(0, 0, leftEdge, size.height));
      _dismissMaskPath
          .addRect(Rect.fromLTRB(rightEdge, 0, size.width, size.height));
    } else {
      final double maxExtent =
          math.max(size.width, size.height) * (1.0 - dismissVal);
      _dismissMaskPath.addOval(
        Rect.fromCircle(
          center: Offset(size.width / 2, size.height / 2),
          radius: maxExtent / 2,
        ),
      );
    }

    final Path combined = Path.combine(
      PathOperation.intersect,
      _bezierPath,
      _dismissMaskPath,
    );
    canvas.drawPath(combined, _paint);
  }

  @override
  bool shouldRepaint(_CombinedBezierSurfacePainter oldDelegate) {
    return color != oldDelegate.color ||
        dismissType != oldDelegate.dismissType ||
        startOffsetY != oldDelegate.startOffsetY;
  }
}

/// bezier + circle indicator,you can use this directly
///
///simple usage
///```dart
///header: BezierCircleHeader(
///bezierColor: Colors.red,
///circleColor: Colors.amber,
///dismissType: BezierDismissType.ScaleToCenter,
///circleType: BezierCircleType.Raidal,
///)
///```
class BezierCircleHeader extends StatefulWidget {
  const BezierCircleHeader(
      {super.key,
      this.bezierColor,
      this.rectHeight = 70,
      this.circleColor = Colors.white,
      this.enableChildOverflow = false,
      this.dismissType = BezierDismissType.RectSpread,
      this.circleType = BezierCircleType.Progress,
      this.circleRadius = 12});
  final Color? bezierColor;
  // two style:radial or progress
  final BezierCircleType circleType;

  final double rectHeight;

  final Color circleColor;

  final double circleRadius;

  final bool enableChildOverflow;

  final BezierDismissType dismissType;

  @override
  State<StatefulWidget> createState() {
    return _BezierCircleHeaderState();
  }
}

class _BezierCircleHeaderState extends State<BezierCircleHeader>
    with TickerProviderStateMixin {
  RefreshStatus mode = RefreshStatus.idle;
  late AnimationController _childMoveCtl;
  late Tween<Alignment> _childMoveTween;
  late AnimationController _dismissCtrl;
  late Tween<Offset> _disMissTween;
  late AnimationController _radialCtrl;

  @override
  void initState() {
    _dismissCtrl = AnimationController(vsync: this);
    _childMoveCtl = AnimationController(vsync: this);
    _radialCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 500));
    _childMoveTween =
        AlignmentTween(begin: Alignment.bottomCenter, end: Alignment.center);
    _disMissTween = Tween<Offset>(
        begin: const Offset(0.0, 0.0), end: const Offset(0.0, 1.5));
    super.initState();
  }

  @override
  void dispose() {
    _dismissCtrl.dispose();
    _childMoveCtl.dispose();
    _radialCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BezierHeader(
      bezierColor: widget.bezierColor,
      rectHeight: widget.rectHeight,
      dismissType: widget.dismissType,
      enableChildOverflow: widget.enableChildOverflow,
      readyRefresh: () async {
        await _childMoveCtl.animateTo(1.0,
            duration: const Duration(milliseconds: 300));
      },
      onResetValue: () {
        _dismissCtrl.value = 0;
        _childMoveCtl.reset();
      },
      onModeChange: (m) {
        mode = m ?? RefreshStatus.idle;
        if (m == RefreshStatus.refreshing) {
          _radialCtrl.repeat(period: const Duration(milliseconds: 500));
        }
        setState(() {});
      },
      endRefresh: () async {
        _radialCtrl.reset();
        await _dismissCtrl.animateTo(1,
            duration: const Duration(milliseconds: 550));
      },
      child: SlideTransition(
        position: _disMissTween.animate(_dismissCtrl),
        child: AlignTransition(
          alignment: _childMoveCtl.drive(_childMoveTween),
          child: widget.circleType == BezierCircleType.Progress
              ? SizedBox(
                  height: widget.circleRadius * 2 + 5,
                  child: Stack(
                    children: <Widget>[
                      Center(
                        child: Container(
                          height: widget.circleRadius * 2,
                          decoration: BoxDecoration(
                              color: widget.circleColor,
                              shape: BoxShape.circle),
                        ),
                      ),
                      Center(
                        child: SizedBox(
                          height: widget.circleRadius * 2 + 5,
                          width: widget.circleRadius * 2 + 5,
                          child: CircularProgressIndicator(
                            valueColor: mode == RefreshStatus.refreshing
                                ? AlwaysStoppedAnimation(widget.circleColor)
                                : const AlwaysStoppedAnimation(
                                    Colors.transparent),
                            strokeWidth: 2,
                          ),
                        ),
                      )
                    ],
                  ),
                )
              : SizedBox(
                  height: widget.circleRadius * 2,
                  child: CustomPaint(
                    painter: _RaiDalPainter(
                      animation: _radialCtrl,
                      circleColor: widget.circleColor,
                      circleRadius: widget.circleRadius,
                      refreshing: mode == RefreshStatus.refreshing,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _RaiDalPainter extends CustomPainter {
  _RaiDalPainter({
    required this.animation,
    this.circleColor,
    this.circleRadius,
    this.refreshing,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Color? circleColor;
  final double? circleRadius;
  final bool? refreshing;
  final Paint _paint = Paint()
    ..strokeWidth = 2
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final double value = animation.value;
    final Offset center = Offset(size.width / 2, size.height / 2);
    final Rect innerRect =
        Rect.fromCircle(center: center, radius: circleRadius!);
    final Rect outerRect =
        Rect.fromCircle(center: center, radius: circleRadius! + 3);

    _paint
      ..color = circleColor!
      ..style = PaintingStyle.stroke;
    if (refreshing!) {
      canvas.drawArc(outerRect, -math.pi / 2, math.pi * 4, false, _paint);
    }
    _paint.style = PaintingStyle.fill;
    canvas.drawArc(innerRect, -math.pi / 2, math.pi * 4, true, _paint);
    _paint.color = const Color.fromRGBO(233, 233, 233, 0.8);
    canvas.drawArc(innerRect, -math.pi / 2, math.pi * 4 * value, true, _paint);
    _paint.style = PaintingStyle.stroke;
    if (refreshing!) {
      canvas.drawArc(
          outerRect, -math.pi / 2, math.pi * 4 * value, false, _paint);
    }
  }

  @override
  bool shouldRepaint(_RaiDalPainter oldDelegate) {
    return circleColor != oldDelegate.circleColor ||
        circleRadius != oldDelegate.circleRadius ||
        refreshing != oldDelegate.refreshing;
  }
}
