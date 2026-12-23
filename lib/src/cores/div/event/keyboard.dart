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
      KeyRepeatEvent() => _event?.onKeyRepeat,
      KeyUpEvent() => _event?.onKeyUp,
      _ => null,
    };
    if (_event?.onKeyRepeat == null) return _invoke(handler, details);
    final key = details.physicalKey, interval = _keyRepeatInterval;
    if (input is KeyDownEvent && details.logicalKey == LogicalKeyboardKey.escape) {
      _keyboard?.repeats?.clear();
    }
    if (input is KeyUpEvent || handler == null || interval == .zero) {
      _keyboard?.repeats?.remove(key);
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
        target._deliverKey(details);
        if (target != this) target._pruneKeyboard();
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

  /// 仅主焦点节点的策略决定是否建立按压，祖先只参与冒泡。
  bool _acceptsKey(LogicalKeyboardKey key) {
    final mode = _event?.keyboardActivation;
    if (mode == null || mode == .none) return false;
    if (key == LogicalKeyboardKey.space) return mode == .space || mode == .button;
    return (mode == .enter || mode == .button) &&
        (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter);
  }

  /// 先配对按压，再冒泡原始按键，最后才决定是否派发默认点击。
  ElKeyEventDetails? _notifyKeyEvent(KeyEvent event) {
    if (!_live || !_render.attached) return null;
    final key = event.physicalKey;
    var tap = _keyboard?.held?[key];
    var cancelledSpace = false;
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        cancelledSpace = _keyboard?.held?.values.any((tap) => tap.onRelease) ?? false;
        _releaseKeys();
      } else if (tap == null && _acceptsKey(event.logicalKey)) {
        final wasPressed = isTapPressed;
        tap = _KeyTap(event);
        (_ensureKeyboard().held ??= {})[key] = tap;
        if (!wasPressed) onTapChanged?.call(true);
        _startKeyTap(tap);
        if (!identical(_keyboard?.held?[key], tap)) return null;
      }
    }
    final state = _keyboard;
    if (event is KeyUpEvent && tap != null) {
      state!.held!.remove(key);
      if (!isTapPressed) onTapChanged?.call(false);
      _endKeyTap(tap, event);
    }
    if (!_live || !_render.attached) return null;
    final details = ElKeyEventDetails(event);
    _bubbleUp(details);
    if (cancelledSpace) details.preventDefault();
    // 回调内失焦、禁用或换掉激活策略后，旧按压不能再完成点击。
    if (tap != null && identical(state, _keyboard) && _live && _render.attached && _event?.onTap != null) {
      _activateKey(tap, details);
    }
    _pruneKeyboard();
    return details;
  }

  /// Enter 首按激活；空格按下时保留默认动作的否决结果，配对抬起时才激活。
  /// 两者都消费按住期间的重复键，但不会把重复键转换为点击。
  void _activateKey(_KeyTap tap, ElKeyEventDetails details) {
    final event = details.originalEvent;
    if (event is KeyUpEvent && !tap.onRelease) return;
    if (identical(event, tap.down)) tap.prevented = details.defaultPrevented;
    final activate = tap.onRelease ? event is KeyUpEvent : identical(event, tap.down);
    final prevented = tap.prevented || details.defaultPrevented;
    details.preventDefault();
    if (!activate || prevented || !_acceptsKey(tap.down.logicalKey)) return;
    _Route._bubble(
      tap.targets,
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
    var count = tap.targets.length;
    for (var i = 0; i < tap.targets.length; i++) {
      final target = tap.targets[i];
      if (target != this && (!target._live || !target._render.attached)) continue;
      if (details == null || details.propagationStopped) {
        // 键盘激活没有指针输入；每个参与者仍需独立收尾。
        target._call(target._event?.onTapCancel, null);
        continue;
      }
      if (target != this) details.localPosition = target._local(details.globalPosition, details);
      target._invoke(target._event?.onTapUp, details);
      if (details.propagationStopped) count = i + 1;
    }
    // 已收到取消的外层不能再收到空格抬起产生的点击。
    if (count < tap.targets.length) tap.targets.length = count;
  }

  void _releaseKeys() {
    final state = _keyboard;
    if (state == null) return;
    final held = state.held?.values;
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
  bool get onRelease => down.logicalKey == LogicalKeyboardKey.space;
  bool prevented = false;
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
