import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/painting.dart' as flutter show BoxShadow;

import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show Style, Transform;
import '../../component/theme.dart' show ThemeType;
import '../../div/index.dart' show Div;
import '../../progress/index.dart' show Progress;
import '../scroll.dart' show Refresher, RefreshIndicatorStatus, RefreshSnapshot;

/// 将手指拉距换算为卡片行程。
const double _kDragRate = 0.5;

/// CIRCLE_DIAMETER：圆形卡片直径（dp）。
const double _kCircleDiameter = 40.0;

/// MAX_PROGRESS_ANGLE：拉出期弧长上限（圈数）。
const double _kMaxProgressAngle = 0.8;

/// Android 圆环线宽。
const double _kStrokeWidth = 2.5;

/// Android 风格下拉刷新，对齐官方 androidx SwipeRefreshLayout。
///
/// 内容不动，圆形卡片从视口外滑入：手指行程经 0.5 阻尼，到达触发距离前线性推进，
/// 之后进入弹弓张力段；松手达标后停靠并播放不定进度动画，完成后原地缩小消失，未达标滑回视口外。
class AndroidRefresher extends Refresher {
  /// 创建独立的悬浮圆环刷新器，可通过 [show] 主动刷新。
  AndroidRefresher({this.distanceToTrigger = 64.0, this.color, this.bgColor});

  /// 阻尼后的触发行程，官方默认 64；同时是弹弓张力段的基准距离。
  final double distanceToTrigger;

  /// 换算回手指的原始拉距；停靠位与它相同，位移公式在该点正好是官方停靠位置。
  @override
  double get triggerExtent => distanceToTrigger / _kDragRate;

  /// 箭头与圆环的颜色，默认使用主题色。
  final Color? color;

  /// 卡片背景色，null 使用官方浅色背景。
  final Color? bgColor;

  @override
  Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot) {
    return _RefreshIndicator(
      snapshot: snapshot,
      distanceToTrigger: distanceToTrigger,
      color: color ?? Div.of(context).getVar<Color>(ThemeType.primary) ?? const Color(0xff409eff),
      bgColor: bgColor ?? const Color(0xfffafafa),
    );
  }
}

class _RefreshIndicator extends StatelessWidget {
  const _RefreshIndicator({
    required this.snapshot,
    required this.distanceToTrigger,
    required this.color,
    required this.bgColor,
  });

  final ValueListenable<RefreshSnapshot> snapshot;
  final double distanceToTrigger;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<RefreshSnapshot>(
    valueListenable: snapshot,
    builder: (_, value, _) => _buildIndicator(value),
  );

  Widget _buildIndicator(RefreshSnapshot snapshot) {
    if (snapshot.status == null) {
      return const Div(style: Style(width: 0, height: 0));
    }

    // 官方 moveSpinner() 逐式复刻。
    final overscroll = snapshot.pulledExtent * _kDragRate;
    final slingshot = distanceToTrigger;
    final dragPercent = math.min(1.0, overscroll / slingshot);
    final adjusted = math.max(dragPercent - 0.4, 0.0) * 5 / 3;
    final extraOs = math.max(0.0, overscroll - slingshot);
    final tensionSlingshotPercent = math.max(0.0, math.min(extraOs, slingshot * 2) / slingshot);
    final q = tensionSlingshotPercent / 4;
    final tensionPercent = (q - q * q) * 2.0;
    final extraMove = slingshot * tensionPercent * 2;
    var travel = -_kCircleDiameter + slingshot * dragPercent + extraMove;
    var scale = 1.0;
    if (snapshot.status == RefreshIndicatorStatus.done) {
      travel = slingshot - _kCircleDiameter;
      scale = math.max(snapshot.progress, 0.001);
    }
    final canceling = snapshot.status == RefreshIndicatorStatus.canceled;
    final endTrim = canceling ? 0.0 : _kMaxProgressAngle * adjusted.clamp(0.0, 1.0);
    final ringRotation = canceling ? 0.0 : (-0.25 + 0.4 * adjusted + tensionPercent * 2) * 0.5;

    return Div(
      style: const Style(alignment: Alignment.topCenter, pointerEvents: .none),
      child: Div(
        style: Style(
          width: _kCircleDiameter,
          height: _kCircleDiameter,
          bgColor: bgColor,
          borderRadius: .all(Radius.circular(_kCircleDiameter / 2)),
          boxShadow: [flutter.BoxShadow(color: const Color(0x2e000000), blurRadius: 5, offset: const Offset(0, 2))],
          transform: .matrix(scale, 0, 0, scale, 0, travel),
          alignment: .center,
        ),
        child: Div(
          style: Style(
            opacity: snapshot.status == RefreshIndicatorStatus.drag || canceling ? 0.3 : 1.0,
            transition: const [.all(Duration(milliseconds: 300))],
          ),
          child: _AndroidRefreshSpinner(
            status: snapshot.status,
            color: color,
            endTrim: endTrim,
            rotation: ringRotation,
          ),
        ),
      ),
    );
  }
}

