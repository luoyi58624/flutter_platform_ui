part of '../scroll.dart';

/// 仅 Windows 平滑滚轮用到的采样数据。时钟和活动代次沿用宿主的物理轴。
final class _WheelData {
  Duration? origin, last;
  Duration elapsed = .zero, start = .zero, end = .zero;
  double? target;
  double from = 0, slope = 2, direction = 0;
  int burst = 0;
  Timer? pad;
  (int, int)? device;
  VoidCallback? unwatch;
  bool deferred = false;
}

typedef _WheelKey = (int view, int device, Axis input);

/// 输入轴和实际消费轴可能因换轴键而不同。连续滚轮保留首次命中的宿主和物理轴。
final class _WheelClaim(final ScrollState host, final Axis axis, final Offset start) {
  late Timer timer;
}

extension _WheelInput on ScrollState {
  static const _epsilon = .01;
  static final _owners = <_WheelKey, _WheelClaim>{};
  static final _touchpads = <(int, int), Timer>{};

  /// 试探和消费共用同一份协作链。首格不能滚动就交给祖先，取得接收权后触边仍由本层消耗。
  bool _signalOn(Axis a, PointerSignalEvent event, [PointerEventDetails? signal]) {
    if (!_active || _disposed || dimensionsOf(a) == null) return false;
    final details = signal ?? EventInput.activeSignal(event);
    if (details == null || details.defaultPrevented) return false;
    if (event is PointerScrollInertiaCancelEvent) {
      _cancelWheel(_data(a));
      details.preventDefault();
      return true;
    }
    if (event is! PointerScrollEvent || !acceptsInput(a)) return false;
    final flip =
        event.kind == .mouse &&
        _behavior.pointerAxisModifiers.any(HardwareKeyboard.instance.logicalKeysPressed.contains);
    final input = flip ? flipAxis(a) : a;
    final delta = details.remainingPrimaryDelta(input);
    if (!delta.isFinite || delta == 0) return false;
    final key = (event.viewId, event.device, input);
    final owner = _ownerAt(key, a, event.position);
    final host = owner?.host ?? this;
    final p = host._data(owner?.axis ?? a);
    final amount = delta * host._sign(p);
    final chain = host._buildChain(p.axis);
    bool moves(double from) => (host._bound(p, from + amount) - from).abs() > precisionErrorTolerance;
    final target = p.wheel?.target;
    final can =
        chain?.canPreScroll(amount, .pointerScroll) == true || moves(p.pixels) || target != null && moves(target);
    if (!can && owner == null) return false;
    host._claimWheel(key, p.axis, event.position);
    if (!can) {
      details.preventDefault();
      details.stopPropagation();
      return true;
    }
    details.consumePrimaryDelta(input, delta);
    final rest = amount - (chain?.preScroll(amount, .pointerScroll) ?? 0);
    if (rest.abs() > precisionErrorTolerance) host._applyWheel(p, event, rest);
    return true;
  }

  _WheelClaim? _ownerAt(_WheelKey key, Axis a, Offset point) {
    final claim = _owners[key];
    if (claim == null || !claim.timer.isActive) return null;
    final owner = claim.host;
    // 未移动 10px 时无需遍历祖先；超过阈值仍允许同轴嵌套列表跨过彼此。
    if (owner._active && !owner._disposed && owner.acceptsInput(claim.axis)) {
      final box = owner.context.findRenderObject();
      final near = (point - claim.start).distanceSquared < 100;
      if (box is RenderBox &&
          box.attached &&
          box.hasSize &&
          (Offset.zero & box.size).contains(box.globalToLocal(point)) &&
          (near || a == claim.axis && (owner == this || owner._above(this) || _above(owner)))) {
        return claim;
      }
    }
    _owners.remove(key)?.timer.cancel();
    owner._cancelWheel(owner._data(claim.axis));
    return null;
  }

