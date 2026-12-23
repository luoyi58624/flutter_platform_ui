part of 'dispatcher.dart';

extension _KeyboardEvents on EventDispatcher {
  _KeyboardState _ensureKeyboard() {
    EventDispatcher._retaining.add(this);
    return _keyboard ??= _KeyboardState();
  }

  void _pruneKeyboard() {
    final state = _keyboard;
    if (state == null || (state.held?.isNotEmpty ?? false) || (state.repeats?.isNotEmpty ?? false)) return;
    state.clock?.stop();
    _keyboard = null;
    _settle();
  }

  /// 重复限流只为实际订阅的键盘输入建立记录，释放或失焦后回收。
  void _deliverKey(ElKeyEventDetails details) {
    final input = details.originalEvent;
    final handler = switch (input) {
      KeyDownEvent() => _event?.onKeyDown,
      KeyRepeatEvent() => _event?.onKeyRepeat ?? _event?.onKeyDown,
      KeyUpEvent() => _event?.onKeyUp,
      _ => null,
    };
    final key = details.physicalKey, interval = _keyRepeatInterval;
    if (input is KeyDownEvent && details.logicalKey == LogicalKeyboardKey.escape) {
      _keyboard?.repeats?.clear();
    }
    if (input is KeyUpEvent || handler == null || interval == .zero) {
      _keyboard?.repeats?.remove(key);
      _pruneKeyboard();
      return _invoke(handler, details);
    }
    final state = _ensureKeyboard();
    final repeats = state.repeats ??= {};
    // 采样时钟在测试中随虚拟时间推进。
    final now = (state.clock ??= GestureBinding.instance.samplingClock.stopwatch()..start()).elapsed;
    final last = repeats[key];
    if (input is KeyRepeatEvent && last != null && now - last.$1 < interval) {
      if (last.$2) details.preventDefault();
      if (last.$3) details.stopPropagation();
      return;
    }
    repeats[key] = (now, false, false);
    _invoke(handler, details);
    if (identical(_keyboard, state) && repeats.containsKey(key)) {
      repeats[key] = (now, details.defaultPrevented, details.propagationStopped);
    }
  }

  /// 沿渲染祖先链冒泡，用于键盘与焦点。
  void _bubbleUp(ElEventDetails details, {bool? focused}) {
    for (RenderObject? render = _render; render != null; render = render.parent) {
      final target = render == _render ? this : EventDispatcher._hosts[render];
      if (target == null || target != this && (!render.attached || !target._live)) continue;
      if (details is ElKeyEventDetails) {
        if (target != this) details.setKeyboardTapMatched(false);
        target._deliverKey(details);
      } else if (details is ElFocusEventDetails) {
        if (target != this) details.localPosition = target._local(details.globalPosition, details);
        if (focused == false) target._keyboard?.repeats?.clear();
        target._pruneKeyboard();
        target._invoke(focused == true ? target._event?.onFocus : target._event?.onBlur, details);
      }
      if (details.propagationStopped) break;
    }
  }

  /// 保存指针请求焦点时的坐标。
  void _rememberFocusPosition(Offset global, Offset local) {
    _position = global;
    _focusPosition = local;
  }

  /// 沿当前渲染祖先链派发焦点变化。
  void _notifyFocusChanged(
    bool focused, {
    ElFocusReason reason = .programmatic,
    Offset? globalPosition,
    Offset? localPosition,
  }) {
    if (_disposed) return;
    if (!focused) _releaseKeys();
    if (globalPosition != null) _position = globalPosition;
    _bubbleUp(
      ElFocusEventDetails(
        globalPosition: _position,
        localPosition: localPosition ?? _focusPosition ?? _local(_position),
        focusReason: reason,
      ),
      focused: focused,
    );
    if (focused) _focusPosition = null;
  }

