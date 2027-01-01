import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;

import '../../../../flutter_widgets.dart';
import '../../../components/app/index.dart' show ThemeType;
import '../../div/index.dart' show Div;
import '../../progress/index.dart' show Progress;
import 'refresher.dart' show Refresher, RefreshSnapshot;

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
  /// 创建可共享的悬浮圆环刷新配置。
  const AndroidRefresher({this.distanceToTrigger = 64.0, this.color, this.bgColor});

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
    final ink = color ?? Div.of(context).getVar<Color>(ThemeType.primary) ?? const Color(0xff409eff);
    return ValueListenableBuilder(
      valueListenable: snapshot,
      builder: (_, value, _) => value.status == null ? const SizedBox.shrink() : _card(value, ink),
    );
  }

  /// 按 SwipeRefreshLayout 的触发距离归一化：前一段线性滑入，超出部分按弹弓张力折算。
  Widget _card(RefreshSnapshot snapshot, Color ink) {
    final status = snapshot.status;
    final done = status == .done;
    final canceled = status == .canceled;
    final ratio = snapshot.pulledExtent * _kDragRate / distanceToTrigger;
    final drag = ratio.clamp(0.0, 1.0);
    final q = (ratio - 1).clamp(0.0, 2.0) / 4;
    final tension = 4 * q * (1 - q);
    final travel = distanceToTrigger * (done ? 1.0 : drag + tension) - _kCircleDiameter;
    final scale = done ? math.max(snapshot.progress, .001) : 1.0;
    // 拉距前 40% 不画弧，取消后只滑出空卡片。
    final progress = canceled ? 0.0 : ((drag - .4) / .6).clamp(0.0, 1.0);
    final turns = canceled ? 0.0 : (-.25 + .4 * progress + tension) / 2;
    return Div(
      style: const .new(alignment: .topCenter),
      child: Div(
        style: .new(
          width: _kCircleDiameter,
          height: _kCircleDiameter,
          bgColor: bgColor ?? const .new(0xfffafafa),
          borderRadius: .all(.circular(_kCircleDiameter / 2)),
          boxShadow: const [.new(color: .new(0x2e000000), blurRadius: 5, offset: .new(0, 2))],
          transform: .matrix(scale, 0, 0, scale, 0, travel),
          alignment: .center,
        ),
        child: Div(
          style: .new(opacity: status == .drag || canceled ? .3 : 1, transition: const [.all(.new(milliseconds: 300))]),
          child: _AndroidRefreshSpinner(ink, progress, turns, loading: status == .refresh || done),
        ),
      ),
    );
  }
}

/// 下拉时按手势绘制确定进度，松手后将箭头收拢到圆环的起点。
class const _AndroidRefreshSpinner(
  final Color color,
  final double progress,
  final double turns, {
  required final bool loading,
}) extends StatefulWidget {
  @override
  State<_AndroidRefreshSpinner> createState() => _AndroidRefreshSpinnerState();
}

class _AndroidRefreshSpinnerState extends State<_AndroidRefreshSpinner> {
  // 停靠时拉距仍在变化，收拢动画从松手这一帧的弧线开始。
  late double progress = widget.progress;
  late double turns = widget.turns;

  @override
  void didUpdateWidget(_AndroidRefreshSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.loading && !oldWidget.loading) {
      progress = widget.progress;
      turns = widget.turns;
    }
  }

  @override
  Widget build(BuildContext context) => Div(
    style: const .new(width: _kCircleDiameter, height: _kCircleDiameter, alignment: .center),
    child: widget.loading ? _loading() : _ring(widget.progress, widget.turns, widget.progress),
  );

  Widget _loading() {
    if (progress == 0) return _ring();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const .new(milliseconds: 666),
      builder: (_, t, _) {
        if (t == 1) return _ring();
        // 多转一圈后停在 12 点，接上 Progress 的起始角度。
        return _ring(progress * (1 - t), turns + (1.75 - turns) * t, math.max(0, 1 - 4 * t));
      },
    );
  }

  Widget _ring([double? progress, double turns = -.25, double arrowScale = 0]) {
    final value = progress == null ? null : _kMaxProgressAngle * progress;
    return Div(
      style: .new(transform: .rotate((turns + .25) * 2 * math.pi)),
      child: CustomPaint(
        foregroundPainter: arrowScale > 0 ? _Arrow(widget.color, value!, arrowScale) : null,
        child: Progress.circle(
          color: widget.color,
          trackColor: const .new(0),
          value: value,
          max: 1,
          duration: .zero,
          strokeWidth: _kStrokeWidth,
          style: const .new(width: 20, height: 20, borderRadius: .zero),
        ),
      ),
    );
  }
}

/// 箭头沿弧线末端的切线绘制，圆环及加载动画由 Progress 绘制。
class const _Arrow(final Color color, final double progress, final double scale) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final radius = (size.shortestSide - _kStrokeWidth) / 2;
    final center = size.center(.zero);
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
