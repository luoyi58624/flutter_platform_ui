part of '../engin.dart';

typedef _TapSelector = EventHandler<TapEventDetails>? Function(Event);

extension _TapEvents on EventEngin {
  bool _allowsLongPress(PointerDeviceKind kind) => _longPressDevices?.contains(kind) ?? true;

  /// 设备过滤只排除纯长按候选，不能连带禁用点击或其他按键。
  bool _wantsTap(PointerDownEvent down) =>
      _shape.wantsTap(down.buttons) &&
      (down.buttons != kPrimaryButton || !_shape.longPressOnly || _allowsLongPress(down.kind));

  bool _canTransform(PointerEvent down) =>
      (_dragDevices?.contains(down.kind) ?? true) &&
      (down is PointerPanZoomStartEvent || down.buttons == kPrimaryButton);

  /// 连击以两次按下的位置为准，鼠标和笔使用更小的容差，避免相隔几个词仍算双击。
  void _countTap(PointerDownEvent down) {
    final state = _tapSequence ??= _TapSequence();
    EventEngin._retaining.add(this);
    final slop = switch (down.kind) {
      PointerDeviceKind.mouse || PointerDeviceKind.stylus || PointerDeviceKind.invertedStylus => 4.0,
      _ => kDoubleTapSlop,
    };
    final close =
        state.window?.isActive == true &&
        down.timeStamp - state.time <= _doubleTapInterval &&
        (down.position - state.position).distanceSquared <= slop * slop;
    state.window?.cancel();
    final pending = state.deferred;
    state.deferred = null;
    if (!close && pending != null) _invoke(_event?.onTap, pending);
    if (!identical(_tapSequence, state)) return;
    state.count = close ? state.count + 1 : 1;
    state.position = down.position;
  }

  /// 确认点击后打开连击窗口，窗口结束时派发延后的单击并释放历史。
  void _confirmTap(PointerUpEvent up) {
    final state = _tapSequence;
    if (state == null || state.count >= _shape.maxTaps) return _resetTaps();
    state.time = up.timeStamp;
    state.window?.cancel();
    state.window = Timer(_doubleTapInterval, () => _resetTaps(flush: true));
  }

  void _resetTaps({bool flush = false}) {
    final state = _tapSequence;
    if (state == null) return;
    _tapSequence = null;
    state.window?.cancel();
    _settle();
    final pending = state.deferred;
    if (flush && pending != null) _invoke(_event?.onTap, pending);
  }

  bool _contains(Offset global) {
    if (!_render.attached || !_render.hasSize) return true;
    return hitBoundsContainsGlobal?.call(global) ??
        (Offset.zero & _render.size).contains(_render.globalToLocal(global));
  }

  /// 仅在滚动区尚未判定点击还是拖动时等待。显式延迟（包括零）优先。
  void _press(PointerDownEvent down, bool waitForDrag) {
    if (_pressed != null || down.buttons != kPrimaryButton) return;
    final state = _pressState ??= _PressState();
    state.pointer = down.pointer;
    final touch = down.kind == PointerDeviceKind.touch;
    state.pressTimer?.cancel();
    state.holdTimer?.cancel();
    final configured = touch ? _delayTouchDown : Duration.zero;
    state.showOnTap = waitForDrag && configured == null;
    final delay = configured ?? (state.showOnTap ? kPressTimeout : Duration.zero);
    final hold = touch ? _delayTouchUp : Duration.zero;
    // 默认共用一个 100ms 计时器：仍按住则亮起，已确认轻点则结束反馈。
    state.pressTimer = delay > Duration.zero ? Timer(delay, () => _show(state.pointer != null)) : null;
    state.holdTimer = state.showOnTap && delay == hold
        ? state.pressTimer
        : hold > Duration.zero
        ? Timer(hold, () => state.pointer == null ? _show(false) : null)
        : null;
    if (state.pressTimer == null) _show(true);
  }

  /// 触摸确认点击时保留最短反馈时长，反馈结束立即释放按压状态。
  void _release({bool tapped = false}) {
    final state = _pressState;
    if (state == null || state.pointer == null) return;
    state.pointer = null;
    if (tapped && (state.shown || state.showOnTap) && state.holdTimer?.isActive == true) {
      // 按下期间沿活跃路线即可取消。只有松手后确实还在显示的反馈才登记。
      EventEngin._retaining.add(this);
      if (state.pressTimer != state.holdTimer) state.pressTimer?.cancel();
      if (!state.shown) _show(true);
      return;
    }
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
    if (changed) onTapChanged?.call(pressVisible);
  }
}

