part of '../position.dart';

/// 命中测试先于按下回调，此时仍能读到惯性被打断前的速度。
extension ScrollHitTest on ScrollHostPosition {
  /// 拖动与分页吸附始终拦截；自由滑行慢下来后，让正文照常参与同一次手势。
  bool get blocksContentHits {
    if (!_dragBlocksHits) return false;
    if (_motion != .fling) return isDirectDrag;
    return snap != null || !_allowsInteraction(velocity, overscroll: outOfRange ? pixels - _bound(pixels) : null);
  }

  /// 越界和拉伸统一按逻辑像素判断。弹簧在最远点也会减速到零，
  /// 只有正在归位且剩余位移不超过 2 像素时，才允许命中行内控件。
  bool _allowsInteraction(double speed, {double? overscroll}) =>
      physics.interactionVelocity > 0 &&
      speed.abs() <= physics.interactionVelocity &&
      (overscroll == null || (overscroll.abs() <= 2 && overscroll * speed < 0));

  /// 与拖动屏障分开：滚轮只在帧尾合并悬停，不能阻止按下、移动或下一次滚轮。
  bool deferWheelHover(RenderBox viewport, Offset point) =>
      _motion == .wheel &&
      SchedulerBinding.instance.schedulerPhase == .postFrameCallbacks &&
      viewport.size.contains(point) &&
      _smooth?._deferHover() == true;
}

/// 一个视口只维护一份指针序列和拖动活动，锁轴、换指及速度由 EventEngin 处理。
@internal
final class ScrollInput {
  /// 交叉轴可以接受滚轮信号；是否接收正文拖动由 axis 决定。
  ScrollInput(this._main, [this._cross]);

  final ScrollHostPosition _main;
  final ScrollHostPosition? _cross;
  // 换窗时必须同时退出未起拖的候选和已起拖的换指链，不能仅忽略旧 Move。
  final _pointers = <int, VoidCallback?>{};
  DragEventDetails? _down;
  bool _includeStart = false;
  bool _cancelled = false;
  double _previousMain = 0, _previousCross = 0;
  Duration _lastMotion = .zero;
  (ScrollHostPosition, int)? _drag, _pan;
  bool dismissKeyboard = false;
  (PointerCancelEvent, Offset)? _interrupted;

  /// 明确主轴与自由平移互斥，不能因为存在副轴就注册另一个单轴手势。
  Event event(
    Set<PointerDeviceKind> devices, {
    required Axis? axis,
    bool keyboard = false,
    HitTestBehavior behavior = .deferToChild,
    DragStartBehavior dragStartBehavior = .start,
    DeviceGestureSettings? gestureSettings,
  }) {
    final horizontal = axis == .horizontal;
    final vertical = axis == .vertical;
    return .new(
      behavior: behavior,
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
      onPointerDown: _begin,
      onPointerUp: _end,
      onPointerCancel: (e) => _up(e.pointer, cancel: e),
      onPointerPanZoomStart: _begin,
      onPointerPanZoomEnd: _end,
      onDragDown: (e) => _holdDrag(e, dragStartBehavior, gestureSettings, free: axis == null),
      onDragStart: axis == null ? _startDrag : null,
      onDragUpdate: axis == null ? _updateDrag : null,
      onDragEnd: axis == null ? _endDrag : null,
      onDragCancel: axis == null ? _cancelDrag : null,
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
      .arrowLeft || .arrowRight when _main.axis == .vertical => _cross ?? _main,
      .arrowUp || .arrowDown when _main.axis == .horizontal => _cross ?? _main,
      _ => _main,
    };
    if (event.defaultPrevented || !p.acceptsInput) return;
    final sign = p.reversed ? -1.0 : 1.0;
    final delta = switch (event.logicalKey) {
      .arrowLeft when p.axis == .horizontal => -50 * sign,
      .arrowRight when p.axis == .horizontal => 50 * sign,
      .arrowUp when p.axis == .vertical => -50 * sign,
      .arrowDown when p.axis == .vertical => 50 * sign,
      .pageUp => -p.viewportDimension * .85 * sign,
      .pageDown => p.viewportDimension * .85 * sign,
      .home => -p.extentBefore,
      .end => p.extentAfter,
      _ => 0.0,
    };
    final target = (p.pixels + delta).clamp(p.minScrollExtent, p.maxScrollExtent);
    if (delta == 0 || target == p.pixels) return;
    event
      ..preventDefault()
      ..stopPropagation();
    p.animateTo(target, duration: const .new(milliseconds: 125), curve: Curves.easeOut);
  }

  void _signal(PointerEventDetails details) {
    final e = details.pointerEvent as PointerSignalEvent;
    final other = _cross;
    if (other == null) {
      _main.handlePointerSignal(e, details);
      return;
    }
    if (e is PointerScrollInertiaCancelEvent) {
      other.cancelPointerScroll();
      _main.cancelPointerScroll();
      details.preventDefault();
      return;
    }
    final cross = details.remainingPrimaryDelta(other.axis).abs() > details.remainingPrimaryDelta(_main.axis).abs();
    if (!(cross ? other : _main).handlePointerSignal(e, details)) {
      (cross ? _main : other).handlePointerSignal(e, details);
    }
  }

