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
    final effect = _stretch ??= _Stretch(this);
    return AnimatedBuilder(
      animation: effect,
      child: child,
      builder: (context, body) => _StretchClip(
        effect: effect,
        child: builder(axis: axis, stretchStrength: -_sign * effect.value, child: body!),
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
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_effect.blocksContentHits) return size.contains(position);
    return super.hitTest(result, position: position);
  }
}

/// 按视口长度归一化。只接收正文和刷新器都未消费的余量，位置本身不越界。
final class _Stretch extends AnimationController {
  _Stretch(this._position) : super.unbounded(vsync: _position.vsync);

  final ScrollHostPosition _position;
  static final _spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 24.657 * 24.657 * .8 * .8, ratio: .98);
  double _pull = 0, _held = 0;

  /// 触边后位置可能已停止；把拉伸量和弹簧速度换算为视口上的位移与速度。
  bool get blocksContentHits {
    if (!isAnimating) return value != 0;
    final extent = _position.viewportDimension;
    return _position.isDirectDrag || !_position._allowsInteraction(velocity * extent, overscroll: value * extent);
  }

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