/// 一次按下的配对释放、点击资格和暂时出界彼此独立；不再为每种资格复制命中路径。
final class _TapTarget {
  bool active = true, outside = false;
  bool multiBlocked = false;
  int count = 1;
  Duration? deadline;
}

/// 首个点击候选直接持有路线状态，后续候选才单独分配。反馈、连击历史保留在宿主。
final class _RouteTaps extends _TapTarget {
  _RouteTaps(this.route) : assert(++BenchmarkProbe.eventRouteTapsInstantiateCount > 0);

  final _Route route;
  late final _down = route.down as PointerDownEvent;
  bool get _primary => _down.buttons == kPrimaryButton;

  // 只选一次按键族，派发时仍取宿主当前声明，不在每个阶段创建选择闭包。
  static final _main = (down: (Event e) => e.onTapDown, up: (Event e) => e.onTapUp, tap: (Event e) => e.onTap);
  static final _buttons = <int, ({_TapSelector down, _TapSelector up, _TapSelector tap})>{
    kSecondaryButton: (down: (e) => e.onSecondaryTapDown, up: (e) => e.onSecondaryTapUp, tap: (e) => e.onSecondaryTap),
    kTertiaryButton: (down: (e) => e.onTertiaryTapDown, up: (e) => e.onTertiaryTapUp, tap: (e) => e.onTertiaryTap),
    kForwardMouseButton: (down: (e) => e.onForwardTapDown, up: (e) => e.onForwardTapUp, tap: (e) => e.onForwardTap),
    kBackMouseButton: (down: (e) => e.onBackTapDown, up: (e) => e.onBackTapUp, tap: (e) => e.onBackTap),
  };
  late final _button = _primary ? _main : _buttons[_down.buttons]!;

  // 单候选不建表。截断只清空资格，保留宿主身份，避免换监听时复活。
  EventEngin? _first;
  Map<EventEngin, _TapTarget?>? _others;
  _TapTarget? _slot(EventEngin host) => identical(_first, host) ? this : _others?[host];
  Timer? _timer;
  bool _holding = false, _multiple = false, _confirmed = false;

  bool paired(EventEngin host) => _slot(host) != null;
  bool eligible(EventEngin host) => _slot(host)?.active == true;
  void drop(EventEngin host) {
    if (identical(host, _first)) _first = null;
    (_others ??= {})[host] = null;
  }

  void suppress(EventEngin host) => _slot(host)?.active = false;
  void clearLongPress(EventEngin host) => _slot(host)?.deadline = null;

  /// 更换声明只加入从未进入过的候选，不恢复失权或被挡住的宿主。
  void reseed(EventEngin host, bool wanted) {
    if (!wanted) return suppress(host);
    if (identical(host, _first)) return;
    if (_first == null && _others == null) {
      _first = host;
    } else {
      (_others ??= {}).putIfAbsent(host, _TapTarget.new);
    }
  }

  TapEventDetails _details(EventEngin host, PointerEvent input, [int count = 0]) => TapEventDetails(
    originalEvent: input,
    globalPosition: input.position,
    localPosition: host._local(input.position, route._matrixOf(host)),
    buttons: _down.buttons,
    downEvent: _down,
    tapCount: count,
    pointerCount: !route._closed && _Route.count == 1 ? (route._ended ? 0 : 1) : host.pointerCount,
  );

