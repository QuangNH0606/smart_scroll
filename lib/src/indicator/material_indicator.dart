// ignore_for_file: sort_constructors_first, use_late_for_private_fields_and_variables

// ignore: deprecated_member_use
import 'package:flutter/material.dart'
    hide RefreshIndicator, RefreshIndicatorState;
import '../internals/indicator_wrap.dart';
import '../smart_refresher.dart';

// How much the scroll's drag gesture can overshoot the RefreshIndicator's
// displacement; max displacement = _kDragSizeFactorLimit * displacement.
const double _kDragSizeFactorLimit = 1.5;

/// mostly use flutter inner's RefreshIndicator
class MaterialClassicHeader extends RefreshIndicator {
  /// see flutter RefreshIndicator documents,the meaning same with that
  final String? semanticsLabel;

  /// see flutter RefreshIndicator documents,the meaning same with that
  final String? semanticsValue;

  /// see flutter RefreshIndicator documents,the meaning same with that
  final Color? color;

  /// Distance from the top when refreshing
  final double distance;

  /// see flutter RefreshIndicator documents,the meaning same with that
  final Color? backgroundColor;

  const MaterialClassicHeader({
    super.key,
    super.height = 80.0,
    this.semanticsLabel,
    this.semanticsValue,
    this.color,
    super.offset,
    this.distance = 50.0,
    this.backgroundColor,
  }) : super(
          refreshStyle: RefreshStyle.Front,
        );

  @override
  State<StatefulWidget> createState() {
    return _MaterialClassicHeaderState();
  }
}