  bool _above(ScrollState child) {
    for (var p = Scroll.maybeOf(child.context); p != null; p = Scroll.maybeOf(p.context)) {
      if (p == this) return true;
    }
    return false;
  }

  void _claimWheel(_WheelKey key, Axis a, Offset point) {
    final old = _owners[key];
    final claim = old != null && old.host == this && old.axis == a ? old : (_owners[key] = .new(this, a, point));
    old?.timer.cancel();
    // 过期只解除接收权。首帧延迟时保留原接收者，新输入接管才停止旧动画。
    claim.timer = Timer(const .new(milliseconds: 500), () {
      if (_enabled(a)?.motion != .wheel) _owners.remove(key);
    });
    if (old != null && old != claim) old.host._cancelWheel(old.host._data(old.axis));
  }

  void _releaseWheel(Axis a, {bool expiredOnly = false}) {
    _owners.removeWhere((_, claim) {
      if (claim.host != this || claim.axis != a || expiredOnly && claim.timer.isActive) return false;
      claim.timer.cancel();
      return true;
    });
  }

  /// 同向连滚累积到前一个目标，变向则从当前位置重新计步。触控板直接移动，不叠加惯性。
  void _applyWheel(_ScrollData p, PointerScrollEvent event, double delta) {
    if (_disposed || p.range == null || !delta.isFinite) return;
    if (defaultTargetPlatform != .windows) return _jump(p, p.pixels + delta, .wheel);
    final w = p.wheel ??= .new();
    if (event.kind != .mouse || _touchpad(w, event, delta)) {
      _cancelWheel(p);
      return _jump(p, p.pixels + delta, .wheel);
    }
    final last = w.last, time = event.timeStamp;
    final burst =
        last != null && w.direction == delta.sign && time >= last && time - last <= const .new(milliseconds: 90);
    w.burst = burst ? math.min(w.burst + 1, 6) : 0;
    w.direction = delta.sign;
    w.last = time;
    final pixels = p.pixels;
    final previous = w.target ?? pixels;
    final remaining = previous - pixels;
    final base = remaining.abs() > _epsilon && remaining.sign != delta.sign ? pixels : previous;
    final target = _bound(p, base + delta * (1 + w.burst * .5));
    if ((target - previous).abs() <= _epsilon) return;

    if (p.motion != .wheel || p.instant) {
      final id = _begin(p, .wheel);
      if (id != p.generation) return;
    } else {
      // 等待期内续滚：撤销旧定时器，不中断这一段活动。
      p.unlock?.call();
      p.unlock = null;
    }
    final now = _wheelTime(w);
    final (from, speed) = w.target == null ? (pixels, 0.0) : _sample(w, now);
    final distance = target - from;
    if (distance.abs() <= _epsilon) {
      final id = p.generation;
      _write(p, target);
      if (id == p.generation) _cancelWheel(p);
      return;
    }

    // 最长 200 ms。承接上一段末速度时限制初始斜率，保证单调、无过冲。
    final seconds = speed * distance > 0 ? math.min(.2, 2.5 * distance / speed) : .2;
    w.start = now;
    w.end = now + .new(microseconds: math.max(1, (seconds * 1e6).round()));
    w.slope = (speed * seconds / distance).clamp(2.0, 3.0);
    w.from = from;
    w.target = target;
    p.velocity = speed;
    // 静止鼠标只延迟帧尾重命中，真实输入立刻放行；续滚复用订阅。
    if (w.unwatch == null && WidgetsBinding.instance.mouseTracker.mouseIsConnected) {
      w.unwatch = EventEngin.observe((e) {
        if (e.kind == .mouse && e is! PointerSignalEvent) _restoreHover(w);
      }, viewId: event.viewId);
    }
    final ticker = p.ticker ??= createTicker((elapsed) => _tickWheel(p, w, elapsed));
    if (!ticker.isActive) ticker.start();
  }

