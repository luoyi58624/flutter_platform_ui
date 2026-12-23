part of 'dispatcher.dart';

/// 连击距离容差，按指针设备精度区分。
abstract final class _TapSlop {
  /// 鼠标与手写笔的连击容差，接近桌面系统默认的双击矩形（Windows 为 4×4 像素）。
  static const double _precise = 4;

  /// 连续两次点击仍算作连击的最大距离。
  ///
  /// 鼠标与手写笔定位精确，沿用触摸的 [kDoubleTapSlop] 会把相隔几个词的两次点击误判为双击；
  /// 触摸及未知设备保留官方容差。
  static double of(PointerDeviceKind kind) => switch (kind) {
    PointerDeviceKind.mouse || PointerDeviceKind.stylus || PointerDeviceKind.invertedStylus => _precise,
    _ => kDoubleTapSlop,
  };
}

extension _TapEvents on EventDispatcher {
  ElTapEventDetails _tapDetails(PointerEvent input, {int? buttons, int count = 0}) => ElTapEventDetails(
    originalEvent: input,
    globalPosition: input.position,
    localPosition: _local(input.position),
    buttons: buttons ?? input.buttons,
    tapCount: count,
    pointerCount: activePointerCount,
  );

  ElLongPressEventDetails _longPressDetails(PointerEvent down) => ElLongPressEventDetails(
    originalEvent: down,
    globalPosition: down.position,
    localPosition: _local(down.position),
    buttons: down.buttons,
    pointerCount: activePointerCount,
  );

  bool _allowsLongPress(PointerDeviceKind kind) => _longPressDevices?.contains(kind) ?? true;

  /// 只监听长按时，排除的设备不参与主键竞争。同一宿主的点击和其他按键仍然有效。
  bool _wantsTap(PointerDownEvent down) =>
      _shape.wantsTap(down.buttons) &&
      (down.buttons != kPrimaryButton || !_shape.longPressOnly || _allowsLongPress(down.kind));

  bool _canTransform(PointerEvent down) =>
      (_dragDevices?.contains(down.kind) ?? true) &&
      (down is PointerPanZoomStartEvent || down.buttons == kPrimaryButton);

  /// 只有连击监听才记录历史，单击不分配窗口状态。
  void _countTap(PointerDownEvent down) {
    if (_shape.maxTaps == 1) return;
    final state = _tapSequence ??= _TapSequence();
    EventDispatcher._retaining.add(this);
    final close =
        state.window?.isActive == true &&
        down.timeStamp - state.time <= _doubleTapInterval &&
        (down.position - state.position!).distance <= _TapSlop.of(down.kind);
    state.window?.cancel();
    final pending = state.deferred;
    state.deferred = null;
    if (!close) pending?.call();
    if (!identical(_tapSequence, state)) return;
    state.count = close && state.count < _shape.maxTaps ? state.count + 1 : 1;
    state.downPosition = down.position;
  }

  /// 确认点击后打开连击窗口，窗口结束时派发延后的单击并释放历史。
  void _confirmTap(PointerUpEvent up) {
    final state = _tapSequence;
    if (state == null) return;
    // 以按下位置作连击参照，与桌面系统以首次按下为中心的双击矩形一致，按下后的小幅移动不影响判断。
    state.position = state.downPosition ?? up.position;
    state.time = up.timeStamp;
    final maxTaps = _shape.maxTaps;
    if (maxTaps == 1 || state.count >= maxTaps) return _resetTaps();
    state.window = Timer(_doubleTapInterval, () {
      if (!identical(_tapSequence, state)) return;
      _tapSequence = null;
      _settle();
      final pending = state.deferred;
      state.deferred = null;
      pending?.call();
    });
  }

  void _resetTaps() {
    final state = _tapSequence;
    if (state == null) return;
    _tapSequence = null;
    _settle();
    state.window?.cancel();
    state.deferred = null;
  }

  bool _contains(Offset global) {
    if (!_render.attached || !_render.hasSize) return true;
    return hitBoundsContainsGlobal?.call(global) ??
        (Offset.zero & _render.size).contains(_render.globalToLocal(global));
  }

  void _press(PointerDownEvent down) {
    if (_pressed != null || down.buttons != kPrimaryButton) return;
    final state = _pressState ??= _PressState();
    EventDispatcher._retaining.add(this);
    state.pointer = down.pointer;
    final touch = down.kind == PointerDeviceKind.touch;
    state.pressTimer?.cancel();
    state.holdTimer?.cancel();
    final delay = touch ? _delayTouchDown : Duration.zero;
    state.pressTimer = delay > Duration.zero ? Timer(delay, () => _show(true)) : null;
    if (state.pressTimer == null) _show(true);
    if (!identical(_pressState, state)) return;
    final hold = touch ? _delayTouchUp : Duration.zero;
    state.holdTimer = hold > Duration.zero ? Timer(hold, () => state.pointer == null ? _show(false) : null) : null;
  }