  /// 转发键盘事件，记录激活键的按下与释放，并按 keyRepeatInterval 限流重复键。
  ElKeyEventDetails? _notifyKeyEvent(KeyEvent event) {
    if (!_live || !_render.attached) return null;
    final key = event.physicalKey;
    final logical = event.logicalKey;
    final wasPressed = isTapPressed;
    final held = _keyboard?.held?[key];
    var matched = held != null;
    _KeyTap? activation;
    if (event is KeyDownEvent) {
      final enter = logical == LogicalKeyboardKey.enter || logical == LogicalKeyboardKey.numpadEnter;
      if (logical == LogicalKeyboardKey.escape) {
        matched = _keyboard?.held?.values.any((tap) => tap.down.logicalKey == LogicalKeyboardKey.space) ?? false;
        _releaseKeys();
      } else if (!matched && (enter || logical == LogicalKeyboardKey.space)) {
        final tap = _KeyTap(event);
        (_ensureKeyboard().held ??= {})[key] = tap;
        if (!wasPressed) onTapChanged?.call(true);
        _startKeyTap(tap);
        if (!identical(_keyboard?.held?[key], tap)) return null;
        if (enter) activation = tap;
      }
    } else if (event is KeyUpEvent && held != null) {
      _keyboard!.held!.remove(key);
      if (wasPressed != isTapPressed) onTapChanged?.call(isTapPressed);
      _endKeyTap(held, event);
    }
    if (!_live || !_render.attached) return null;
    final details = ElKeyEventDetails(event)..setKeyboardTapMatched(matched);
    _bubbleUp(details);
    // 先让按键回调处理 Enter。同步失焦或禁用会清掉本次按压，不能再触发点击。
    if (activation != null &&
        !details.defaultPrevented &&
        identical(_keyboard?.held?[key], activation) &&
        _event?.onTap != null) {
      details.preventDefault();
      // 默认点击在按键回调之后才消费 Enter，限流窗口内的重复键也应沿用这个结果。
      final repeats = _keyboard?.repeats;
      if (repeats?[key] case final previous?) {
        repeats![key] = (previous.$1, true, previous.$3);
      }
      _Route._bubble(
        activation.targets,
        (e) => e.onTap,
        (host) => ElTapEventDetails(
          originalEvent: event,
          globalPosition: _position,
          localPosition: host._local(_position),
          tapCount: 1,
        ),
        prepare: (host) => host._render.attached,
      );
    }
    _pruneKeyboard();
    return details;
  }

  ElTapEventDetails _keyTap(KeyEvent event) =>
      ElTapEventDetails(originalEvent: event, globalPosition: _position, localPosition: _local(_position));

  /// 键盘按压与原始按键分别冒泡。先记录当前节点，回调同步失焦时只取消已到达的部分。
  void _startKeyTap(_KeyTap tap) {
    final details = _keyTap(tap.down);
    for (RenderObject? render = _render; render != null; render = render.parent) {
      if (!identical(_keyboard?.held?[tap.down.physicalKey], tap)) break;
      final target = EventDispatcher._hosts[render];
      if (target == null || !render.attached || !target._live) continue;
      tap.targets.add(target);
      if (target != this) details.localPosition = target._local(details.globalPosition, details);
      target._invoke(target._event?.onTapDown, details);
      if (details.propagationStopped) break;
    }
  }

  /// 沿按下路径逐一收尾。抬起被截断后，其余节点改收不可截断的取消。
  void _endKeyTap(_KeyTap tap, [KeyUpEvent? up]) {
    final details = up == null ? null : _keyTap(up);
    for (final target in tap.targets) {
      if (target != this && (!target._live || !target._render.attached)) continue;
      if (details == null || details.propagationStopped) {
        // 键盘激活没有指针输入；每个参与者仍需独立收尾。
        target._call(target._event?.onTapCancel, null);
        continue;
      }
      if (target != this) details.localPosition = target._local(details.globalPosition, details);
      target._invoke(target._event?.onTapUp, details);
    }
  }

  void _releaseKeys() {
    final state = _keyboard;
    if (state == null) return;
    final held = state.held?.values.toList();
    _keyboard = null;
    _settle();
    state.clock?.stop();
    if (held == null || held.isEmpty) return;
    onTapChanged?.call(isTapPressed);
    for (final tap in held) {
      _endKeyTap(tap);
    }
  }
}

/// 每个物理激活键独立配对，只有主焦点节点持有这份记录和按压样式。
final class _KeyTap {
  _KeyTap(this.down);

  final KeyDownEvent down;
  final targets = <EventDispatcher>[];
}

/// 激活键和重复键分开创建记录，纯指针点击不会分配键盘状态。
final class _KeyboardState {
  _KeyboardState() {
    assert(() {
      BenchmarkProbe.eventKeyboardStateInstantiateCount++;
      return true;
    }());
  }
  Map<PhysicalKeyboardKey, _KeyTap>? held;
  Map<PhysicalKeyboardKey, (Duration, bool, bool)>? repeats;
  Stopwatch? clock;
}
