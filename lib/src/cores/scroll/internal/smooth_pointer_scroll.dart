import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart'
    show TargetPlatform, VoidCallback, defaultTargetPlatform, precisionErrorTolerance;
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'package:el_flutter/utils.dart' show ElPlatform;

const Duration _pointerScrollTouchpadWindow = Duration(milliseconds: 80);
const Duration _wheelScrollBurstWindow = Duration(milliseconds: 90);

/// 段落抵达目标后的续接宽限:慢速逐格滚轮(常见阅读节奏 150ms+/格)下,
/// 上一段结束与下一格之间保持活动不拆除,避免滚动条淡出与
/// isScrolling 通知逐格抖动;宽限内新事件无缝续接,
/// 期满无输入后再结算并恢复 hover。
const Duration _wheelSettleGrace = Duration(milliseconds: 150);
const double _pointerScrollTouchpadDelta = 20.0;
const double _wheelScrollEpsilon = 0.01;

/// 滚动位置的平滑滚轮编排，负责目标累积、动画接续和触控板直滚判定。
final class SmoothPointerScrollController {
  SmoothPointerScrollController(this._position);

  final ScrollPositionWithSingleContext _position;

  // Windows 客户端与 Windows 上的桌面浏览器共用平滑滚轮。
  static bool get isSupported => defaultTargetPlatform == TargetPlatform.windows && ElPlatform.isDesktop;

  double _targetForDelta(double from, double delta) =>
      (from + delta).clamp(_position.minScrollExtent, _position.maxScrollExtent).toDouble();

  Ticker? _ticker;

  _WheelScrollActivity? _activity;
  Duration _elapsed = Duration.zero;
  Duration? _frameTimeOrigin;
  Duration _lastRetarget = Duration.zero;
  Duration _totalDuration = Duration.zero;
  Duration? _graceUntil;
  double _initialPixels = 0.0;
  double? _target;
  double _velocity = 0.0;
  late _HermiteEaseOut _curve;
  Duration? _lastWheelTimeStamp;
  double? _lastWheelDirection;
  int _wheelBurstTicks = 0;

  bool canConsumeDelta(double delta) {
    final pixels = _position.pixels;
    final immediateTarget = _targetForDelta(pixels, delta);
    if ((immediateTarget - pixels).abs() > precisionErrorTolerance) {
      return true;
    }

    final activeTarget = _target;
    if (activeTarget == null) return false;
    final target = _targetForDelta(activeTarget, delta);
    return (target - activeTarget).abs() > precisionErrorTolerance;
  }

  void applyPointerScroll(PointerScrollEvent event, double delta) {
    if (_shouldApplyDirectly(event, delta)) {
      reset();
      _position.pointerScroll(delta);
    } else {
      _retarget(event, delta);
    }
  }

  void reset() {
    _finishAnimation(settle: false);
  }

  void dispose() {
    reset();
    _ticker?.dispose();
    _ticker = null;
    _PointerScrollTouchpadSession.release(this);
  }

  bool _shouldApplyDirectly(PointerScrollEvent event, double delta) {
    if (!_isDirectPointerScroll(event, delta)) return false;

    if (event.kind == PointerDeviceKind.mouse &&
        ElPlatform.isDesktop &&
        !ElPlatform.isMacOS &&
        (delta.abs() <= _pointerScrollTouchpadDelta || _PointerScrollTouchpadSession.active)) {
      _PointerScrollTouchpadSession.markActive(this);
    }
    return true;
  }

  /// 平台口径必须是 [ElPlatform.isDesktop]（含桌面浏览器）：桌面 Web 的真实
  /// 滚轮同样是 mouse-kind + 大 delta，触控板启发式一体适用；用
  /// isDesktopClient 会把桌面 Web 全量判成直滚，平滑滚动在浏览器失效。
  bool _isDirectPointerScroll(PointerScrollEvent event, double delta) {
    if (event.kind != PointerDeviceKind.mouse) return true;
    if (!ElPlatform.isDesktop || ElPlatform.isMacOS) return true;
    return delta.abs() <= _pointerScrollTouchpadDelta || _PointerScrollTouchpadSession.active;
  }

