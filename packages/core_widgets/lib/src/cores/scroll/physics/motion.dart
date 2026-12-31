part of '../scroll.dart';

/// 运动曲线由当前物理实现提供。一个时钟先分配惯性行程，撞边后只驱动当前轴回弹。
extension _Flight on ScrollState {
  static const _page = SpringDescription(mass: 1, stiffness: 324, damping: 36);

  void _settle(_ScrollData p, double speed, {bool resume = false}) {
    if (_disposed) return;
    final snapping = p == _main ? _snap?.call(p.pixels, speed) : null;
    final flight = snapping == null ? _physics.createFling(_metrics(p), speed) : null;
    double goal = _bound(p, snapping?.target ?? p.pixels), origin = 0, previous = 0;
    Simulation? returning;
    if (snapping != null) {
      returning = ScrollSpringSimulation(
        _page,
        p.pixels,
        goal,
        speed,
        tolerance: const .new(distance: .05, velocity: 2),
      );
    } else if (flight == null && _outside(p)) {
      returning = _physics.createRebound(_metrics(p), p.pixels, goal, speed);
    }
    if (flight == null && returning == null) return stop(axis: p.axis);
    final id = _begin(p, .fling, keepChain: true);
    if (id != p.generation) return;
    if (resume) p.resumed = id;
    p.launchSpeed = flight == null ? 0 : speed.abs();
    p.velocity = speed;
    p.ticker = createTicker((elapsed) {
      if (id != p.generation || elapsed == .zero) return;
      final t = elapsed.inMicroseconds / Duration.microsecondsPerSecond;
      if (returning == null) {
        final distance = flight!.x(t);
        final step = -_split(p, previous - distance, .fling);
        if (id != p.generation) return;
        previous = distance;
        p.velocity = flight.dx(t);
        final next = p.pixels + step;
        goal = _bound(p, next);
        final excess = next - goal;
        final done = flight.isDone(t);
        // 硬边界立即刹停；允许越界时，正在反向甩回正文的帧不提前吸回边界。
        final blocked = excess != 0 && !_physics.allowOverscroll;
        if (blocked) p.stretch?.release(p.velocity);
        if (blocked || excess == 0 || excess * step <= 0 && !done) {
          return _commitFlight(p, id, blocked ? goal : next, blocked || done);
        }
        // 本帧跨过边界时，从真实触边时刻续算弹簧；嵌套层吃掉的位移不计入越界量。
        origin = flight is FrictionSimulation && excess * step > 0
            ? flight.timeAtX(distance - excess).clamp(0.0, t)
            : t;
        p.launchSpeed = 0;
        returning = _physics.createRebound(_metrics(p), origin < t ? goal : next, goal, flight.dx(origin));
      }
      // 让整条吸附轨迹随布局缩放，包括目标为零的回程；普通惯性和回弹始终用实际像素。
      final scale = snapping?.scale() ?? 1.0;
      // goal 是上一次可达的弹簧终点。范围放宽后应重新裁剪原吸附目标，而非放大旧夹断值。
      final target = _bound(p, (snapping?.target ?? goal) * scale);
      if ((target - goal * scale).abs() > precisionErrorTolerance) {
        goal = target / scale;
        origin = t;
        returning = snapping == null
            ? _physics.createRebound(_metrics(p), p.pixels, goal, p.velocity)
            : ScrollSpringSimulation(_page, p.pixels / scale, goal, p.velocity / scale);
      }
      final time = t - origin;
      final done = returning?.isDone(time) ?? true;
      p.velocity = done ? 0 : returning!.dx(time) * scale;
      _commitFlight(p, id, done ? target : returning!.x(time) * scale, done);
    })..start();
  }

  /// 写入可能同步触发新命令。无论惯性、触边还是回弹，末帧都只能结束自己的活动。
  void _commitFlight(_ScrollData p, int id, double target, bool done) {
    _write(p, target, bounce: _physics.allowOverscroll);
    if (id == p.generation && done) stop(axis: p.axis);
  }
}