  /// 触摸确认点击时保留最短反馈时长，反馈结束立即释放按压状态。
  void _release({bool tapped = false}) {
    final state = _pressState;
    if (state == null || state.pointer == null) return;
    state.pointer = null;
    state.pressTimer?.cancel();
    if (tapped && state.shown && state.holdTimer?.isActive == true) return;
    state.holdTimer?.cancel();
    _show(false);
  }

  void _show(bool value) {
    final state = _pressState;
    if (state == null) return;
    final changed = state.shown != value;
    state.shown = value;
    if (!value && state.pointer == null) {
      state.pressTimer?.cancel();
      state.holdTimer?.cancel();
      _pressState = null;
      _settle();
    }
    if (changed) onTapChanged?.call(isTapPressed);
  }
}

/// 一条路线上的点击候选：按下、连击、长按与最终点击。
///
/// 路线上有宿主为本次按键声明点击或长按时才创建，因此只对应 [PointerDownEvent]。
final class _RouteTaps {
  _RouteTaps(this.route) {
    assert(() {
      BenchmarkProbe.eventRouteTapsInstantiateCount++;
      return true;
    }());
  }

  final _Route route;

  // 记录按下时被挡住的宿主。即便截断节点同步离场或祖先更换监听，也不能补收本轮点击。
  Set<EventDispatcher>? _blocked;
  Set<EventDispatcher>? _blockedMultiTap;

  // pressed 收到按下、松手时收到抬起；eligible 仍有资格触发点击；outside 暂时移出点击边界。
  var pressed = <EventDispatcher>[];
  var eligible = <EventDispatcher>[];
  Set<EventDispatcher>? outside;
  Map<EventDispatcher, Duration>? longPressTargets;
  Timer? longPress;
  PointerUpEvent? pendingUp;

  /// 仍有宿主等待抬起。
  bool get engaged => pressed.isNotEmpty;

  bool get _primary => route.down.buttons == kPrimaryButton;

  /// 派发按下并登记连击与长按。
  void begin(List<EventDispatcher> hosts, PointerDownEvent input, List<EventDispatcher> path) {
    eligible = hosts;
    // 按实际命中顺序进入 TapDown（包括只有 onTap 样式、没有点击回调的节点）。
    // path 是按下时的快照，回调中卸载节点不会改变截断下标。
    final stop = _Route._bubble(
      path,
      (event) => switch (route.down.buttons) {
        kSecondaryButton => event.onSecondaryTapDown,
        kTertiaryButton => event.onTertiaryTapDown,
        kForwardMouseButton => event.onForwardTapDown,
        kBackMouseButton => event.onBackTapDown,
        kPrimaryButton => event.onTapDown,
        _ => null,
      },
      (host) => host._tapDetails(input),
      prepare: (host) {
        if (!route.hosts.contains(host) || !route._allowsRaw(host) || host._drag != null) return false;
        final candidate = eligible.contains(host);
        if (_primary && (candidate || host.onTapChanged != null)) host._press(input);
        return candidate && host._live && eligible.contains(host);
      },
    );
    if (stop >= 0) _blockOutside(path, stop);
    pressed = List.of(eligible);
    if (!_primary) return;
    for (final host in eligible) {
      host._countTap(input);
    }
    for (final count in const [2, 3]) {
      final hosts = eligible.where((host) => host._tapCount == count).toList();
      final stop = _Route._bubble(
        hosts,
        (e) => count == 2 ? e.onDoubleTapDown : e.onTripleTapDown,
        (host) => host._tapDetails(input, count: count),
      );
      if (stop >= 0) (_blockedMultiTap ??= {}).addAll(hosts.skip(stop + 1));
    }
    // 未单独指定延迟的祖先继续接收内层长按冒泡，仍能用 preventDefault 拒绝认领。
    Duration? delay;
    for (final host in eligible) {
      if (host._e.onLongPress == null || !host._allowsLongPress(input.kind)) continue;
      delay = host._e.config?.longPressDelay ?? delay ?? host._longPressDelay;
      (longPressTargets ??= {})[host] = delay;
    }
    if (longPressTargets != null) _scheduleLongPress();
  }