  void _retarget(PointerScrollEvent event, double delta) {
    if (!_position.hasPixels || !_position.hasContentDimensions) return;

    final wheelDelta = _wheelDeltaForAnimation(event, delta);
    final currentPixels = _position.pixels;
    final activeTarget = _target;
    final breakTarget = _shouldBreakTarget(wheelDelta, activeTarget);
    final base = breakTarget ? currentPixels : (activeTarget ?? currentPixels);
    final target = _targetForDelta(base, wheelDelta);
    final currentTarget = activeTarget ?? currentPixels;
    // 已钳到同一边界时继续跑原段，重启会使尾段一再延长。
    if ((target - currentTarget).abs() <= _wheelScrollEpsilon) {
      return;
    }

    // 开始活动的通知可能触发新命令并接管滚动，旧请求随活动结束。
    if (!_ensureActivity()) return;

    final wasAnimating = _ticker?.isActive ?? false;
    final now = wasAnimating ? _animationTime : Duration.zero;
    final current = wasAnimating ? _valueAt(now) : currentPixels;
    _velocity = wasAnimating ? _velocityAt(now) : 0.0;
    final newDelta = target - current;
    if (newDelta.abs() <= _wheelScrollEpsilon) {
      _applyPixels(target);
      _finishAnimation(settle: true);
      return;
    }

    final duration = _wheelSegmentDuration(newDelta, _velocity);
    if (duration <= Duration.zero) {
      _applyPixels(target);
      _finishAnimation(settle: true);
      return;
    }

    final durationSeconds = duration.inMicroseconds / Duration.microsecondsPerSecond;
    final initialSlope = wasAnimating ? _velocity * durationSeconds / newDelta : 0.0;
    _initialPixels = current;
    _target = target;
    _curve = _HermiteEaseOut(initialSlope.clamp(2.0, 3.0).toDouble());
    _graceUntil = null;
    _lastRetarget = now;
    _totalDuration = now + duration;
    _activity?.velocity = _velocity;

    final ticker = _ticker ??= Ticker(_handleTick, debugLabel: 'ElScroll pointer scroll');
    if (!ticker.isActive) {
      _elapsed = Duration.zero;
      ticker.start();
    }
  }

  double _wheelDeltaForAnimation(PointerScrollEvent event, double delta) {
    // 90ms 内同向连击累积，变向或断流时重新计数。
    final direction = delta.sign;
    final lastTimeStamp = _lastWheelTimeStamp;
    final sameDirection = _lastWheelDirection == direction;
    final withinBurst =
        lastTimeStamp != null &&
        event.timeStamp >= lastTimeStamp &&
        event.timeStamp - lastTimeStamp <= _wheelScrollBurstWindow;

    _wheelBurstTicks = sameDirection && withinBurst ? _wheelBurstTicks + 1 : 0;
    _lastWheelTimeStamp = event.timeStamp;
    _lastWheelDirection = direction;

    // 首格保留原始步长，连续同向输入最多加速到四倍。
    return delta * math.min(1.0 + _wheelBurstTicks * 0.5, 4.0);
  }

  bool _shouldBreakTarget(double delta, double? activeTarget) {
    if (activeTarget == null) return false;
    final remaining = activeTarget - _position.pixels;
    if (remaining.abs() <= _wheelScrollEpsilon) return false;
    return delta.sign != remaining.sign;
  }

  bool _ensureActivity() {
    final current = _activity;
    if (current != null && !current.disposed) return true;
    late final _WheelScrollActivity activity;
    activity = _WheelScrollActivity(
      _position,
      onDisposed: () {
        if (!identical(_activity, activity)) return;
        _activity = null;
        _clearAnimationState(stopTicker: true);
      },
    );
    _activity = activity;
    _position.beginActivity(activity);
    return !activity.disposed;
  }

  void _handleTick(Duration elapsed) {
    _elapsed = elapsed;
    _frameTimeOrigin = SchedulerBinding.instance.currentFrameTimeStamp - elapsed;
    final target = _target;
    final activity = _activity;
    if (target == null || activity == null || activity.disposed) {
      _clearAnimationState(stopTicker: true);
      return;
    }

    final value = _valueAt(elapsed);
    if (activity.disposed || !identical(_activity, activity)) return;
    final overscroll = _applyPixels(value);
    if (activity.disposed || !identical(_activity, activity)) return;
    _velocity = _velocityAt(elapsed);
    activity.velocity = _velocity;

    // 顶到边界立即结算,不给宽限(边缘处 hover 应立刻恢复可用)。
    if (overscroll.abs() > precisionErrorTolerance) {
      _finishAnimation(settle: true);
      return;
    }
    final done = elapsed >= _totalDuration || (_position.pixels - target).abs() <= _wheelScrollEpsilon;
    if (done) {
      _applyPixels(target);
      if (activity.disposed || !identical(_activity, activity)) return;
      // 抵达目标不立即结算:保持活动一个续接宽限,慢速逐格滚动不再逐格
      // 拆建 activity;宽限内 retarget 会清掉 _graceUntil 无缝续接。
      final graceUntil = _graceUntil ??= elapsed + _wheelSettleGrace;
      if (elapsed >= graceUntil) {
        _finishAnimation(settle: true);
      }
    }
  }

