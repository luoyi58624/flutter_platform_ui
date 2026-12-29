import 'dart:math' as math;

import 'package:flutter/physics.dart' show Simulation;

import '../../../../flutter_widgets.dart' show ScrollMetrics;

import 'physics.dart';

/// 硬边界滚动。触边时偏移不变，拖动和惯性产生的余量用于拉伸画面。
class ClampScrollPhysics extends ScrollPhysics {
  /// stopVelocity 是停止速度，单位为逻辑像素/秒，必须是有限正数。
  const ClampScrollPhysics({
    this.stopVelocity = 1,
    super.interactionVelocity,
    super.allowUserScrolling,
    super.alwaysScrollable,
  }) : assert(stopVelocity > 0 && stopVelocity < double.infinity);

  /// 惯性衰减至这个速度即停止，默认 1。
  final double stopVelocity;

  /// 从松手速度开始，先按安卓曲线滑动，再按 stopVelocity 收尾。
  @override
  Simulation? createFling(ScrollMetrics position, double velocity) =>
      velocity.isFinite && velocity.abs() >= stopVelocity ? _ClampingFling(velocity, stopVelocity) : null;
}

/// 安卓硬边界惯性。以松手点为零，返回累计位移和瞬时速度，便于逐帧分给嵌套滚动区。
///
/// 主段按 Android 的总行程标定。到 60 px/s 时换成与主段等减速度的指数尾段，
/// 以停止速度反求结束时间，避免 60 Hz 和 120 Hz 停在不同的位置。
final class _ClampingFling extends Simulation {
  _ClampingFling(this.velocity, double stopVelocity) {
    final speed = velocity.abs();
    _duration = _reference * math.pow(math.max(speed, _tail) / _tail, _power);
    _join = _duration - _reference;
    _tailVelocity = velocity.sign * math.min(speed, _tail);
    _distance = (velocity * _duration - _tailVelocity * _reference) / _rate;
    _end = stopVelocity >= _tail
        ? _duration * (1 - math.pow(stopVelocity / speed, _power))
        : _join + _tau * math.log(_tailVelocity.abs() / stopVelocity);
  }

  static const _tail = 60.0;
  static const _physical = 9.80665 * 39.37 * 160 * .84;
  static final _rate = math.log(.78) / math.log(.9);
  static final _power = 1 / (_rate - 1);
  static final _reference = _rate * .35 * math.pow(.35 * _tail / (.015 * _physical), _power);
  static final _tau = _reference / (_rate - 1);

  final double velocity;
  late final double _duration, _join, _tailVelocity, _distance, _end;

  @override
  double x(double time) {
    final t = time.clamp(0.0, _end);
    if (t < _join) return velocity * (_duration / _rate) * (1 - math.pow(1 - t / _duration, _rate));
    return _distance + _tailVelocity * _tau * (1 - math.exp((_join - t) / _tau));
  }

  @override
  double dx(double time) {
    if (time > _end) return 0;
    if (time < _join) return velocity * math.pow(1 - time / _duration, _rate - 1);
    return _tailVelocity * math.exp((_join - time) / _tau);
  }

  @override
  bool isDone(double time) => time >= _end;
}