  void _begin(PointerEventDetails e) {
    _pointers[e.pointer] = EventInput.pointerRouteRelease(e);
  }

  void _end(PointerEventDetails e) => _up(e.pointer);

  void _up(int pointer, {PointerCancelEvent? cancel}) {
    _pointers.remove(pointer);
    if (cancel != null && (_drag != null || _pan != null)) {
      _interrupted = (cancel, EventEngin.interruptedVelocity(cancel));
      if (_pointers.isEmpty) _cancelled = true;
    }
    if (_down?.pointer == pointer) {
      _down = null;
      if (_main.outOfRange) _main._settle(0);
      if (_cross?.outOfRange ?? false) _cross!._settle(0);
    }
  }

  /// 内层贴边起拖时，指针仍由内层持有，但实际移动的是外层。第二指不能重启这次拖动。
  bool get _dragging => _drag != null || _pan != null || _main.isDirectDrag || _cross?.isDirectDrag == true;

  /// Down 尚未判轴。只有自由拖动可因副轴有行程而推迟子项的按压反馈。
  void _holdDrag(
    DragEventDetails e,
    DragStartBehavior behavior,
    DeviceGestureSettings? settings, {
    required bool free,
  }) {
    if (_dragging) {
      e.eagerGesture();
      return;
    }
    if (_down != null || (!_main.acceptsInput && (!free || _cross?.acceptsInput != true))) return;
    // 只有实际接收这次拖动的视口才让内容预按压。停下惯性并不等于确认点击。
    EventInput.deferChildPress(e);
    final alone = !e.hasGesturePeers;
    if (alone) {
      e.setDragStartDistance(0);
    } else if (_cross != null) {
      e.setDragStartDistance(computeHitSlop(e.pointerEvent.kind, settings));
    }
    _down = e;
    _includeStart = alone || behavior == .down;
    _previousMain = _main.isFlinging ? _main.velocity : 0;
    _previousCross = _cross?.isFlinging == true ? _cross!.velocity : 0;
    _main.stop();
    _cross?.stop();
  }

  void _startDrag(DragEventDetails e) {
    final other = e.dragAxis == null ? _cross : null;
    if (_dragging || (!_main.acceptsInput && other?.acceptsInput != true) || !e.eagerGesture()) return;
    final down = _down;
    _down = null;
    final distance = e.globalPosition - (down?.globalPosition ?? e.globalPosition);
    if (dismissKeyboard) FocusManager.instance.primaryFocus?.unfocus();
    _cancelled = false;
    _lastMotion = e.timeStamp;

    // 各轴独立持有动作代号，程序接管一轴不会误停另一轴。
    (ScrollHostPosition, int)? start(ScrollHostPosition p) {
      if (!p.acceptsInput) return null;
      final delta = p.axis == .horizontal ? distance.dx : distance.dy;
      final target = p._resolve(delta);
      final id = target._startDrag(e);
      if (_includeStart && down?.pointer == e.pointer && delta != 0 && id == target._generation) target._dragBy(delta);
      return (target, id);
    }

    _drag = start(_main);
    if (other != null) _pan = start(other);
  }

  void _updateDrag(DragEventDetails e) {
    void update((ScrollHostPosition, int)? drag) {
      if (drag == null || drag.$2 != drag.$1._generation) return;
      final delta = e.remainingPrimaryDelta(drag.$1.axis);
      if (delta == 0) return;
      _lastMotion = e.timeStamp;
      drag.$1._dragBy(delta);
    }

    update(_drag);
    update(_pan);
  }

  void _endDrag(DragEventDetails e) {
    final continuing = e.timeStamp - _lastMotion <= const Duration(milliseconds: 20);
    _finish(e.velocity.pixelsPerSecond, false, continuing);
  }

  void _cancelDrag(PointerEvent event) {
    final interrupted = _interrupted;
    _finish(interrupted != null && interrupted.$1 == event ? interrupted.$2 : Offset.zero, true);
  }

  void _finish(Offset velocity, bool cancelled, [bool continuing = false]) {
    final main = _drag, cross = _pan;
    _drag = _pan = null;
    _down = null;
    _interrupted = null;
    void release((ScrollHostPosition, int)? drag, ScrollHostPosition? owner, double previous) {
      if (drag == null) return;
      final (target, id) = drag;
      if (!target.alive || id != target._generation) return;
      final speed = target.axis == .horizontal ? velocity.dx : velocity.dy;
      target._release(speed, cancel: cancelled || _cancelled, previous: continuing && target == owner ? previous : 0);
    }

    release(main, _main, _previousMain);
    release(cross, _cross, _previousCross);
  }

  void dispose() {
    _finish(.zero, true);
    for (final release in _pointers.values) {
      release?.call();
    }
    _pointers.clear();
  }
}
