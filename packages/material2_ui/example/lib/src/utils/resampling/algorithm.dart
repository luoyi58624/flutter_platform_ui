import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Android 触点采样内核：插值、自适应尾随及有界外推。
final class AndroidTouchPositionResampler {
  /// 以起拖位置和时间建立采样序列，调参仅供内部算法回归使用。
  AndroidTouchPositionResampler({
    required Duration seedTime,
    required Offset seedPosition,
    Offset? seedLocalPosition,
    this.samplingOffset = const Duration(milliseconds: -5),
    this.adaptive = true,
  }) : _lastSampledPosition = seedPosition,
       _lastSampleTime = seedTime {
    _samples.add((time: seedTime, position: seedPosition, local: seedLocalPosition ?? seedPosition));
  }

  static const _maxPrediction = Duration(milliseconds: 8);
  static const _minDelta = Duration(milliseconds: 2);
  static const _maxDelta = Duration(milliseconds: 20);
  static const _reversalReleasePx = 2.0;

  /// 固定偏移或自适应尾随的下限。
  final Duration samplingOffset;

  /// 是否按真实触点周期调整尾随量。
  final bool adaptive;

  int _intervalEmaMicros = 0;
  final List<({Duration time, Offset position, Offset local})> _samples = [];
  Offset _lastSampledPosition;
  Duration _lastSampleTime;
  Offset? _emittedOvershootDir;
  Offset? _holdDir;
  double _holdAnchorAlong = 0;

  /// 最近已经输出的位置。
  Offset get lastSampledPosition => _lastSampledPosition;

  /// 最近采样目标时刻，不随自适应偏移的变化回退。
  Duration get lastSampleTime => _lastSampleTime;

  /// 根据本指针的有效输入周期调整尾随量。
  Duration get effectiveOffset {
    final base = samplingOffset.inMicroseconds;
    if (!adaptive || _intervalEmaMicros == 0) return samplingOffset;
    final trailing = _intervalEmaMicros + (_intervalEmaMicros >> 2) + 2000;
    final floor = -base;
    return Duration(microseconds: -math.min(math.max(trailing, floor), math.max(_maxDelta.inMicroseconds, floor)));
  }

  /// 接收真实坐标，拒绝倒序输入以免破坏插值区间。
  void push(Duration timeStamp, Offset position, {Offset? localPosition}) {
    final interval = (timeStamp - _samples.last.time).inMicroseconds;
    if (interval < 0) return;
    final point = (time: timeStamp, position: position, local: localPosition ?? position);
    if (interval == 0) {
      _samples[_samples.length - 1] = point;
      return;
    }
    _samples.add(point);
    if (interval >= _minDelta.inMicroseconds && interval <= _maxDelta.inMicroseconds) {
      _intervalEmaMicros = _intervalEmaMicros == 0 ? interval : (_intervalEmaMicros * 3 + interval) ~/ 4;
    }
  }

  /// 在统一目标时刻采样；位置没变或需要抑制外推回收时不产生移动。
  ({Offset position, Offset localPosition, Offset delta, Duration timeStamp})? sample(Duration sampleTime) {
    if (sampleTime < _lastSampleTime) sampleTime = _lastSampleTime;
    _lastSampleTime = sampleTime;
    final sampled = _samplePosition(sampleTime);
    final position = _gateOvershootReversal(sampled.position);
    if (position == null || position == _lastSampledPosition) return null;
    final delta = position - _lastSampledPosition;
    _lastSampledPosition = position;
    _emittedOvershootDir = sampled.overshootDir;
    return (position: position, localPosition: sampled.local, delta: delta, timeStamp: sampled.time);
  }

  ({Offset position, Offset local, Offset? overshootDir, Duration time}) _samplePosition(Duration sampleTime) {
    while (_samples.length > 2 && _samples[1].time <= sampleTime) {
      _samples.removeAt(0);
    }
    final first = _samples.first;
    if (_samples.length == 1 || first.time >= sampleTime) {
      return (position: first.position, local: first.local, overshootDir: null, time: first.time);
    }
    final next = _samples[1];
    final interval = (next.time - first.time).inMicroseconds;
    if (interval < _minDelta.inMicroseconds || (next.time <= sampleTime && interval > _maxDelta.inMicroseconds)) {
      return (position: next.position, local: next.local, overshootDir: null, time: next.time);
    }
    final prediction = math.min(interval ~/ 2, _maxPrediction.inMicroseconds);
    final micros = math.min(sampleTime.inMicroseconds, next.time.inMicroseconds + prediction);
    final t = (micros - first.time.inMicroseconds) / interval;
    final basis = next.position - first.position;
    // 父级可能平移或缩放。宿主已算好的局部坐标与全局位置共用同一个插值比例。
    return (
      position: Offset.lerp(first.position, next.position, t)!,
      local: Offset.lerp(first.local, next.local, t)!,
      overshootDir: micros > next.time.inMicroseconds && basis != Offset.zero ? basis : null,
      time: Duration(microseconds: micros),
    );
  }

  Offset? _gateOvershootReversal(Offset candidate) {
    var holdDir = _holdDir;
    if (holdDir == null) {
      final dir = _emittedOvershootDir;
      if (dir == null) return candidate;
      final step = candidate - _lastSampledPosition;
      if (step.dx * dir.dx + step.dy * dir.dy >= 0) return candidate;
      holdDir = dir / dir.distance;
      _holdDir = holdDir;
      _holdAnchorAlong = _alongDir(_samples.last.position, holdDir);
      return null;
    }
    final step = candidate - _lastSampledPosition;
    if (step.dx * holdDir.dx + step.dy * holdDir.dy >= 0) {
      _holdDir = null;
      return candidate;
    }
    final along = _alongDir(_samples.last.position, holdDir);
    if (along >= _holdAnchorAlong) {
      _holdAnchorAlong = along;
      return null;
    }
    if (_holdAnchorAlong - along > _reversalReleasePx) {
      _holdDir = null;
      return candidate;
    }
    return null;
  }

  static double _alongDir(Offset p, Offset dir) => p.dx * dir.dx + p.dy * dir.dy;

  /// 判断尾差是否只是对外推过冲的反向偿还。
  bool isOvershootPayback(Offset tail) {
    final dir = _emittedOvershootDir;
    return dir != null && tail.dx * dir.dx + tail.dy * dir.dy < 0;
  }

  /// 判断现有样本是否仍有尚未输出的插值或外推区间。
  bool get hasPendingMotion {
    final newest = _samples.last;
    if (_lastSampleTime < newest.time) return true;
    if (_samples.length < 2) return false;
    final interval = (newest.time - _samples[_samples.length - 2].time).inMicroseconds;
    if (interval < _minDelta.inMicroseconds || interval > _maxDelta.inMicroseconds) {
      return false;
    }
    return _lastSampleTime.inMicroseconds <
        newest.time.inMicroseconds + math.min(interval ~/ 2, _maxPrediction.inMicroseconds);
  }
}