class _MaterialClassicHeaderState
    extends RefreshIndicatorState<MaterialClassicHeader>
    with TickerProviderStateMixin {
  Animation<Offset>? _positionFactor;
  Animation<Color?>? _valueColor;
  late AnimationController _scaleFactor;
  late AnimationController _positionController;
  late AnimationController _valueAni;

  @protected
  AnimationController createPositionController() {
    return AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @protected
  Animation<Offset> createPositionFactor(AnimationController controller) {
    return controller.drive(
      Tween<Offset>(
        begin: const Offset(0.0, -1.0),
        end: Offset(0.0, widget.height / 44.0),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _valueAni = AnimationController(
      vsync: this,
      value: 0.0,
      lowerBound: 0.0,
      upperBound: 1.0,
      duration: const Duration(milliseconds: 500),
    );
    _positionController = createPositionController();
    _scaleFactor = AnimationController(
      vsync: this,
      value: 1.0,
      lowerBound: 0.0,
      upperBound: 1.0,
      duration: const Duration(milliseconds: 300),
    );
    _positionFactor = createPositionFactor(_positionController);
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    return _buildIndicator(widget.backgroundColor ?? Colors.white);
  }

  Widget _buildIndicator(Color outerColor) {
    return SlideTransition(
      position: _positionFactor!,
      child: ScaleTransition(
        scale: _scaleFactor,
        child: Align(
          alignment: Alignment.topCenter,
          child: AnimatedBuilder(
            animation: _valueAni,
            builder: (context, _) {
              return RefreshProgressIndicator(
                semanticsLabel: widget.semanticsLabel ??
                    MaterialLocalizations.of(context)
                        .refreshIndicatorSemanticLabel,
                semanticsValue: widget.semanticsValue,
                value: floating ? null : _valueAni.value,
                valueColor: _valueColor,
                backgroundColor: outerColor,
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  void onOffsetChange(double offset) {
    if (!floating) {
      final double progress =
          (offset / configuration!.headerTriggerDistance).clamp(0.0, 1.0);
      _valueAni.value = progress;
      _positionController.value = progress;
    }
  }

  @override
  void onModeChange(RefreshStatus? mode) {
    if (mode == RefreshStatus.refreshing) {
      _positionController.value = widget.distance / widget.height;
      _scaleFactor.value = 1;
    }
    super.onModeChange(mode);
  }

  @override
  void resetValue() {
    _scaleFactor.value = 1.0;
    _positionController.value = 0.0;
    _valueAni.value = 0.0;
    super.resetValue();
  }

  @override
  void didChangeDependencies() {
    final ThemeData theme = Theme.of(context);
    _valueColor = _positionController.drive(
      ColorTween(
        begin: (widget.color ?? theme.primaryColor).withValues(alpha: 0.0),
        end: (widget.color ?? theme.primaryColor).withValues(alpha: 1.0),
      ).chain(
          CurveTween(curve: const Interval(0.0, 1.0 / _kDragSizeFactorLimit))),
    );
    super.didChangeDependencies();
  }

  @override
  Future<void> readyToRefresh() {
    return _positionController.animateTo(widget.distance / widget.height);
  }

  @override
  Future<void> endRefresh() {
    return _scaleFactor.animateTo(0.0);
  }

  @override
  void dispose() {
    _valueAni.dispose();
    _scaleFactor.dispose();
    _positionController.dispose();
    super.dispose();
  }
}

class WaterDropMaterialHeader extends MaterialClassicHeader {
  const WaterDropMaterialHeader({
    super.key,
    super.semanticsLabel,
    super.distance = 60.0,
    super.offset,
    super.semanticsValue,
    Color super.color = Colors.white,
    super.backgroundColor,
  }) : super(height: 80.0);

  @override
  State<StatefulWidget> createState() {
    return _WaterDropMaterialHeaderState();
  }
}

class _WaterDropMaterialHeaderState extends _MaterialClassicHeaderState {
  AnimationController? _bezierController;
  bool _showWater = false;

  @override
  AnimationController createPositionController() {
    return AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      upperBound: 1.0,
      lowerBound: 0.0,
      value: 0.0,
    );
  }

  @override
  Animation<Offset> createPositionFactor(AnimationController controller) {
    return controller.drive(
      Tween<Offset>(
        begin: const Offset(0.0, -0.5),
        end: const Offset(0.0, 1.5),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _bezierController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      upperBound: 1.5,
      lowerBound: 0.0,
      value: 0.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ThemeData theme = Theme.of(context);
    _valueColor = _positionController.drive(
      ColorTween(
        begin: (widget.color ?? theme.primaryColor).withValues(alpha: 0.0),
        end: (widget.color ?? theme.primaryColor).withValues(alpha: 1.0),
      ).chain(
          CurveTween(curve: const Interval(0.0, 1.0 / _kDragSizeFactorLimit))),
    );
  }

  @override
  Future<void> readyToRefresh() {
    _bezierController!.value = 1.01;
    _showWater = true;
    _bezierController!.animateTo(1.5,
        curve: Curves.bounceOut, duration: const Duration(milliseconds: 550));
    return _positionController
        .animateTo(widget.distance / widget.height,
            curve: Curves.bounceOut,
            duration: const Duration(milliseconds: 550))
        .then((_) {
      _showWater = false;
    });
  }

  @override
  Future<void> endRefresh() {
    _showWater = false;
    return super.endRefresh();
  }

  @override
  void resetValue() {
    _bezierController!.reset();
    super.resetValue();
  }

  @override
  void dispose() {
    _bezierController!.dispose();
    super.dispose();
  }

  @override
  void onOffsetChange(double offset) {
    offset = offset > 80.0 ? 80.0 : offset;

    if (!floating) {
      final double bVal =
          (offset / configuration!.headerTriggerDistance).clamp(0.0, 1.5);
      _bezierController!.value = bVal;
      _valueAni.value = bVal.clamp(0.0, 1.0);
      _positionController.value = (bVal * 0.3).clamp(0.0, 1.0);
      _scaleFactor.value =
          offset < 40.0 ? 0.0 : ((bVal - 0.5) * 2 + 0.5).clamp(0.0, 1.0);
    }
  }

  @override
  Widget buildContent(BuildContext context, RefreshStatus? mode) {
    final Color primaryBg =
        widget.backgroundColor ?? Theme.of(context).primaryColor;
    return SizedBox(
      height: 100.0,
      child: Stack(
        children: <Widget>[
          CustomPaint(
            painter: _BezierPainter(
              listener: _bezierController,
              color: primaryBg,
            ),
            child: const SizedBox.expand(),
          ),
          CustomPaint(
            painter: _showWater
                ? _WaterPainter(
                    ratio: widget.distance / widget.height,
                    color: primaryBg,
                    listener: _positionFactor,
                  )
                : null,
            child: _buildIndicator(primaryBg),
          )
        ],
      ),
    );
  }
}

class _WaterPainter extends CustomPainter {
  final Color? color;
  final Animation<Offset>? listener;
  final Paint _paint = Paint();
  final Path _path = Path();

  Offset get offset => listener!.value;
  final double? ratio;

  _WaterPainter({this.color, this.listener, this.ratio})
      : super(repaint: listener);

  @override
  void paint(Canvas canvas, Size size) {
    _paint.color = color!;
    _path.reset();
    _path.moveTo(size.width / 2 - 20.0, offset.dy * 100.0 + 20.0);
    _path.conicTo(
        size.width / 2,
        offset.dy * 100.0 - 70.0 * (ratio! - offset.dy),
        size.width / 2 + 20.0,
        offset.dy * 100.0 + 20.0,
        10.0 * (ratio! - offset.dy));
    canvas.drawPath(_path, _paint);
  }

  @override
  bool shouldRepaint(_WaterPainter oldDelegate) {
    return color != oldDelegate.color ||
        ratio != oldDelegate.ratio ||
        offset != oldDelegate.offset;
  }
}

class _BezierPainter extends CustomPainter {
  final AnimationController? listener;
  final Color? color;
  final Paint _paint = Paint();
  final Path _path = Path();

  double get value => listener!.value;

  _BezierPainter({this.listener, this.color}) : super(repaint: listener);

  @override
  void paint(Canvas canvas, Size size) {
    final double middleX = size.width / 2;
    _paint.color = color!;
    _path.reset();
    if (value < 0.5) {
      _path.moveTo(0.0, 0.0);
      _path.quadraticBezierTo(middleX, 70.0 * value, size.width, 0.0);
      canvas.drawPath(_path, _paint);
    } else if (value <= 1.0) {
      final double offsetY = 60.0 * (value - 0.5) + 20.0;
      _path.moveTo(0.0, 0.0);
      _path.quadraticBezierTo(middleX + 40.0 * (value - 0.5),
          40.0 - 40.0 * value, middleX - 10.0, offsetY);
      _path.lineTo(middleX + 10.0, offsetY);
      _path.quadraticBezierTo(
          middleX - 40.0 * (value - 0.5), 40.0 - 40.0 * value, size.width, 0.0);
      _path.lineTo(0.0, 0.0);
      canvas.drawPath(_path, _paint);
    } else {
      _path.moveTo(0.0, 0.0);
      _path.conicTo(middleX, 60.0 * (1.5 - value), size.width, 0.0, 5.0);
      canvas.drawPath(_path, _paint);
    }
  }

  @override
  bool shouldRepaint(_BezierPainter oldDelegate) {
    return color != oldDelegate.color || oldDelegate.value != value;
  }
}
