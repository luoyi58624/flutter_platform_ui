part of 'index.dart';

/// 分段、页内标签和底部标签共用按压节奏。
const _liftTransition = <TransitionStyle>[.field(.transform, .new(milliseconds: 155), Curves.easeOutBack)];

typedef _Jump = ({Rect from, Rect to, double drag});

extension on _Jump {
  /// 指尖微颤不中断起跳。真正拖动时逐渐消掉剩余行程，到拖动阈值就完全交给指针。
  /// 接管比例只增不减，反向移动也不会倒放起跳动画。
  _Jump? follow(Offset position) {
    final t = (position - to.center).distance / kTouchSlop;
    if (t >= 1) return null;
    final fraction = t * t * (3 - 2 * t);
    return fraction <= drag ? this : (from: from, to: to, drag: fraction);
  }
}

extension on _SelectionState {
  /// 按下另一项时沿短弧线起跳。位置可以略过目标再回弹，但宽高只在两项实际尺寸间插值。
  /// 以本次起落点标识动画，轻微移动和松手收光都不重启位移。
  Widget _pressJump(_Jump jump, Rect target, double lift, Widget Function(Rect, double) paint) =>
      TweenAnimationBuilder<double>(
        key: ValueKey((jump.from, jump.to)),
        tween: .new(begin: 0, end: 1),
        duration: const .new(milliseconds: 240),
        curve: const Cubic(.21, .48, .20, 1.19),
        onEnd: () => _land(jump),
        builder: (_, value, _) {
          final travel = value + (1 - value) * jump.drag;
          final progress = travel.clamp(0.0, 1.0);
          final arc = 4 * progress * (1 - progress);
          final distance = (target.center.dx - jump.from.center.dx).clamp(-120.0, 120.0);
          final rect = Rect.lerp(jump.from, target, progress)!;
          final bounce = distance * (travel - progress);
          final rise = math.min(rect.height * .16, distance.abs() * .05) * arc;
          return paint(rect.shift(.new(bounce, -rise)), math.max(lift, arc));
        },
      );

  /// 保留少量纵向弹性，离开整栏也不会让指示器远离轨道。
  double _drift(Offset position, Rect rect) =>
      (position.dy - rect.center.dy).clamp(-rect.height / 2, rect.height / 2) * .18;

  /// 只拉伸透明底板，不改变文字或热区。吸附时拉伸随抬升量衰减，首帧不能移动中心。
  _Indicator _ios26(
    _Plate plate,
    Rect rect,
    Color rest,
    double lift, {
    required bool dark,
    required bool reduce,
    required bool contrast,
  }) {
    final glass = lift > .01 && !contrast;
    final scale = reduce ? 0.0 : lift;
    final lag = (plate.rect.center.dx - rect.center.dx).clamp(-32.0, 32.0) * (1 - scale.clamp(0, 1));
    final shape = Rect.fromLTRB(
      rect.left - (4 - math.min(0.0, lag * .3)) * scale,
      rect.top - 4 * scale,
      rect.right + (4 + math.max(0.0, lag * .3)) * scale,
      rect.bottom + 4 * scale,
    );
    final tint = Color(dark ? 0x18ffffff : 0x28ffffff);
    return (
      rect: shape,
      style: .new(
        borderRadius: .circular(widget.skin.selectionRadius),
        bgColor: glass ? Color.lerp(rest, tint, lift.clamp(0, 1)) : rest,
        backdropFilter: glass ? glassFilter : null,
        gradient: glass ? GlassSurface.glow(plate.light, dark: dark, lift: lift) : null,
        boxShadow: glass ? GlassSurface.reflections : _restingShadow,
      ),
    );
  }
}
