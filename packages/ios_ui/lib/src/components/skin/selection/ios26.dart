part of 'index.dart';

/// 分段、页内标签和底部标签共用按压节奏。
const _liftTransition = <TransitionStyle>[.field(.transform, .new(milliseconds: 155), Curves.easeOutBack)];

extension on _SelectionState {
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