  /// 一次遍历完成本阶段的配对、反馈和派发。先让整条路径收到 TapUp，再确认点击。
  void pair(PointerEvent input, {bool flung = false}) {
    final path = route.hosts;
    final pressing = input is PointerDownEvent;
    final select = pressing ? _button.down : _button.up;
    Duration? inherited, earliest;
    TapEventDetails? previous;
    for (var i = 0; i < path.length; i++) {
      if (route._closed) return;
      final host = path[i];
      if (!host._live || !route._allowsRaw(host)) continue;
      if (pressing) {
        if (host._drag != null || !identical(path, route.hosts) && !host._belongs(route)) continue;
        final candidate = host._wantsTap(input);
        // 在业务回调前配对；取消自身点击仍保留 TapUp。
        if (candidate) reseed(host, true);
        if (_primary && (candidate || host.onTapChanged != null)) {
          if (!candidate) route._feedback = true;
          host._press(input, i < (route._drags?.deferBefore ?? 0));
        }
        if (!candidate || !host._live || !eligible(host)) continue;
        if (_primary && host._shape.maxTaps > 1) _multiple = true;
        if (_primary && host._e.onLongPress != null && host._allowsLongPress(input.kind)) {
          // 没有另设延迟的祖先与内层在同一截止时间收到长按。
          final delay = host._e.config?.longPressDelay ?? inherited ?? host._longPressDelay;
          _slot(host)!.deadline = inherited = delay;
          if (earliest == null || delay < earliest) earliest = delay;
        }
      } else {
        if (!paired(host)) continue;
        if (host._pressed == route.pointer) {
          host._release(tapped: true);
          if (!host._live || !paired(host)) continue;
        }
      }
      if (select(host._e) == null) continue;
      final details = _details(host, input);
      // 局部坐标解析和业务回调均可同步换监听，甚至用同编号指针开始下一次交互。
      if (route._closed) return;
      if (!paired(host)) continue;
      if (previous != null) details._inherit(previous);
      host._invoke(select(host._e), details);
      if (route._closed) return;
      if (details.propagationStopped) {
        _blockOutside(path, i);
        break;
      }
      previous = details;
    }
    if (flung || route._closed) return;
    _confirmed = !pressing;
    if (_multiple) _multi(path, input);
    if (earliest != null && !route._closed) _schedule(earliest);
    if (input is PointerUpEvent) _tap(input);
  }

  /// 只遍历仍有资格的点击，延迟的单击只保留本节点详情。
  void _tap(PointerUpEvent event) {
    TapEventDetails? previous;
    for (final host in route.hosts) {
      if (route._closed) return;
      final slot = _slot(host);
      if (slot == null || !slot.active || !host._live) continue;
      if (_button.tap(host._e) == null) continue;
      final details = _details(host, event, _primary ? slot.count : 0);
      if (route._closed) return;
      if (!eligible(host)) continue;
      if (previous != null) details._inherit(previous);
      if (_multiple && host._shape.maxTaps > 1 && !host._ignoreDoubleTapDelay) {
        if (details.tapCount == 1) host._tapSequence?.deferred = details;
      } else {
        host._invoke(_button.tap(host._e), details);
      }
      if (details.propagationStopped) break;
      previous = details;
    }
  }

  /// 普通阶段完成后才派发连击，避免祖先的一击落在子级的连击之后。
  void _multi(List<EventEngin> path, PointerEvent input) {
    var highest = 1;
    for (final host in path) {
      final slot = _slot(host);
      if (slot == null || !slot.active || !host._live || host._shape.maxTaps == 1) continue;
      if (input is PointerDownEvent) host._countTap(input);
      slot.count = host._tapSequence?.count ?? 1;
      highest = math.max(highest, slot.count);
      if (input is PointerUpEvent) host._confirmTap(input);
    }
    for (var count = 2; count <= highest; count++) {
      final stop = _Route._bubble(
        path,
        (e) => count == 2
            ? (_confirmed ? e.onDoubleTap : e.onDoubleTapDown)
            : (_confirmed ? e.onTripleTap : e.onTripleTapDown),
        (h) => _details(h, _down, count),
        prepare: (h) {
          final slot = _slot(h);
          return slot != null && slot.active && !slot.multiBlocked && slot.count == count;
        },
      );
      if (!_confirmed && stop >= 0) _blockOutside(path, stop, count);
    }
  }

  /// 连击只截断相同次数的外层回调，不改变普通点击的配对关系。
  void _blockOutside(List<EventEngin> path, int stop, [int? count]) {
    for (var i = stop + 1; i < path.length; i++) {
      final host = path[i];
      if (count != null) {
        final slot = _slot(host);
        if (slot?.count == count) slot!.multiBlocked = true;
      } else {
        cancel(host);
        drop(host);
        if (host._pressed == route.pointer) host._release();
      }
    }
  }

  void stopLongPress() {
    _holding = false;
    _timer?.cancel();
  }

