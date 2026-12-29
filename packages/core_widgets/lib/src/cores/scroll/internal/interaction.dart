part of '../scroll.dart';

/// 一根手指在正文中的资格；命中时只读运动数据，实际停止仍由 DragDown 负责。
@internal
enum ScrollInteraction { direct, tapOnly, scrollOnly }

/// 主副轴、混排、单盒、自定义视口共用的交互判断。固定装饰不经过正文边界。
@internal
extension ScrollInteractionPolicy on ScrollState {
  /// 回弹和拉伸可以在最远点速度为零；只有接近归位且正在收回时才能直接交互。
  bool _allowsInteraction(double speed, {double? overscroll}) =>
      _physics.interactionVelocity > 0 &&
      speed.abs() <= _physics.interactionVelocity &&
      (overscroll == null || (overscroll.abs() <= 2 && overscroll * speed < 0));

  // COUI 的两个手势阈值用设备像素。interactionVelocity 一直使用逻辑像素/秒，不混用。
  static const _fastLaunch = 1000.0;
  static const _tapRadius = 10.0;

  /// 正在拖动、分页吸附和高速阶段沿用原命中屏障；只有正文内的触摸惯性需待确认。
  ScrollInteraction interactionOn(Axis a) {
    final p = _data(a);
    if (!p.blocksHits) return .direct;
    if (p.motion != .fling) return p.motion == .drag ? .scrollOnly : .direct;
    if (a == axis && _snap != null) return .scrollOnly;
    final over = _outside(p) ? p.pixels - _bound(p, p.pixels) : null;
    if (!_allowsInteraction(p.velocity, overscroll: over)) return .scrollOnly;
    if (over != null || p.launchSpeed == 0 || p.velocity == 0) return .direct;
    // 硬边界列表连续小幅扫动时按停不选行；一次真正甩动的尾段和接着甩出的惯性可点。
    if (_physics is ClampScrollPhysics && math.max(p.launchSpeed, p.interruptedSpeed) * _ratio <= _fastLaunch) {
      return .scrollOnly;
    }
    return .tapOnly;
  }

  /// 命中时取快照，早于子项 raw Down 的同步跳转。净位移只用于确认点击，不缩短起拖容差。
  void markTapOnly(Iterable<HitTestEntry> path, RenderBox viewport) {
    final main = _main, cross = _cross;
    // stop() 对每条轴各开一次 idle；重入定位、换窗或任何新运动都会使这张票失效。
    final mainId = main.generation + 1;
    final crossId = cross == null ? null : cross.generation + 1;
    final tolerance = _tapRadius / _ratio;
    EventInput.markTapOnly(
      path,
      viewport,
      this,
      (input, up) =>
          mounted &&
          !_disposed &&
          main.generation == mainId &&
          cross?.generation == crossId &&
          up.timeStamp - input.timeStamp < kLongPressTimeout &&
          (up.position - input.position).distanceSquared < tolerance * tolerance,
    );
  }
}
