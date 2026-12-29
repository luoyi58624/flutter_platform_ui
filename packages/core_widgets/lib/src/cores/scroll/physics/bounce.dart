import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kMaxFlingVelocity, kMinFlingVelocity;
import 'package:flutter/physics.dart';

import '../position.dart' show ScrollHostPosition;
import 'physics.dart';

/// 越界回弹滚动。连续甩动可叠加动量，已越界时反向甩动可以直接滑回正文。
class BounceScrollPhysics extends ScrollPhysics {
  /// macOS 使用 fast，其余回弹平台使用普通减速率。
  const BounceScrollPhysics({
    this.fast = false,
    super.interactionVelocity,
    super.allowUserScrolling,
    super.alwaysScrollable,
  });

  /// 加快减速，减小向外拖动的幅度，反向收回时不打折。
  final bool fast;

  /// 直接移动正文，不叠加硬边界的拉伸组件。
  @override
  bool get allowOverscroll => true;

  static final _normal = SpringDescription.withDampingRatio(mass: .5, stiffness: 100, ratio: 1.1);
  static final _fast = SpringDescription.withDampingRatio(mass: .3, stiffness: 75, ratio: 1.3);
  // 静止松手时橡皮筋约每 70ms 回收一半。
  static final _lambda = math.ln2 / .07;
  static final _rubber = SpringDescription(mass: 1, stiffness: 1e5 * _lambda * _lambda, damping: 100001 * _lambda);

  /// 越界后向外拖动阻力逐渐增大，回拉穿过边界的剩余位移不再打折。
  @override
  double applyDrag(ScrollHostPosition position, double delta) {
    if (!position.outOfRange) return delta;
    if (position.viewportDimension <= 0) return 0;
    final over = position.pixels - position.pixels.clamp(position.minScrollExtent, position.maxScrollExtent);
    final easing = delta * over > 0;
    if (fast && easing) return delta;
    final depth = over.abs() - (easing ? delta.abs() : 0);
    final factor = 1 - depth / position.viewportDimension;
    final friction = (fast ? .26 : .52) * factor * factor;
    final limit = over.abs() / friction;
    return delta.abs() < limit ? delta * friction : delta.sign * (over.abs() + delta.abs() - limit);
  }

  /// 续接同方向快速甩动的动量，但不给边缘橡皮筋叠加额外速度。
  @override
  double releaseVelocity(ScrollHostPosition position, double velocity, double previous) {
    if (velocity.abs() < 2 * kMinFlingVelocity) return 0;
    if (velocity * previous > 0) {
      final carry = math.min(40000.0, .000816 * math.pow(previous.abs(), 1.967));
      if (velocity.abs() > carry * .5) velocity += velocity.sign * carry;
    }
    // 界内可以累积，贴边向外甩则限制在单次手势的峰值内。
    if (velocity < 0 ? position.extentBefore > 0 : position.extentAfter > 0) return velocity;
    final max = fast ? 8 * kMaxFlingVelocity : kMaxFlingVelocity;
    return velocity.clamp(-max, max);
  }

  /// 反向甩动时先判断摩擦终点，能穿过边界才继续惯性。
  @override
  Simulation? createFling(ScrollHostPosition position, double velocity) {
    final pixel = 1 / position.devicePixelRatio;
    if (!velocity.isFinite || velocity.abs() < 20 * pixel) return null;
    final over = position.pixels - position.pixels.clamp(position.minScrollExtent, position.maxScrollExtent);
    if (over * velocity > 0) return null;
    final flight = FrictionSimulation(
      .135,
      0,
      velocity,
      constantDeceleration: fast ? 1400 : 0,
      tolerance: .new(velocity: 20 * pixel),
    );
    // 越界反甩必须能穿回正文至少一个物理像素，否则改用回弹，不让列表停在界外。
    return over != 0 && flight.finalX.abs() <= over.abs() + pixel ? null : flight;
  }

  /// 慢放时收回橡皮筋，惯性撞边时衔接入弹速度。
  @override
  Simulation createRebound(ScrollHostPosition position, double start, double edge, double velocity) {
    final pixel = 1 / position.devicePixelRatio;
    final spring = velocity.abs() < 20 * pixel
        ? _rubber
        : fast
        ? _fast
        : _normal;
    return ScrollSpringSimulation(
      spring,
      start,
      edge,
      start == edge ? velocity.clamp(-5000.0, 5000.0) : velocity,
      tolerance: .new(distance: pixel, velocity: 20 * pixel),
    );
  }
}