  /// 同一指针只有最近一个截止计时器；同一截止内层先调，未参与时按原时间线推进。
  void _schedule(Duration deadline, [Duration elapsed = Duration.zero]) {
    _holding = true;
    void fire() {
      if (!_holding || route._closed) return;
      final path = route.hosts;
      LongPressEventDetails? last;
      Duration? next;
      final stop = _Route._bubble(
        path,
        (e) => e.onLongPress,
        (h) => last = LongPressEventDetails(
          originalEvent: _down,
          globalPosition: _down.position,
          localPosition: h._local(_down.position, route._matrixOf(h)),
          buttons: _down.buttons,
          pointerCount: h.pointerCount,
        ),
        prepare: (host) {
          final slot = _slot(host);
          final delay = slot?.deadline;
          if (delay == null || !slot!.active) return false;
          if (delay > deadline && (next == null || delay < next!)) next = delay;
          return delay == deadline && !slot.outside;
        },
      );
      // 默认动作标记沿冒泡传递，任一层拒绝时不认领指针，保留点击资格。
      if (!_holding || route._closed || last?.defaultPrevented == true) return;
      if (last == null) {
        if (next != null) _schedule(next!, deadline);
      } else if (stop >= 0) {
        route.exclusive(path[stop]);
      } else {
        cancelAll();
      }
    }

    // 零延迟在当前事件收尾的微任务中执行，同栈抬起或取消仍能撤销。
    if (deadline <= elapsed) return scheduleMicrotask(fire);
    _timer = Timer(deadline - elapsed, fire);
  }

  /// 边界查询、反馈与局部坐标计算均可能同步禁用宿主或重入同一指针。
  bool _canReenter(EventEngin host, PointerEvent event) =>
      !route._closed && identical(route.last, event) && host._live && eligible(host);

  /// 只处理到达此节点的移动。移出边界时取消反馈，移回时重新派发按下。
  void move(EventEngin host, PointerEvent event, double distance, [_TapTarget? slot]) {
    slot ??= _slot(host);
    if (slot == null || !slot.active) return;
    if (event is PointerMoveEvent && slot.deadline != null && distance > host._longPressCancelDistance) {
      slot.deadline = null;
      if (host._shape.longPressOnly) return suppress(host);
    }
    final limit = host._tapCancelDistance ?? (_primary ? null : 10.0);
    if (limit != null) {
      if (distance > limit) cancel(host);
      return;
    }
    final inside = host._contains(route.position);
    if (inside != slot.outside || !_canReenter(host, event)) return;
    slot.outside = !inside;
    if (host._pressed == route.pointer) {
      host._pressState?.pressTimer?.cancel();
      host._show(inside);
    }
    if (!inside) return host._invoke(host._event?.onTapCancel, event);
    if (host._event?.onTapDown == null || !_canReenter(host, event)) return;
    final path = route.hosts;
    final details = _details(host, event);
    if (!_canReenter(host, event)) return;
    host._invoke(host._event?.onTapDown, details);
    if (details.propagationStopped) _blockOutside(path, path.indexOf(host));
  }

  /// 重挂、重排可能改变边界，即使指针未移动也要在抬起前复核。
  void settle(PointerUpEvent event) {
    final distance = event.position == _down.position ? 0.0 : route.moved.distance;
    for (final host in route.hosts) {
      final slot = _slot(host);
      if (slot == null) continue;
      if (host._live) move(host, event, distance, slot);
      // 出界时已通知取消，此处只结清仍存在的连击历史。
      if (slot.outside) cancel(host);
    }
  }

  void cancel(EventEngin host) {
    final slot = _slot(host);
    if (_confirmed || slot == null || !slot.active) return;
    slot.active = false;
    host._resetTaps();
    if (host._pressed == route.pointer) host._release();
    if (_primary && !slot.outside) host._invoke(host._event?.onTapCancel, route.last);
  }

  void cancelAll() {
    stopLongPress();
    for (final host in route.hosts) {
      cancel(host);
    }
  }
}

/// 一次指针按压及其最短反馈时长。
final class _PressState {
  _PressState() : assert(++BenchmarkProbe.eventPressStateInstantiateCount > 0);

  int? pointer;
  bool shown = false, showOnTap = false;
  Timer? pressTimer, holdTimer;
}

/// 仅双击或三击监听跨按下保留的历史。
final class _TapSequence {
  _TapSequence() : assert(++BenchmarkProbe.eventTapSequenceInstantiateCount > 0);

  int count = 0;
  Offset position = Offset.zero;
  Duration time = Duration.zero;
  Timer? window;
  TapEventDetails? deferred;
}
