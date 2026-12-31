part of '../scroll.dart';

/// 边界效果包在正文外、滚动条内，拖动滑块和程序定位不会触发。
extension _BoundaryEffect on ScrollState {
  Widget _decorateOverscroll(
    _ScrollData p,
    Widget Function({required Axis axis, required double stretchStrength, required Widget child})? builder,
    Widget child,
  ) {
    if (builder == null || _physics.allowOverscroll || !_physics.allowUserScrolling) {
      p.stretch?.dispose();
      p.stretch = null;
      return child;
    }
    final effect = p.stretch ??= _Stretch(this, p.axis);
    return AnimatedBuilder(
      animation: effect,
      child: child,
      builder: (context, body) => _StretchClip(
        effect: effect,
        child: builder(axis: p.axis, stretchStrength: -_sign(p) * effect.value, child: body!),
      ),
    );
  }
}

/// 复用拉伸外层的裁剪节点拦截新指针，范围包含自定义效果和视口装饰，不挡外层滚动宿主。
class const _StretchClip({required final _Stretch effect, required super.child}) extends SingleChildRenderObjectWidget {
  @override
  _RenderStretchClip createRenderObject(BuildContext context) => _RenderStretchClip()..effect = effect;

  @override
  void updateRenderObject(BuildContext context, _RenderStretchClip renderObject) => renderObject.effect = effect;
}

class _RenderStretchClip extends RenderClipRect {
  late _Stretch _effect;

  set effect(_Stretch controller) {
    _effect = controller;
    clipBehavior = controller.value == 0 ? .none : .hardEdge;
  }

  /// 松手和下一帧之间就可能再次落指。直接读拉伸量和弹簧，不依赖滚动位置的活动状态。
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      _effect.blocksContentHits ? size.contains(position) : super.hitTest(result, position: position);
}

/// 按视口长度归一化。只接收正文和刷新器都未消费的余量，位置本身不越界。
final class _Stretch(final ScrollState state, final Axis axis) extends AnimationController {
  this : super.unbounded(vsync: state);

  static final _spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 24.657 * 24.657 * .8 * .8, ratio: .98);
  double _pull = 0, _held = 0;

  /// 触边后位置可能已停止；把拉伸量和弹簧速度换算为视口上的位移与速度。
  bool get blocksContentHits {
    if (!isAnimating) return value != 0;
    final extent = state.dimensionsOf(axis)?.viewport ?? 0;
    return state._data(axis).motion == .drag ||
        !state._allowsInteraction(velocity * extent, overscroll: value * extent);
  }

  void drag(double excess, double viewport) {
    if (excess == 0 || viewport <= 0) return release();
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
