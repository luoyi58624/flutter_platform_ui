part of '../engin.dart';

extension _KeyboardEvents on EventEngin {
  _KeyboardState get _keys => _keyboard ??= _KeyboardState(this);
  bool get _keyReady => _live && _render.attached;

  /// 重复限流只为实际订阅的键盘输入建立记录，释放或失焦后回收。
  void _deliverKey(KeyEventDetails details) {
    final event = details.originalEvent, key = details.physicalKey;
    final handler = switch (event) {
      KeyDownEvent() => _event?.onKeyDown,
      KeyRepeatEvent() => _event?.onKeyRepeat,
      KeyUpEvent() => _event?.onKeyUp,
      _ => null,
    };
    if (event is KeyDownEvent && details.logicalKey == LogicalKeyboardKey.escape) _keyboard?.repeats?.clear();
    if (handler == null || event is KeyUpEvent || _event?.onKeyRepeat == null || _keyRepeatInterval == .zero) {
      _keyboard?.repeats?.remove(key);
      return _invoke(handler, details);
    }
    final state = _keys;
    // 采样时钟在测试中随虚拟时间推进。
    final now = (state.clock ??= RendererBinding.instance.samplingClock.stopwatch()..start()).elapsedMicroseconds;
    final repeats = state.repeats ??= {};
    final last = repeats[key];
    if (event is KeyRepeatEvent && last != null && now - last.time < _keyRepeatInterval.inMicroseconds) {
      details._flags |= last.flags;
      return;
    }
    final sample = event is KeyRepeatEvent && last != null ? last : (repeats[key] = _Repeat());
    sample.time = now;
    _invoke(handler, details);
    // 只写本次采样；处理器内同步释放或重按时不会覆盖新记录。
    if (sample.time != now) return;
    sample.flags = details._flags & (EventDetails._stop | EventDetails._prevent);
  }

  /// 原始键与焦点沿当前渲染链冒泡。仅配对按压边派发边记录，失焦只取消已到达的宿主。
  Iterable<EventEngin> _keyPath([_KeyTap? press]) sync* {
    for (RenderObject? node = _render; node != null; node = node.parent) {
      final host = node == _render ? this : EventEngin._hosts[node];
      if (host == null || host != this && !host._keyReady) continue;
      if (press != null && !identical(_keyboard?.held?[press.down.physicalKey], press)) return;
      press?.targets.add(host);
      yield host;
    }
  }

  /// 沿当前渲染祖先链派发焦点变化。
  void _notifyFocusChanged(bool focused, FocusReason reason, Offset? global, Offset? local) {
    if (_disposed) return;
    if (!focused) _releaseKeys();
    if (global != null) _position = global;
    final point = _position;
    var offset = local ?? _focusPosition ?? _local(point, _matrix);
    var prevented = false;
    for (final host in _keyPath()) {
      if (!focused) host._keyboard?.repeats?.clear();
      host._releaseKeys(onlyIfIdle: true);
      final handler = focused ? host._event?.onFocus : host._event?.onBlur;
      if (handler == null && host == this) continue;
      final details = FocusEventDetails(globalPosition: point, localPosition: offset, focusReason: reason);
      if (host != this) offset = details.localPosition = host._local(point, host._matrix, details);
      if (prevented) details.preventDefault();
      host._invoke(handler, details);
      if (details.propagationStopped) break;
      prevented = details.defaultPrevented;
    }
    if (focused) _focusPosition = null;
  }

  /// 仅主焦点节点的策略决定是否建立按压，祖先只参与冒泡。
  bool _acceptsKey(LogicalKeyboardKey key) {
    final mode = _event?.keyboardActivation;
    if (key == LogicalKeyboardKey.space) return mode == .space || mode == .button;
    return (mode == .enter || mode == .button) &&
        (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter);
  }

