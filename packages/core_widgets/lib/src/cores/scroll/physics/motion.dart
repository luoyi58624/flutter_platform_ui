part of '../position.dart';

/// 运动曲线由当前物理实现提供。一个时钟先分配惯性行程，撞边后只驱动当前轴回弹。
extension _Motion on ScrollHostPosition {
  static const _page = SpringDescription(mass: 1, stiffness: 324, damping: 36);

  void _settle(double speed) {
    if (!alive) return;
    final page = snap?.call(pixels, speed);
    final flight = page == null ? physics.createFling(metrics, speed) : null;
    double goal = _bound(page ?? pixels), origin = 0, previous = 0;
    Simulation? returning;
    if (page != null) {
      returning = ScrollSpringSimulation(_page, pixels, goal, speed, tolerance: const .new(distance: .05, velocity: 2));
    } else if (flight == null && outOfRange) {
      returning = physics.createRebound(metrics, pixels, goal, speed);
    }
    if (flight == null && returning == null) return stop();
    final id = _begin(.fling, keepChain: true);
    if (id != _generation) return;
    velocity = speed;
    _ticker = vsync.createTicker((elapsed) {
      if (id != _generation || elapsed == .zero) return;
      final t = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
      if (returning == null) {
        final distance = flight!.x(t);
        final step = -_split(previous - distance, .fling);
        if (id != _generation) return;
        previous = distance;
        velocity = flight.dx(t);
        final next = pixels + step;
        goal = _bound(next);
        final excess = next - goal;
        final done = flight.isDone(t);
        // 硬边界立即刹停；允许越界时，正在反向甩回正文的帧不提前吸回边界。
        final blocked = excess != 0 && !physics.allowOverscroll;
        if (blocked) _stretch?.release(velocity);
        if (blocked || excess == 0 || excess * step <= 0 && !done) {
          return _commitFlight(id, blocked ? goal : next, blocked || done);
        }
        // 本帧跨过边界时，从真实触边时刻续算弹簧；嵌套层吃掉的位移不计入越界量。
        origin = flight is FrictionSimulation && excess * step > 0
            ? flight.timeAtX(distance - excess).clamp(0.0, t)
            : t;
        returning = physics.createRebound(metrics, origin < t ? goal : next, goal, flight.dx(origin));
      }
      if (goal != _bound(goal)) {
        goal = _bound(goal);
        origin = t;
        returning = page == null
            ? physics.createRebound(metrics, pixels, goal, velocity)
            : ScrollSpringSimulation(_page, pixels, goal, velocity);
      }
      final time = t - origin;
      final done = returning?.isDone(time) ?? true;
      velocity = done ? 0 : returning!.dx(time);
      _commitFlight(id, done ? goal : returning!.x(time), done);
    })..start();
  }

  /// 写入可能同步触发新命令。无论惯性、触边还是回弹，末帧都只能结束自己的活动。
  void _commitFlight(int id, double target, bool done) {
    setPixels(target, bounce: physics.allowOverscroll);
    if (id == _generation && done) stop();
  }
}
