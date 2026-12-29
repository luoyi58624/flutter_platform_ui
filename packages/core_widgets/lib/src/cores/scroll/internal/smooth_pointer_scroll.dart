part of '../position.dart';

/// Windows 离散滚轮按目标续接。连续小步来自触控板，原样交给位置，不叠加惯性。
final class SmoothPointerScrollController(final ScrollHostPosition _position) {
  static bool get isSupported => defaultTargetPlatform == .windows;
  static const _epsilon = .01;

  Ticker? _ticker;
  Timer? _finishTimer;
  VoidCallback? _stopWatchingMouse;
  bool _hoverDeferred = false;
  int? _session;
  Duration? _origin, _lastWheel;
  Duration _elapsed = .zero, _start = .zero, _end = .zero;
  double? _target;
  double _from = 0, _slope = 2, _direction = 0;
  int _burst = 0;

  double _bound(double value) => value.clamp(_position.minScrollExtent, _position.maxScrollExtent);

  bool canConsumeDelta(double delta) {
    bool moves(double from) => (_bound(from + delta) - from).abs() > precisionErrorTolerance;
    return moves(_position.pixels) || _target != null && moves(_target!);
  }

  /// 同向连滚累积到前一个目标，变向则从当前位置重新计步。
  void applyPointerScroll(PointerScrollEvent event, double delta) {
    if (!_position.alive || !_position.hasDimensions || !delta.isFinite || delta == 0) return;
    if (event.kind != .mouse || _touchpad(event, delta)) {
      reset();
      _position.pointerScroll(delta);
      return;
    }

    final last = _lastWheel;
    final time = event.timeStamp;
    final burst =
        last != null && _direction == delta.sign && time >= last && time - last <= const Duration(milliseconds: 90);
    _burst = burst ? math.min(_burst + 1, 6) : 0;
    _direction = delta.sign;
    _lastWheel = time;
    final pixels = _position.pixels;
    final previous = _target ?? pixels;
    final remaining = previous - pixels;
    final base = remaining.abs() > _epsilon && remaining.sign != delta.sign ? pixels : previous;
    final target = _bound(base + delta * (1 + _burst * .5));
    if ((target - previous).abs() <= _epsilon) return;

    _finishTimer?.cancel();
    _finishTimer = null;
    if (_session != _position._generation) {
      final id = _position._begin(.wheel, onStop: _clear);
      if (id != _position._generation) return;
      _session = id;
    }
    final now = _now;
    final (from, speed) = _target == null ? (pixels, 0.0) : _sample(now);
    final distance = target - from;
    if (distance.abs() <= _epsilon) {
      _position.setPixels(target);
      reset();
      return;
    }

    // 最长 200 ms。承接上一段末速度时限制初始斜率，保证单调、无过冲。
    final seconds = speed * distance > 0 ? math.min(.2, 2.5 * distance / speed) : .2;
    _start = now;
    _end = now + Duration(microseconds: math.max(1, (seconds * 1e6).round()));
    _slope = (speed * seconds / distance).clamp(2.0, 3.0);
    _from = from;
    _target = target;
    _position.velocity = speed;
    // 只在有鼠标的平滑滚轮段观察真实移动。续滚复用订阅，不给每行或每帧挂监听。
    if (_stopWatchingMouse == null && WidgetsBinding.instance.mouseTracker.mouseIsConnected) {
      _stopWatchingMouse = EventEngin.observe(_onPointer, viewId: event.viewId);
    }
    final ticker = _ticker ??= _position.vsync.createTicker(_tick);
    if (!ticker.isActive) ticker.start();
  }

  /// 仅推迟静止鼠标在帧尾的重命中。真实输入仍命中正文，移动后一直放行到下一格。
  bool _deferHover() {
    if (_stopWatchingMouse == null) return false;
    _hoverDeferred = true;
    return true;
  }

  void _onPointer(PointerEvent event) {
    if (event.kind != .mouse || event is PointerSignalEvent) return;
    _restoreHover();
  }

  /// 续滚等待用 Timer 收尾，届时可能已没有下一帧。只在实际拦过命中时补一次帧尾检查，
  /// 不缓存旧行：虚拟视口可能已经回收它，按最新布局与指针位置重新命中即可。
  void _restoreHover() {
    _stopWatchingMouse?.call();
    _stopWatchingMouse = null;
    if (_hoverDeferred && _position.alive) SchedulerBinding.instance.ensureVisualUpdate();
    _hoverDeferred = false;
  }

  // 在本帧的 ticker 之前也可能收到新输入，不能拿设备时间戳和帧时钟相减。
  Duration get _now {
    final scheduler = SchedulerBinding.instance;
    if (_origin == null || scheduler.schedulerPhase == .idle) return _elapsed;
    final now = scheduler.currentFrameTimeStamp - _origin!;
    return now > _elapsed ? now : _elapsed;
  }

  /// 同一个三次 Hermite 多项式同时给出位置和速度，续接时不回到上一帧。
  (double, double) _sample(Duration time) {
    if (time >= _end) return (_target!, 0);
    final us = (_end - _start).inMicroseconds;
    final t = (time - _start).inMicroseconds.clamp(0, us) / us;
    final u = 1 - t;
    final delta = _target! - _from;
    final value = t * t * (3 - 2 * t) + _slope * t * u * u;
    final derivative = u * (6 * t + _slope * (1 - 3 * t));
    return (_from + delta * value, delta * derivative * 1e6 / us);
  }

  void _tick(Duration elapsed) {
    _elapsed = elapsed;
    _origin ??= SchedulerBinding.instance.currentFrameTimeStamp - elapsed;
    final id = _session;
    final (value, velocity) = _sample(elapsed);
    _position.velocity = velocity;
    final excess = _position.setPixels(value);
    if (id != _session) return;
    if (excess.abs() > precisionErrorTolerance) {
      reset();
      return;
    }
    if (elapsed < _end) return;
    // 续滚期只保留活动，不再为静止的画面请求帧。晚到的末帧也计入这 150 ms。
    final remaining = _end + const .new(milliseconds: 150) - elapsed;
    if (remaining <= .zero) {
      reset();
      return;
    }
    _stopTicks();
    _finishTimer = Timer(remaining, reset);
  }

  /// 下一格会重新启动 ticker，时间和位置均从新段的起点计算。
  void _stopTicks() {
    _ticker?.stop();
    _target = null;
    _origin = null;
    _elapsed = .zero;
  }

  void _clear() {
    _restoreHover();
    _stopTicks();
    _finishTimer?.cancel();
    _finishTimer = null;
    _session = null;
    _lastWheel = null;
  }

  void reset() {
    if (_session == _position._generation) {
      _position.stop();
    } else {
      _clear();
    }
  }

  // 小步输入后的 80 ms 内即使跨过嵌套视口，也仍按同一触控板序列处理。
  static final _touchpads = <(int, int), Timer>{};
  (int, int)? _device;
  Timer? _timer;

  bool _touchpad(PointerScrollEvent event, double delta) {
    final id = (event.viewId, event.device);
    if (delta.abs() > 20 && !_touchpads.containsKey(id)) return false;
    _releaseDevice();
    _device = id;
    _touchpads[id]?.cancel();
    _timer = _touchpads[id] = Timer(const .new(milliseconds: 80), _releaseDevice);
    return true;
  }

  void _releaseDevice() {
    if (_timer != null && _touchpads[_device] == _timer) _touchpads.remove(_device);
    _timer?.cancel();
    _timer = null;
  }

  void dispose() {
    reset();
    _ticker?.dispose();
    _releaseDevice();
  }
}