  /// 先配对按压，再冒泡原始按键，最后才决定是否派发默认点击。
  KeyEventDetails? _notifyKeyEvent(KeyEvent event) {
    if (!_keyReady) return null;
    final key = event.physicalKey;
    var state = _keyboard;
    var tap = state?.held?[key];
    var cancelledSpace = false;
    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
      cancelledSpace = state?.held?.values.any((tap) => tap.onRelease) ?? false;
      _releaseKeys();
    } else if (event is KeyDownEvent && tap == null && _acceptsKey(event.logicalKey)) {
      final wasPressed = pressVisible;
      state = _keys;
      tap = _KeyTap(event);
      (state.held ??= {})[key] = tap;
      if (!wasPressed) onTapChanged?.call(true);
      tap.dispatch(this, event);
      if (!identical(_keyboard?.held?[key], tap)) return null;
    } else if (event is KeyUpEvent && tap != null) {
      state!.held!.remove(key);
      if (!pressVisible) onTapChanged?.call(false);
      tap.dispatch(this, event);
    }
    if (!_keyReady) return null;
    final details = KeyEventDetails(event);
    for (final host in _keyPath()) {
      host._deliverKey(details);
      if (host != this) host._releaseKeys(onlyIfIdle: true);
      if (details.propagationStopped) break;
    }
    if (cancelledSpace) details.preventDefault();
    // 回调内失焦、禁用或换掉激活策略后，旧按压不能再完成点击。
    final active = identical(state, _keyboard) && _keyReady && _event?.onTap != null;
    if (active && tap != null && (event is! KeyUpEvent || tap.onRelease)) {
      // Enter 首按、空格抬起；重复键只消费，空格按下时的否决须保留至抬起。
      final first = identical(event, tap.down);
      if (first) tap.prevented = details.defaultPrevented;
      final activate = (tap.onRelease ? event is KeyUpEvent : first) && !tap.prevented && !details.defaultPrevented;
      details.preventDefault();
      if (activate && _acceptsKey(tap.down.logicalKey)) tap.dispatch(this, event, click: true);
    }
    _releaseKeys(onlyIfIdle: true);
    return details;
  }

  /// 先解绑再取消，避免回调同步失焦时重复收尾。
  void _releaseKeys({bool onlyIfIdle = false}) {
    final state = _keyboard;
    if (state == null) return;
    final held = state.held;
    if (onlyIfIdle && (held?.isNotEmpty == true || state.repeats?.isNotEmpty == true)) return;
    _keyboard = null;
    _settle();
    state.clock?.stop();
    if (held == null || held.isEmpty) return;
    onTapChanged?.call(pressVisible);
    for (final tap in held.values) {
      tap.cancel(this);
    }
  }
}

/// 每个物理激活键独立配对，只有主焦点节点持有这份记录和按压样式。
final class _KeyTap(final KeyDownEvent down) {
  final targets = <EventEngin>[];
  bool get onRelease => down.logicalKey == LogicalKeyboardKey.space;
  bool prevented = false;

  void dispatch(EventEngin owner, KeyEvent event, {bool click = false}) {
    final pressing = !click && event is KeyDownEvent;
    final point = owner._position;
    final stop = _Route._bubble<TapEventDetails>(
      pressing ? owner._keyPath(this) : targets,
      (e) => click ? e.onTap : (pressing ? e.onTapDown : e.onTapUp),
      (host) => TapEventDetails(
        originalEvent: event,
        globalPosition: point,
        localPosition: host._local(point, host._matrix),
        tapCount: click ? 1 : 0,
      ),
      prepare: (host) => (!click || !prevented) && host._render.attached,
    );
    if (event is KeyUpEvent && !click && stop >= 0) cancel(owner, stop + 1);
  }

  /// 抬起若被截断，外层只收取消，不再参与空格点击。
  void cancel(EventEngin owner, [int from = 0]) {
    for (var i = from; i < targets.length; i++) {
      final host = targets[i];
      if (host == owner || host._keyReady) host._invoke(host._event?.onTapCancel, null);
    }
    // Enter 的点击回调可能同步失焦。整条按压已解绑，只需阻止后续点击，
    // 不能截短正在冒泡的列表。只有 TapUp 返回后才截去被取消的祖先。
    if (from == 0) {
      prevented = true;
    } else {
      targets.length = from;
    }
  }
}

/// 激活键和重复键分开创建记录，纯指针点击不会分配键盘状态。
final class _KeyboardState {
  _KeyboardState(EventEngin host) {
    EventEngin._retaining.add(host);
    assert(++BenchmarkProbe.eventKeyboardStateInstantiateCount > 0);
  }
  Map<PhysicalKeyboardKey, _KeyTap>? held;
  Map<PhysicalKeyboardKey, _Repeat>? repeats;
  Stopwatch? clock;
}

/// 限流窗口内只重放控制位，不持有详情或原始事件。
final class _Repeat {
  int time = 0;
  int flags = 0;
}