  /// 同一指针只保留一个计时器。不同延迟按最早到期顺序竞争，相同延迟仍由内向外冒泡。
  void _scheduleLongPress([Duration? elapsed]) {
    Duration? next;
    for (final delay in longPressTargets!.values) {
      if (elapsed != null && delay <= elapsed) continue;
      if (next == null || delay < next) next = delay;
    }
    final deadline = next;
    if (deadline == null) return;
    final wait = deadline - (elapsed ?? Duration.zero);
    void fire() => _fireLongPress(deadline);
    // 同一调用栈里紧随的取消或抬起仍能撤销零延迟长按。
    longPress = wait <= Duration.zero ? _MicrotaskTimer(fire) : Timer(wait, fire);
  }

  void _blockOutside(List<EventDispatcher> path, int stop) {
    for (final host in path.skip(stop + 1)) {
      if (!route._ended) (_blocked ??= {}).add(host);
      if (pressed.remove(host)) {
        cancel(host);
      } else {
        eligible.remove(host);
      }
      if (host._pressed == route.pointer) host._release();
    }
  }

  /// 只处理到达此节点的移动。移出边界时取消反馈，移回时重新派发按下。
  void move(EventDispatcher host, PointerEvent event, double distance) {
    if (!eligible.contains(host)) return;
    if (event is PointerMoveEvent &&
        _primary &&
        host._e.onLongPress != null &&
        distance > host._longPressCancelDistance) {
      longPressTargets?.remove(host);
      if (host._shape.longPressOnly) {
        eligible.remove(host);
        return;
      }
    }
    final limit = host._tapCancelDistance ?? (_primary ? null : 10.0);
    if (limit != null) {
      if (distance > limit) cancel(host);
      return;
    }
    final inside = host._contains(route.position);
    if (inside != (outside?.contains(host) ?? false)) return;
    if (inside) {
      outside?.remove(host);
    } else {
      (outside ??= {}).add(host);
    }
    if (host._pressed == route.pointer) {
      host._pressState?.pressTimer?.cancel();
      host._show(inside);
    }
    if (!_primary) return;
    if (!inside) return host._call(host._event?.onTapCancel, event);
    final handler = host._event?.onTapDown;
    if (handler == null) return;
    final path = route.hosts.toList();
    final details = host._tapDetails(event);
    host._invoke(handler, details);
    if (details.propagationStopped) _blockOutside(path, path.indexOf(host));
  }

  /// 松手前按最终位置再核对一次候选。
  ///
  /// 按住期间视图可能被重挂或重排到别处，指针并没有移动，移动时的核对覆盖不到；
  /// 重挂保留按压序列，但已不在指针下的视图不应完成点击。
  void settle(PointerUpEvent event) {
    final distance = route.moved.distance;
    for (final host in eligible.toList()) {
      if (host._live) move(host, event, distance);
    }
  }

  /// 松手：派发抬起，仍有资格的候选在竞技场裁决后触发点击。
  void end(PointerUpEvent event, {required bool flung}) {
    if (pressed.isEmpty) return;
    // tapUp 对应真实松手；tap 还要求点击资格仍在。
    final path = pressed.toList();
    final stop = _Route._bubble(
      path,
      (event) => switch (route.down.buttons) {
        kSecondaryButton => event.onSecondaryTapUp,
        kTertiaryButton => event.onTertiaryTapUp,
        kForwardMouseButton => event.onForwardTapUp,
        kBackMouseButton => event.onBackTapUp,
        kPrimaryButton => event.onTapUp,
        _ => null,
      },
      (host) => host._tapDetails(event, buttons: route.down.buttons),
      prepare: (host) {
        if (host._pressed == route.pointer) host._release(tapped: outside?.contains(host) != true);
        // 释放反馈可以同步更换监听，派发前再检查本次按下的资格。
        return host._live && pressed.contains(host);
      },
    );
    if (stop >= 0) _blockOutside(path, stop);
    if (outside case final outside?) eligible.removeWhere(outside.contains);
    // 只监听长按且松手前未认领手势时，让外层 Flutter 点击识别器继续裁决。
    if (_primary && !flung && route._scales == null && path.every((host) => host._shape.longPressOnly)) {
      route._resolve(.rejected);
      return;
    }
    if (!flung && eligible.isNotEmpty) {
      route._entry == null || route._accepted ? fire(event) : pendingUp = event;
    }
  }

  /// 竞技场胜出后补发等待裁决的点击。
  void firePendingUp() {
    final up = pendingUp;
    pendingUp = null;
    if (up != null) fire(up);
  }

