part of '../position.dart';

/// 自定义双轴视口的根渲染对象可实现此协议，标出随各轴移动的区域。
///
/// 平滑滚轮只在移动区延迟悬停，固定表头、列等仍正常跟踪鼠标。
/// 未实现此协议的视口默认整个区域都会移动。
abstract interface class WheelHoverRegion implements RenderBox {
  /// 本地坐标 [position] 所在的内容是否会随 [axis] 滚动。
  bool movesWithAxis(Axis axis, Offset position);
}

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
  bool deferWheelHover(WheelHoverRegion viewport, Offset point) =>
      _motion == .wheel &&
      SchedulerBinding.instance.schedulerPhase == .postFrameCallbacks &&
      viewport.size.contains(point) &&
      viewport.movesWithAxis(axis, point) &&
      _smooth?._deferHover() == true;
}

/// 一个视口只维护一份指针序列和拖动活动，锁轴、换指及速度由 EventEngin 处理。
final class _ScrollInput {
  /// 单轴用主控制器；双轴主控制器固定为纵向，另传入横向控制器。
  _ScrollInput(this._main, [this._horizontal]);

  final ScrollHostPosition _main;
  final ScrollHostPosition? _horizontal;
  final _pointers = <int>{};
  DragEventDetails? _down;
  bool _includeStart = false;
  bool _cancelled = false;
  double _previousMain = 0, _previousCross = 0;
  Duration _lastMotion = .zero;
  ScrollHostPosition? _drag;
  int _id = 0;
  bool dismissKeyboard = false;
  late Axis _axis;
  (PointerCancelEvent, Offset)? _interrupted;

  /// 一次声明实际支持的方向，不注册自由拖动，也不单独处理第二根指针。
  Event event(
    Set<PointerDeviceKind> devices, {
    Axis axis = .vertical,
    bool keyboard = false,
    HitTestBehavior behavior = .deferToChild,
    DragStartBehavior dragStartBehavior = .start,
    DeviceGestureSettings? gestureSettings,
  }) {
    final horizontal = _horizontal != null || axis == .horizontal;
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
      onDragDown: (e) => _holdDrag(e, dragStartBehavior, gestureSettings),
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
    final p = _main;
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
    final other = _horizontal;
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
    final cross = details.remainingDelta.dx.abs() > details.remainingDelta.dy.abs();
    if (!(cross ? other : _main).handlePointerSignal(e, details)) {
      (cross ? _main : other).handlePointerSignal(e, details);
    }
  }

  void _begin(PointerEventDetails e) {
    _pointers.add(e.pointer);
  }

  void _end(PointerEventDetails e) => _up(e.pointer);

  void _up(int pointer, {PointerCancelEvent? cancel}) {
    _pointers.remove(pointer);
    if (cancel != null && _drag != null) {
      _interrupted = (cancel, EventEngin.interruptedVelocity(cancel));
      if (_pointers.isEmpty) _cancelled = true;
    }
    if (_down?.pointer == pointer) {
      _down = null;
      if (_main.outOfRange) _main._settle(0);
      if (_horizontal?.outOfRange ?? false) _horizontal!._settle(0);
    }
  }

  /// 内层贴边起拖时，指针仍由内层持有，但实际移动的是外层。第二指不能重启这次拖动。
  bool get _dragging => _drag != null || _main.isDirectDrag || _horizontal?.isDirectDrag == true;

  void _holdDrag(DragEventDetails e, DragStartBehavior behavior, DeviceGestureSettings? settings) {
    if (_dragging) {
      e.eagerGesture();
      return;
    }
    if (_down != null || (!_main.acceptsInput && !(_horizontal?.acceptsInput ?? false))) return;
    // 只有实际接收这次拖动的视口才让内容预按压。停下惯性并不等于确认点击。
    EventInput.deferChildPress(e);
    final alone = !e.hasGesturePeers;
    if (alone) {
      e.setDragStartDistance(0);
    } else if (_horizontal != null) {
      e.setDragStartDistance(computeHitSlop(e.pointerEvent.kind, settings));
    }
    _down = e;
    _includeStart = alone || behavior == .down;
    _previousMain = _main.motion == .fling ? _main.velocity : 0;
    _previousCross = _horizontal?.motion == .fling ? _horizontal!.velocity : 0;
    _main.stop();
    _horizontal?.stop();
  }

  void _startDrag(DragEventDetails e) {
    final p = _horizontal != null && e.dragAxis == .horizontal ? _horizontal : _main;
    if (_dragging || !p.acceptsInput || !e.eagerGesture()) return;
    final down = _down;
    _down = null;
    _axis = e.dragAxis!;
    final distance = e.globalPosition - (down?.globalPosition ?? e.globalPosition);
    final delta = _axis == .horizontal ? distance.dx : distance.dy;
    final target = p._resolve(delta);
    if (dismissKeyboard) FocusManager.instance.primaryFocus?.unfocus();
    _drag = target;
    _cancelled = false;
    _lastMotion = e.timeStamp;
    _id = target._startDrag(e);
    if (_includeStart && down?.pointer == e.pointer && delta != 0 && _id == target._generation) target._dragBy(delta);
  }

  void _updateDrag(DragEventDetails e) {
    final target = _drag;
    if (target == null || _id != target._generation) return;
    final delta = e.remainingPrimaryDelta(_axis);
    if (delta != 0) _lastMotion = e.timeStamp;
    target._dragBy(delta);
  }

  void _endDrag(DragEventDetails e) {
    // 只续接本轴刚才被按停的惯性；停顿、换层或取消后不带入旧速度。
    final continuing = e.timeStamp - _lastMotion <= const Duration(milliseconds: 20);
    final previous = _drag == _main ? _previousMain : (_drag == _horizontal ? _previousCross : 0.0);
    _finish(e.primaryVelocity ?? 0, false, continuing ? previous : 0);
  }

  void _cancelDrag(PointerEvent event) {
    final interrupted = _interrupted;
    final v = interrupted != null && interrupted.$1 == event ? interrupted.$2 : Offset.zero;
    _finish(_drag != null && _axis == .horizontal ? v.dx : v.dy, true);
  }

  void _finish(double speed, bool cancelled, [double previous = 0]) {
    final target = _drag;
    _drag = null;
    _down = null;
    _interrupted = null;
    if (target != null && target.alive && _id == target._generation) {
      target._release(speed, cancel: cancelled || _cancelled, previous: previous);
    }
  }

  void dispose() {
    _finish(0, true);
    _pointers.clear();
  }
}