  // 在本帧的 ticker 之前也可能收到新输入，不能拿设备时间戳和帧时钟相减。
  static Duration _wheelTime(_WheelData w) {
    final clock = SchedulerBinding.instance;
    if (w.origin == null || clock.schedulerPhase == .idle) return w.elapsed;
    final now = clock.currentFrameTimeStamp - w.origin!;
    return now > w.elapsed ? now : w.elapsed;
  }

  /// 同一个三次 Hermite 多项式同时给出位置和速度，续接时不回到上一帧。
  static (double, double) _sample(_WheelData w, Duration time) {
    if (time >= w.end) return (w.target!, 0);
    final us = (w.end - w.start).inMicroseconds;
    final t = (time - w.start).inMicroseconds.clamp(0, us) / us;
    final u = 1 - t;
    final delta = w.target! - w.from;
    final value = t * t * (3 - 2 * t) + w.slope * t * u * u;
    final derivative = u * (6 * t + w.slope * (1 - 3 * t));
    return (w.from + delta * value, delta * derivative * 1e6 / us);
  }

  void _tickWheel(_ScrollData p, _WheelData w, Duration elapsed) {
    w.elapsed = elapsed;
    w.origin ??= SchedulerBinding.instance.currentFrameTimeStamp - elapsed;
    final id = p.generation;
    final (value, speed) = _sample(w, elapsed);
    p.velocity = speed;
    final excess = _write(p, value);
    if (id != p.generation) return;
    if (excess.abs() > precisionErrorTolerance) return _cancelWheel(p);
    if (elapsed < w.end) return;
    // 续滚期只保留活动，不再为静止的画面请求帧。晚到的末帧也计入这 150 ms。
    final remaining = w.end + const .new(milliseconds: 150) - elapsed;
    if (remaining <= .zero) return _cancelWheel(p);
    p.ticker!.stop();
    _resetCurve(w);
    // 接管时 _begin 释放旧代次的定时器；回调不能再停止后来的命令。
    p.unlock = Timer(remaining, () {
      if (id == p.generation) _cancelWheel(p);
    }).cancel;
  }

  static void _resetCurve(_WheelData w) {
    w.target = null;
    w.origin = null;
    w.elapsed = .zero;
  }

  /// Timer 收尾可能已没有下一帧。只在实际拦过命中时按最新布局补一次检查，不缓存旧行。
  static void _restoreHover(_WheelData w, {bool repaint = true}) {
    w.unwatch?.call();
    w.unwatch = null;
    if (w.deferred && repaint) SchedulerBinding.instance.ensureVisualUpdate();
    w.deferred = false;
  }

  /// 只停止本轴滚轮，不能打断已经接管的拖动或定位。
  void _cancelWheel(_ScrollData p) {
    if (!_disposed && p.motion == .wheel && !p.instant) _begin(p, .idle);
  }

  /// 活动时钟由 _begin 统一释放，这里只清理滚轮独有的资源，不递归 stop。
  void _clearWheel(_ScrollData p) {
    final w = p.wheel;
    if (w == null) return;
    _restoreHover(w, repaint: !_disposed);
    _resetCurve(w);
    w.last = null;
  }

  // 小步输入后的 80 ms 内即使跨过嵌套视口，也仍按同一触控板序列处理。
  bool _touchpad(_WheelData w, PointerScrollEvent event, double delta) {
    final id = (event.viewId, event.device);
    if (delta.abs() > 20 && !_touchpads.containsKey(id)) return false;
    _releaseDevice(w);
    w.device = id;
    _touchpads[id]?.cancel();
    w.pad = _touchpads[id] = Timer(const .new(milliseconds: 80), () => _touchpads.remove(id));
    return true;
  }

  void _releaseDevice(_WheelData? w) {
    if (w == null || w.pad == null) return;
    if (_touchpads[w.device] == w.pad) _touchpads.remove(w.device);
    w.pad!.cancel();
    w.pad = null;
  }
}
