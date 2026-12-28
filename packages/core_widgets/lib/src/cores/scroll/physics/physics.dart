import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kMaxFlingVelocity, kMinFlingVelocity;
import 'package:flutter/physics.dart';

import '../position.dart' show ScrollHostPosition;

part 'android.dart';
part 'ios.dart';

/// 单轴滚动物理。实现可在多个视口间共享，每次松手独立创建运动曲线。
///
/// 通过 Components.scrollPhysics 设置子树默认值，也可以单独传给 Scroll.physics。
/// 拖动以手指方向为正负，速度、惯性和回弹均以偏移增加为正。
abstract class ScrollPhysics {
  /// 短内容是否接受拖动与边界算法无关，禁用用户滚动优先。
  const ScrollPhysics({this.allowUserScrolling = true, this.alwaysScrollable = false});

  /// 默认的安卓硬边界惯性。
  static const ScrollPhysics clamp = AndroidScrollPhysics();

  /// 标准减速率的 iOS 回弹。
  static const ScrollPhysics bounce = IosScrollPhysics();

  /// 禁用用户滚动，保留控制器定位。
  static const ScrollPhysics locked = AndroidScrollPhysics(allowUserScrolling: false);

  /// 是否接受用户输入，不限制控制器定位。
  final bool allowUserScrolling;

  /// 内容不足一屏时是否仍允许用户拖动。
  final bool alwaysScrollable;

  /// 是否允许真实偏移越过边界。允许时应实现 createRebound。
  bool get allowOverscroll => false;

  /// 嵌套协作之后，正文实际响应的手指位移。
  double applyDrag(ScrollHostPosition position, double delta) => delta;

  /// 松手速度。previous 是本次按下打断的惯性速度，不连续时为零。
  double releaseVelocity(ScrollHostPosition position, double velocity, double previous) => velocity;

  /// 创建惯性曲线，x(0) 为零，x(t) 是累计行程。返回 null 表示直接停下或回弹。
  Simulation? createFling(ScrollHostPosition position, double velocity);

  /// 越界松手或惯性撞边后，返回从 start 回到 edge 的绝对位置曲线。
  Simulation? createRebound(ScrollHostPosition position, double start, double edge, double velocity) => null;
}
