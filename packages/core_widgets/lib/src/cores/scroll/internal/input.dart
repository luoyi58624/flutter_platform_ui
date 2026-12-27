import 'package:flutter/gestures.dart';

import '../../../../flutter_widgets.dart';
import '../../../events/event.dart' show Event, EventConfig;
import '../../div/event/engin.dart' show DragEventDetails, EventEngin, PointerEventDetails;
import '../position.dart' show ScrollHostController;

/// 一个视口只维护一份指针序列和拖动活动，锁轴、换指及速度由 EventEngin 处理。
final class ScrollHostInput {
  /// 单轴用主控制器；双轴主控制器固定为纵向，另传入横向控制器。
  ScrollHostInput(this._main, [this._horizontal]);

  final ScrollHostController _main;
  final ScrollHostController? _horizontal;
  final _pointers = <int>{};
  ScrollHoldController? _hold, _horizontalHold;
  DragEventDetails? _down;
  bool _includeStart = false;
  Drag? _drag;
  late Axis _axis;
  (PointerCancelEvent, Offset)? _interrupted;

  /// 一次声明实际支持的方向，不注册自由拖动，也不单独处理第二根指针。
  Event event(
    Set<PointerDeviceKind> devices, {
    Axis axis = .vertical,
    HitTestBehavior behavior = .deferToChild,
    DragStartBehavior dragStartBehavior = .start,
    DeviceGestureSettings? gestureSettings,
  }) {
    final horizontal = _horizontal != null || axis == Axis.horizontal;
    final vertical = axis == Axis.vertical;
    return Event(
      behavior: behavior,
      config: EventConfig(dragDevices: devices),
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

  void _begin(PointerEventDetails e) {
    if (_pointers.isEmpty) {
      _main.updatePointerOrigin(e.globalPosition);
      _horizontal?.updatePointerOrigin(e.globalPosition);
    }
    _pointers.add(e.pointer);
  }

  void _end(PointerEventDetails e) => _up(e.pointer);

  /// 最后一指被取消时才阻止刷新器按松手结算。换指后旧指的取消不能代替新指松手。
  void _up(int pointer, {PointerCancelEvent? cancel}) {
    _pointers.remove(pointer);
    if (_pointers.isEmpty) {
      _main.updatePointerOrigin(null, cancelled: cancel != null);
      _horizontal?.updatePointerOrigin(null, cancelled: cancel != null);
    }
    if (cancel != null && _drag != null) _interrupted = (cancel, EventEngin.interruptedVelocity(cancel));
    if (_down?.pointer == pointer) _releaseHolds();
  }

  ScrollPosition? _draggable(ScrollHostController? host) {
    if (host == null || !host.hasClients) return null;
    final position = host.position;
    return position.hasContentDimensions && position.physics.shouldAcceptUserOffset(position) ? position : null;
  }

  /// 按下暂停可滚轴的惯性。已经起拖时只认领新指，沿用原活动及锁定轴。
  void _holdDrag(DragEventDetails e, DragStartBehavior behavior, DeviceGestureSettings? settings) {
    if (_drag != null) {
      e.eagerGesture();
      return;
    }
    if (_hold != null || _horizontalHold != null) return;
    final main = _draggable(_main), horizontal = _draggable(_horizontal);
    if (main == null && horizontal == null) return;
    final alone = !e.hasGesturePeers;
    if (alone) {
      e.setDragStartDistance(0);
    } else if (_horizontal != null) {
      // 双轴仍是互斥的单轴拖动，横向不能等到自由拖拽的较大阈值。
      e.setDragStartDistance(computeHitSlop(e.pointerEvent.kind, settings));
    }
    _includeStart = alone || behavior == .down;
    _down = e;
    _hold = main?.hold(() => _hold = null);
    _horizontalHold = horizontal?.hold(() => _horizontalHold = null);
  }

  void _releaseHolds() {
    _down = null;
    _hold?.cancel();
    _horizontalHold?.cancel();
  }

  /// 认领成功才开始滚动。目标位置在 drag 内自行结束 hold，另一轴立即释放。
  void _startDrag(DragEventDetails e) {
    final cross = _horizontal != null && e.dragAxis == .horizontal;
    final position = _draggable(cross ? _horizontal : _main);
    if (position == null) return _releaseHolds();
    if (!e.eagerGesture()) return;
    final held = cross ? _horizontalHold : _hold;
    final start = _includeStart && held != null && _down?.pointer == e.pointer ? _down! : e;
    _down = null;
    (cross ? _hold : _horizontalHold)?.cancel();
    _axis = e.dragAxis!;
    _drag = position.drag(
      DragStartDetails(
        sourceTimeStamp: start.timeStamp,
        globalPosition: start.globalPosition,
        localPosition: start.localPosition,
        kind: start.pointerEvent.kind,
      ),
      () {
        _drag = null;
        _interrupted = null;
      },
    );
    // 位移由实际活动处理一次，反向滚动也只在活动内部翻转。
    if (start != e) {
      final moved = e.globalPosition - start.globalPosition;
      _move(e, e.dragAxis == .horizontal ? moved.dx : moved.dy);
    }
  }

  void _updateDrag(DragEventDetails e) => _move(e, e.remainingPrimaryDelta(e.dragAxis!));

  void _move(DragEventDetails e, double delta) {
    if (delta == 0) return;
    _drag?.update(
      DragUpdateDetails(
        sourceTimeStamp: e.timeStamp,
        delta: e.dragAxis == .horizontal ? Offset(delta, 0) : Offset(0, delta),
        primaryDelta: delta,
        globalPosition: e.globalPosition,
        localPosition: e.localPosition,
        kind: e.pointerEvent.kind,
      ),
    );
  }

  void _endDrag(DragEventDetails e) => _drag?.end(
    DragEndDetails(
      velocity: e.velocity,
      primaryVelocity: e.primaryVelocity,
      globalPosition: e.globalPosition,
      localPosition: e.localPosition,
    ),
  );

  /// 真实取消保留正文惯性，但不能向协作方分发松手速度；失权与卸载不启动惯性。
  void _cancelDrag(PointerEvent event) {
    final interrupted = _interrupted;
    if (interrupted != null && identical(interrupted.$1, event)) {
      final horizontal = _axis == Axis.horizontal;
      final speed = horizontal ? interrupted.$2.dx : interrupted.$2.dy;
      if (speed != 0) {
        _drag?.end(
          DragEndDetails(
            velocity: Velocity(pixelsPerSecond: horizontal ? Offset(speed, 0) : Offset(0, speed)),
            primaryVelocity: speed,
            globalPosition: event.position,
          ),
        );
        return;
      }
    }
    _drag?.cancel();
  }

  /// 离树时释放尚未起拖的暂停活动和未结束的拖动。
  void dispose() {
    _releaseHolds();
    _drag?.cancel();
  }
}
