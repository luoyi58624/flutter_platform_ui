part of '../position.dart';

/// 构建硬边界效果，签名与 Flutter 的 StretchEffect.new 对应。
/// stretchStrength 位于 -1 到 1 之间，正值向下或向右，零表示静止。
typedef OverscrollBuilder = Widget Function({
  required Axis axis,
  required double stretchStrength,
  required Widget child,
});

/// 边界效果包在正文外、滚动条内，拖动滑块和程序定位不会触发。
extension ScrollOverscroll on ScrollHostPosition {
  Widget decorateOverscroll(OverscrollBuilder? builder, Widget child) {
    if (builder == null || physics.allowOverscroll || !physics.allowUserScrolling) {
      _stretch?.dispose();
      _stretch = null;
      return child;
    }
    final effect = _stretch ??= _Stretch(vsync);
    return AnimatedBuilder(
      animation: effect,
      child: child,
      builder: (context, body) => ClipRect(
        clipBehavior: effect.value == 0 ? .none : .hardEdge,
        child: builder(axis: axis, stretchStrength: -_sign * effect.value, child: body!),
      ),
    );
  }
}

/// 按视口长度归一化。只接收正文和刷新器都未消费的余量，位置本身不越界。
final class _Stretch extends AnimationController {
  _Stretch(TickerProvider vsync) : super.unbounded(vsync: vsync);

  static final _spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 24.657 * 24.657 * .8 * .8, ratio: .98);
  double _pull = 0, _held = 0;

  void drag(double excess, double viewport) {
    if (excess == 0 || viewport <= 0) {
      release();
      return;
    }
    if (_pull == 0) _held = value;
    _pull = (_pull + excess / viewport).clamp(-1.0, 1.0);
    final depth = _pull.abs();
    value = (_held + _pull.sign * .016 * (depth + 1 - math.exp(-depth * math.e / .33))).clamp(-1.0, 1.0);
  }

  /// 松手从当前形变恢复。惯性撞击时用撞击速度激励同一根弹簧。
  void release([double impact = 0]) {
    if (_pull == 0 && impact == 0) return;
    _pull = 0;
    final speed = (impact / 3000).clamp(-1.25, 1.25) * .8;
    animateWith(ScrollSpringSimulation(_spring, value, 0, speed));
  }
}