/// 下拉时按手势绘制确定进度，松手后将箭头收拢到圆环的起点。
class _AndroidRefreshSpinner extends StatefulWidget {
  const _AndroidRefreshSpinner({
    required this.status,
    required this.color,
    required this.endTrim,
    required this.rotation,
  });

  final RefreshIndicatorStatus? status;
  final Color color;
  final double endTrim;
  final double rotation;

  bool get loading => status == .refresh || status == .done;

  @override
  State<_AndroidRefreshSpinner> createState() => _AndroidRefreshSpinnerState();
}

class _AndroidRefreshSpinnerState extends State<_AndroidRefreshSpinner> {
  // 停靠时拉距仍在变化，收拢动画从松手这一帧的弧线开始。
  late double arc = widget.endTrim;
  late double turns = widget.rotation;

  @override
  void didUpdateWidget(_AndroidRefreshSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading && !oldWidget.loading) {
      arc = widget.endTrim;
      turns = widget.rotation;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget ring;
    if (!widget.loading) {
      ring = _ring(widget.endTrim, widget.rotation, widget.endTrim / _kMaxProgressAngle);
    } else if (arc == 0) {
      ring = _ring();
    } else {
      ring = TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 666),
        builder: (_, t, _) {
          if (t == 1) return _ring();
          // 多转一圈后停在 12 点，接上 Progress 的起始角度。
          final start = turns + (1.75 - turns) * t;
          return _ring(arc * (1 - t), start, math.max(0, 1 - 4 * t));
        },
      );
    }
    return Div(
      style: Style(width: _kCircleDiameter, height: _kCircleDiameter),
      child: Div(
        style: Style(alignment: Alignment.center),
        child: ring,
      ),
    );
  }

  Widget _ring([double? value, double turns = -.25, double arrowScale = 0]) {
    return Div(
      style: Style(transform: Transform.rotate((turns + .25) * 2 * math.pi)),
      child: Progress.circle(
        color: widget.color,
        value: value,
        max: 1,
        duration: Duration.zero,
        strokeWidth: _kStrokeWidth,
        style: const Style(width: 20, height: 20, borderRadius: BorderRadius.zero),
        foregroundPainter: arrowScale > 0 ? _Arrow(widget.color, value!, arrowScale) : null,
      ),
    );
  }
}

/// 箭头沿弧线末端的切线绘制，圆环及加载动画由 Progress 绘制。
class _Arrow extends CustomPainter {
  const _Arrow(this.color, this.progress, this.scale);

  final Color color;
  final double progress;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = (size.shortestSide - _kStrokeWidth) / 2;
    final center = size.center(Offset.zero);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate((progress - .25) * 2 * math.pi);
    canvas.translate(radius, _kStrokeWidth / 2);
    canvas.scale(scale);
    final path = Path()
      ..moveTo(-5, 0)
      ..lineTo(5, 0)
      ..lineTo(0, 5)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Arrow oldDelegate) =>
      color != oldDelegate.color || progress != oldDelegate.progress || scale != oldDelegate.scale;
}