  // 输入可能在本帧 ticker 回调之前到达；使用同一帧时钟，避免回到上一帧换段。
  // PointerEvent 时间戳可来自外部转发，不拿它与 Scheduler 的 epoch 混算。
  Duration get _animationTime {
    final origin = _frameTimeOrigin;
    final scheduler = SchedulerBinding.instance;
    if (origin == null || scheduler.schedulerPhase == SchedulerPhase.idle) return _elapsed;
    final now = scheduler.currentFrameTimeStamp - origin;
    return now > _elapsed ? now : _elapsed;
  }

  double _velocityAt(Duration elapsed) {
    final target = _target;
    final duration = _totalDuration - _lastRetarget;
    if (target == null || duration <= Duration.zero || elapsed >= _totalDuration) return 0.0;
    final progress = (elapsed - _lastRetarget).inMicroseconds / duration.inMicroseconds;
    return _curve.slopeAt(progress) *
        (target - _initialPixels) *
        Duration.microsecondsPerSecond /
        duration.inMicroseconds;
  }

  double _valueAt(Duration elapsed) {
    final target = _target;
    if (target == null) return _position.pixels;

    final duration = _totalDuration - _lastRetarget;
    final t = elapsed - _lastRetarget;
    if (duration <= Duration.zero || t >= duration) return target;
    if (t <= Duration.zero) return _initialPixels;

    final progress = (t.inMicroseconds / duration.inMicroseconds).clamp(0.0, 1.0).toDouble();
    final eased = _curve.transform(progress);
    return _initialPixels + (target - _initialPixels) * eased;
  }

  double _applyPixels(double value) {
    final pixels = _position.pixels;
    final target = _targetForDelta(pixels, value - pixels);
    if ((target - pixels).abs() <= precisionErrorTolerance) return 0.0;
    return _position.setPixels(target);
  }

  void _finishAnimation({required bool settle}) {
    _clearAnimationState(stopTicker: true);
    final activity = _activity;
    _activity = null;
    if (activity == null || activity.disposed) return;
    // 卸载时通知宿主已解除，活动会由 ScrollPosition.dispose 释放，不能再派发结束通知。
    if (_position.context.notificationContext == null) return;
    if (settle) {
      _position.goBallistic(0.0);
    } else {
      _position.goIdle();
    }
  }

  void _clearAnimationState({required bool stopTicker}) {
    if (stopTicker) _ticker?.stop();
    _elapsed = Duration.zero;
    _frameTimeOrigin = null;
    _lastRetarget = Duration.zero;
    _totalDuration = Duration.zero;
    _graceUntil = null;
    _initialPixels = 0.0;
    _target = null;
    _velocity = 0.0;
    _lastWheelTimeStamp = null;
    _lastWheelDirection = null;
    _wheelBurstTicks = 0;
  }
}

Duration _wheelSegmentDuration(double delta, double velocity) {
  const duration = Duration(milliseconds: 200);
  // 同向速度较快时缩短尾段，反向则给足转向时间。
  if (velocity.abs() > _wheelScrollEpsilon) {
    final seconds = delta / velocity * 2.5;
    if (seconds > 0.0) {
      final bound = Duration(microseconds: (seconds * Duration.microsecondsPerSecond).round());
      if (bound < duration) return bound;
    }
  }
  return duration;
}

// 初始斜率为 2 时等同于 decelerate，最高到 3 仍保持单调且无过冲。
class _HermiteEaseOut extends Curve {
  const _HermiteEaseOut(this.initialSlope);

  final double initialSlope;

  @override
  double transformInternal(double t) {
    final u = 1.0 - t;
    return t * t * (3.0 - 2.0 * t) + initialSlope * t * u * u;
  }

  double slopeAt(double progress) {
    final t = progress.clamp(0.0, 1.0).toDouble();
    return 6 * t * (1 - t) + initialSlope * (1 - t) * (1 - 3 * t);
  }
}

final class _PointerScrollTouchpadSession {
  _PointerScrollTouchpadSession._();

  static bool active = false;
  static Timer? _timer;
  static final Set<SmoothPointerScrollController> _owners = <SmoothPointerScrollController>{};

  static void markActive(SmoothPointerScrollController owner) {
    active = true;
    _owners.add(owner);
    _timer?.cancel();
    _timer = Timer(_pointerScrollTouchpadWindow, reset);
  }

  static void release(SmoothPointerScrollController owner) {
    _owners.remove(owner);
    if (_owners.isEmpty) reset();
  }

  static void reset() {
    active = false;
    _owners.clear();
    _timer?.cancel();
    _timer = null;
  }
}

class _WheelScrollActivity extends ScrollActivity {
  _WheelScrollActivity(super.delegate, {required this.onDisposed});

  final VoidCallback onDisposed;

  bool disposed = false;

  @override
  bool get shouldIgnorePointer => false;

  @override
  bool get isScrolling => true;

  @override
  double velocity = 0.0;

  @override
  void dispose() {
    disposed = true;
    onDisposed();
    super.dispose();
  }
}
