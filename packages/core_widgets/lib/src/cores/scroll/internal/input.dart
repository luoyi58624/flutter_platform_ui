part of '../scroll.dart';

/// 起手选定接收者后只保留宿主、物理轴与动作代号。换轴或程序接管会使旧票失效。
typedef _Drag = (ScrollState, Axis, int);

/// 一个视口只维护一份指针序列，锁轴、换指及速度由 EventEngin 处理。
extension _Input on ScrollState {
  /// 越界和拉伸统一按逻辑像素判断。弹簧在最远点也会减速到零，
  /// 只有正在归位且剩余位移不超过 2 像素时，才允许命中行内控件。
  bool _allowsInteraction(double speed, {double? overscroll}) =>
      _physics.interactionVelocity > 0 &&
      speed.abs() <= _physics.interactionVelocity &&
      (overscroll == null || (overscroll.abs() <= 2 && overscroll * speed < 0));

  /// 明确主轴与自由平移互斥，不能因为存在副轴就注册另一个单轴手势。
  Event _event(Set<PointerDeviceKind> devices) {
    final keyboard = widget.primary == true;
    final settings = MediaQuery.maybeGestureSettingsOf(context);
    final horizontal = widget.scrollAxis == .horizontal;
    final vertical = widget.scrollAxis == .vertical;
    return .new(
      behavior: widget.hitTestBehavior,
      config: .new(dragDevices: devices),
      onPointerSignal: _signal,
      // 键盘遍历不经过 Scrollable；沿渲染树显露目标，鼠标移入不挪动内容。
      onFocus: (e) {
        if (e.focusReason == .keyboard && !e.defaultPrevented) {
          FocusManager.instance.primaryFocus?.context?.findRenderObject()?.showOnScreen();
        }
      },
      onKeyDown: keyboard ? _key : null,
      onKeyRepeat: keyboard ? _key : null,
      onPointerDown: _track,
      onPointerUp: (e) => _up(e.pointer),
      onPointerCancel: (e) => _up(e.pointer, cancel: e),
      onPointerPanZoomStart: _track,
      onPointerPanZoomEnd: (e) => _up(e.pointer),
      onDragDown: (e) => _holdDrag(e, settings),
      onDragStart: _free ? _startDrag : null,
      onDragUpdate: _free ? _updateDrag : null,
      onDragEnd: _free ? _endDrag : null,
      onDragCancel: _free ? _cancelDrag : null,
      onHorizontalDragStart: horizontal ? _startDrag : null,
      onHorizontalDragUpdate: horizontal ? _updateDrag : null,
      onHorizontalDragEnd: horizontal ? _endDrag : null,
      onHorizontalDragCancel: horizontal ? _cancelDrag : null,
      onVerticalDragStart: vertical ? _startDrag : null,
      onVerticalDragUpdate: vertical ? _updateDrag : null,
      onVerticalDragEnd: vertical ? _endDrag : null,
      onVerticalDragCancel: vertical ? _cancelDrag : null,
    );
  }

  /// 只有显式的主滚动区才消费按键，不抢菜单、表格、编辑器的方向键。
  void _key(KeyEventDetails event) {
    final p = switch (event.logicalKey) {
      .arrowLeft || .arrowRight => _enabled(.horizontal),
      .arrowUp || .arrowDown => _enabled(.vertical),
      _ => _main,
    };
    if (event.defaultPrevented || p == null || !acceptsInput(p.axis)) return;
    final range = p.range!;
    final requested = switch (event.logicalKey) {
      .arrowLeft || .arrowUp => p.pixels - 50 * _sign(p),
      .arrowRight || .arrowDown => p.pixels + 50 * _sign(p),
      .pageUp => p.pixels - range.viewport * .85 * _sign(p),
      .pageDown => p.pixels + range.viewport * .85 * _sign(p),
      .home => range.min,
      .end => range.max,
      _ => null,
    };
    if (requested == null) return;
    final target = _bound(p, requested);
    if (target == p.pixels) return;
    event
      ..preventDefault()
      ..stopPropagation();
    _animate(p, target, const .new(milliseconds: 125), Curves.easeOut);
  }

  void _signal(PointerEventDetails details) {
    final e = details.pointerEvent as PointerSignalEvent;
    final other = _cross;
    if (other == null) {
      _signalOn(axis, e, details);
      return;
    }
    if (e is PointerScrollInertiaCancelEvent) {
      _cancelWheel(other);
      _cancelWheel(_main);
      details.preventDefault();
      return;
    }
    final cross = details.remainingPrimaryDelta(other.axis).abs() > details.remainingPrimaryDelta(axis).abs();
    if (!_signalOn(cross ? other.axis : axis, e, details)) _signalOn(cross ? axis : other.axis, e, details);
  }