  void fire(PointerUpEvent up) {
    final down = route.down;
    // 松手后的竞技场裁决或连击延迟可能晚于路线清理，点击必须自行保留按下来源。
    ElTapEventDetails details(EventDispatcher host, PointerEvent input, {int count = 0}) =>
        host._tapDetails(input, buttons: down.buttons, count: count)..bindEagerSource(host, down);
    final hosts = eligible.where((host) => host._live).toList();
    eligible = [];
    if (!_primary) {
      _Route._bubble(
        hosts,
        (event) => switch (route.down.buttons) {
          kSecondaryButton => event.onSecondaryTap,
          kTertiaryButton => event.onTertiaryTap,
          kForwardMouseButton => event.onForwardTap,
          kBackMouseButton => event.onBackTap,
          _ => null,
        },
        (host) => details(host, up),
      );
      return;
    }
    final counts = {for (final host in hosts) host: host._tapCount};
    for (final host in hosts) {
      host._confirmTap(up);
    }
    for (final count in const [2, 3]) {
      final hosts = counts.keys
          .where((host) => counts[host] == count && _blockedMultiTap?.contains(host) != true)
          .toList();
      _Route._bubble(
        hosts,
        (e) => count == 2 ? e.onDoubleTap : e.onTripleTap,
        (host) => details(host, down, count: count),
      );
    }
    _Route._bubble(
      hosts,
      (event) => event.onTap,
      (host) => details(host, up, count: counts[host]!),
      dispatch: (host, event) {
        if (host._ignoreDoubleTapDelay || host._shape.maxTaps == 1) {
          host._invoke(host._event?.onTap, event);
        } else if (counts[host] == 1) {
          // 只保存当前节点的 onTap；祖先、后代和其它事件继续独立派发。
          // 到期后只调用自身，不重新冒泡，也不追溯影响已派发的回调。
          host._deferred = () => host._invoke(host._event?.onTap, event);
        }
      },
    );
  }

  void _fireLongPress(Duration deadline) {
    longPress = null;
    if (route._rejected || route._closed) return;
    final owners = eligible
        .where((host) => host._live && longPressTargets?[host] == deadline && !(outside?.contains(host) ?? false))
        .toList();
    if (owners.isEmpty) {
      _scheduleLongPress(deadline);
      return;
    }
    final details = <ElLongPressEventDetails>[];
    final stop = _Route._bubble(
      owners,
      (event) => event.onLongPress,
      (host) => (details..add(host._longPressDetails(route.down))).last,
    );
    // 业务拒绝默认动作时不认领指针，点击资格保留。
    if (details.any((details) => details.defaultPrevented)) return;
    route.claim();
    cancelAll();
    if (stop >= 0) route.exclusive(owners[stop]);
  }

  void cancel(EventDispatcher host) {
    if (!eligible.remove(host)) return;
    host._resetTaps();
    if (host._pressed == route.pointer) host._release();
    if (_primary && outside?.contains(host) != true && host._event?.onTapCancel != null) {
      host._call(host._event?.onTapCancel, route.last);
    }
  }

  void cancelAll() {
    longPress?.cancel();
    for (final host in eligible.toList()) {
      cancel(host);
    }
  }

  /// 宿主换了回调结构：按新声明加入或退出候选，已按下的成员保持原状。
  void reseed(EventDispatcher host, bool wanted) {
    if (_blocked?.contains(host) == true) return;
    if (!wanted) {
      eligible.remove(host);
    } else if (!pressed.contains(host)) {
      eligible = route._resync(eligible, host, true);
      pressed = route._resync(pressed, host, true);
    }
  }
}

/// 在当前事件处理收尾的微任务中执行的零延迟计时器，取消方式与 [Timer] 一致。
final class _MicrotaskTimer implements Timer {
  _MicrotaskTimer(void Function() callback) {
    scheduleMicrotask(() {
      if (!_active) return;
      _active = false;
      callback();
    });
  }

  bool _active = true;

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;

  @override
  void cancel() => _active = false;
}

/// 一次指针按压及其最短反馈时长。
final class _PressState {
  _PressState() {
    assert(() {
      BenchmarkProbe.eventPressStateInstantiateCount++;
      return true;
    }());
  }

  int? pointer;
  bool shown = false;
  Timer? pressTimer, holdTimer;
}

/// 仅双击或三击监听跨按下保留的历史。
final class _TapSequence {
  _TapSequence() {
    assert(() {
      BenchmarkProbe.eventTapSequenceInstantiateCount++;
      return true;
    }());
  }

  int count = 0;
  Offset? position;
  Offset? downPosition;
  Duration time = Duration.zero;
  Timer? window;
  VoidCallback? deferred;
}