  void _track(PointerEventDetails e) {
    _pointers[e.pointer] = EventInput.pointerRouteRelease(e);
  }

  void _up(int pointer, {PointerCancelEvent? cancel}) {
    _pointers.remove(pointer);
    if (cancel != null && (_drag != null || _pan != null)) {
      _interrupted = (cancel, EventEngin.interruptedVelocity(cancel));
      if (_pointers.isEmpty) _cancelled = true;
    }
    if (_down?.pointer == pointer) {
      _down = null;
      if (_outside(_main)) _settle(_main, 0);
      if (_cross case final other? when _outside(other)) _settle(other, 0);
    }
  }

  /// 内层贴边起拖时，指针仍由内层持有，但实际移动的是外层。第二指不能重启这次拖动。
  bool get _dragging => _drag != null || _pan != null || isDirectDrag || _cross?.motion == .drag;

  /// Down 尚未判轴。只有自由拖动可因副轴有行程而推迟子项的按压反馈。
  void _holdDrag(DragEventDetails e, DeviceGestureSettings? settings) {
    if (_dragging) {
      e.eagerGesture();
      return;
    }
    if (_down != null || !acceptsInput(axis) && (!_free || !acceptsInput(_cross!.axis))) return;
    // 只有实际接收这次拖动的视口才让内容预按压。停下惯性并不等于确认点击。
    EventInput.deferChildPress(e);
    final alone = !e.hasGesturePeers;
    if (alone) {
      e.setDragStartDistance(0);
    } else if (_cross != null) {
      e.setDragStartDistance(computeHitSlop(e.pointerEvent.kind, settings));
    }
    _down = e;
    _includeStart = alone || widget.dragStartBehavior == .down;
    _previousMain = isFlinging ? velocity : 0;
    _previousCross = _cross?.motion == .fling ? _cross!.velocity : 0;
    stop();
  }

  void _startDrag(DragEventDetails e) {
    final other = e.dragAxis == null ? _cross : null;
    if (_dragging || !_canDrag(e.pointerEvent.kind)) return;
    if (!acceptsInput(axis) && (other == null || !acceptsInput(other.axis))) return;
    if (!e.eagerGesture()) return;
    final down = _down;
    _down = null;
    final distance = e.globalPosition - (down?.globalPosition ?? e.globalPosition);
    if (widget.keyboardDismissBehavior == .onDrag) FocusManager.instance.primaryFocus?.unfocus();
    _cancelled = false;
    _lastMotion = e.timeStamp;

    // 各轴独立持有动作代号，程序接管一轴不会误停另一轴。
    _Drag? start(Axis a) {
      if (!acceptsInput(a)) return null;
      final delta = a == .horizontal ? distance.dx : distance.dy;
      final target = _resolve(a, delta, (down ?? e).pointerEvent.kind);
      final p = target._data(a);
      p.blocksHits = e.pointerEvent.kind != .trackpad;
      final id = target._begin(p, .drag, onStop: e.lockMouseDrag());
      if (id != p.generation) return null;
      p.chain = target._buildChain(a);
      p.chain?.start(target, a, .touchDrag);
      if (_includeStart && down?.pointer == e.pointer && delta != 0) target._dragBy(p, id, delta);
      return (target, a, id);
    }

    _drag = start(axis);
    if (other != null) _pan = start(other.axis);
  }

  /// 起手贴边时，跳过锁轴、禁用或不接收当前输入设备的祖先。
  ScrollState _resolve(Axis a, double delta, PointerDeviceKind kind) {
    var target = this;
    for (var candidate = this; delta != 0;) {
      final p = target._data(a);
      final range = p.range!;
      final room = delta * target._sign(p) > 0 ? p.pixels - range.min : range.max - p.pixels;
      if (target._outside(p) || room >= 1 / target._ratio) break;
      final next = Scroll.maybeOf(candidate.context, axis: a);
      if (next == null) break;
      candidate = next;
      if ((next.widget.scrollAxis ?? a) == a && next.acceptsInput(a) && next._canDrag(kind)) {
        target = next;
      }
    }
    return target;
  }

  bool _canDrag(PointerDeviceKind kind) => _physics.allowUserScrolling && _behavior.dragDevices.contains(kind);

  /// 持票层和接力层都可能在手势中途改变设备策略。只收回本票，不能打断其他轴或后来的命令。
  bool _validDrag(_Drag drag, PointerDeviceKind? kind) {
    final (target, a, id) = drag;
    final p = target._enabled(a);
    if (p == null || p.generation != id || !target.mounted) return false;
    if (kind == null || _canDrag(kind) && (target == this || target._canDrag(kind))) return true;
    target._releaseDrag(p, 0, true, 0);
    return false;
  }

  void _updateDrag(DragEventDetails e) {
    void update(_Drag? drag) {
      if (drag == null || !_validDrag(drag, e.pointerEvent.kind)) return;
      final (target, a, id) = drag;
      final delta = e.remainingPrimaryDelta(a);
      if (delta == 0) return;
      _lastMotion = e.timeStamp;
      target._dragBy(target._data(a), id, delta);
    }

    update(_drag);
    update(_pan);
  }

  /// 协作方和位移监听都可能同步接管，旧动作不得继续写位置或触发越界。
  void _dragBy(_ScrollData p, int id, double delta) {
    if (id != p.generation) return;
    final rest = _split(p, delta * _sign(p), .touchDrag);
    if (id != p.generation || rest == 0) return;
    final excess = _write(p, p.pixels - _physics.applyDrag(_metrics(p), rest), bounce: _physics.allowOverscroll);
    if (id != p.generation || excess == 0) return;
    if (p.stretch case final effect?) {
      effect.drag(excess, p.range!.viewport);
    } else {
      _overscroll(p, excess);
    }
  }

  void _endDrag(DragEventDetails e) {
    final continuing = e.timeStamp - _lastMotion <= const Duration(milliseconds: 20);
    _finish(e.velocity.pixelsPerSecond, false, e.pointerEvent.kind, continuing);
  }

  void _cancelDrag(PointerEvent event) {
    final interrupted = _interrupted;
    _finish(interrupted != null && interrupted.$1 == event ? interrupted.$2 : .zero, true, event.kind);
  }

  void _finish(Offset velocity, bool cancelled, [PointerDeviceKind? kind, bool continuing = false]) {
    final main = _drag, cross = _pan;
    _drag = _pan = null;
    _down = null;
    _interrupted = null;
    void release(_Drag? drag, double previous) {
      if (drag == null || !_validDrag(drag, kind)) return;
      final (target, a, _) = drag;
      final speed = a == .horizontal ? velocity.dx : velocity.dy;
      target._releaseDrag(target._data(a), speed, cancelled || _cancelled, continuing && target == this ? previous : 0);
    }

    release(main, _previousMain);
    release(cross, _previousCross);
  }

  void _releaseDrag(_ScrollData p, double speed, bool cancel, double previous) {
    final id = p.generation;
    var v = speed * _sign(p);
    if (cancel) {
      final interrupted = p.chain;
      p.chain = null;
      interrupted
        ?..cancel()
        ..end();
    } else {
      if (p != _main || _snap == null) v = -_physics.releaseVelocity(_metrics(p), -v, previous);
      v = p.chain?.preFling(v) ?? v;
    }
    if (id == p.generation) _settle(p, -v);
  }

  /// 移除旧窗口的滚轮接收权和未完成的指针序列。
  void _disposeInput() {
    _releaseWheel(axis);
    if (_cross != null) _releaseWheel(_cross!.axis);
    _finish(.zero, true);
    for (final release in _pointers.values) {
      release?.call();
    }
    _pointers.clear();
  }

  /// 只让当前主轴参与下拉刷新。旧协作链持有节点快照，卸载时必须标记失效。
  void _setRefreshParent(NestedScrollParent? parent) {
    if (identical(_edge?.parent, parent)) return;
    _edge?.detached = true;
    _edge = parent == null ? null : .new(parent: parent);
  }

  NestedScrollChain? _buildChain(Axis a) =>
      NestedScrollChain.fromNode(_nested, axis: a, outermost: a == axis ? _edge : null);

  /// 协作方先消费，正文到边界后再交出剩余量，最后才触发自身的越界效果。
  double _split(_ScrollData p, double delta, ScrollDeltaSource source) {
    final chain = p.chain;
    if (chain == null || delta == 0) return delta;
    var rest = delta - chain.preScroll(delta, source);
    final range = p.range;
    if (range == null || p.chain != chain) return 0;
    final room = math.max(0.0, rest > 0 ? p.pixels - range.min : range.max - p.pixels);
    if (rest.abs() > room) rest -= chain.postScroll(rest - rest.sign * room, source);
    return rest;
  }
}
