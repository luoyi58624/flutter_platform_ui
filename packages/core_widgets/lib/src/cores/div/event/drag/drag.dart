part of '../engin.dart';

extension _DragEvents on EventEngin {
  void _startDrag(_Drag drag, PointerEvent input, [Offset? visible]) {
    final route = drag.route;
    final moved = visible ?? route.moved;
    drag.queued = false;
    drag.changed = drag.waitingAt = null;
    drag.direction = (drag.axis ?? _Drag.intent(moved)) == .horizontal
        ? (moved.dx < 0 ? AxisDirection.left : AxisDirection.right)
        : (moved.dy < 0 ? AxisDirection.up : AxisDirection.down);
    _drag = drag;
    // 自由拖动、轴向拖动及只监听 Update 的控件均经过这里。候选按下不锁。
    if (input.kind == .mouse) route.lockMouseDrag(this);
    final handler = switch (drag.axis) {
      null => _event?.onDragStart,
      .horizontal => _event?.onHorizontalDragStart,
      .vertical => _event?.onVerticalDragStart,
    };
    if (handler == null) return;
    final details = _dragDetails(route, input, drag);
    // 回调可能同步移除自身，以原命中顺序界定要截断的祖先。
    final hosts = route.hosts;
    _invoke(handler, details);
    if (details.propagationStopped && hosts.last != this) {
      route._drags?.stopStart(hosts.skip(hosts.indexOf(this) + 1));
    }
  }

  /// 跨宿主只传本笔已耗量，null 表示截断更新。锁轴不能吞掉另一轴，轻扫不能扣除反向位移。
  Offset? _updateDrag(PointerEvent input, Offset delta, Offset used) {
    final drag = _drag!;
    final own = drag.project(delta);
    drag.offset += own;
    final handler = switch (drag.axis) {
      null => _event?.onDragUpdate,
      .horizontal => _event?.onHorizontalDragUpdate,
      .vertical => _event?.onVerticalDragUpdate,
    };
    if (handler == null) return used;
    final available = input is PointerUpEvent ? _Drag.rest(own, drag.consumed) : own;
    final remaining = _Drag.rest(available, used);
    final details = _dragDetails(drag.route, input, drag, delta: own, remaining: remaining);
    _invoke(handler, details);
    if (remaining != details.remainingDelta) {
      final taken = details.remainingDelta == Offset.zero ? remaining : remaining - details.remainingDelta;
      used = used == Offset.zero ? taken : used + taken;
    }
    if (!details.propagationStopped) return used;
    // 更新在这里截断，后面的候选将整笔跳过；前面仍在等待的候选只扣实际消费。
    drag.route._drags?.charge(input, used);
    return null;
  }

  /// 速度为空时取消拖拽。只有 DragEnd 能截断传播，已开始的外层拖拽仍要收到 DragCancel。
  bool _endDrag(PointerEvent input, Offset? velocity, {bool notify = true}) {
    final drag = _drag;
    if (drag == null) return false;
    _drag = null;
    drag.route._drags!._remove(this);
    DragPointerLock.release(_render, route: drag.route);
    if (!notify) return false;
    if (velocity == null) {
      _invoke(switch (drag.axis) {
        null => _event?.onDragCancel,
        .horizontal => _event?.onHorizontalDragCancel,
        .vertical => _event?.onVerticalDragCancel,
      }, input);
      return false;
    }
    final handler = switch (drag.axis) {
      null => _event?.onDragEnd,
      .horizontal => _event?.onHorizontalDragEnd,
      .vertical => _event?.onVerticalDragEnd,
    };
    if (handler == null) return false;
    final details = _dragDetails(drag.route, input, drag, velocity: velocity);
    _invoke(handler, details);
    return details.propagationStopped;
  }

  /// Down 尚未确定轴向，即使同一宿主已有另一指驱动的拖拽也不继承其状态。
  DragEventDetails _dragDetails(
    _Route route,
    PointerEvent input,
    _Drag? drag, {
    Offset delta = Offset.zero,
    Offset? remaining,
    Offset velocity = Offset.zero,
  }) {
    final matrix = route._matrixOf(this);
    final position = drag == null ? input.position : route.position;
    final axis = drag?.axis;
    final localDelta = _localDelta(position, delta, matrix);
    final v = drag?.project(velocity) ?? Offset.zero;
    return DragEventDetails(
      originalEvent: input,
      globalPosition: position,
      localPosition: _local(position, matrix),
      delta: delta,
      localDelta: localDelta,
      remainingDelta: remaining,
      remainingLocalDelta: remaining == null || remaining == delta
          ? localDelta
          : _localDelta(position, remaining, matrix),
      dragOffset: drag?.offset ?? Offset.zero,
      dragAxis: axis,
      dragDirection: drag?.direction,
      velocity: v == Offset.zero ? Velocity.zero : Velocity(pixelsPerSecond: v),
      primaryVelocity: axis == null ? null : (axis == Axis.horizontal ? v.dx : v.dy),
      buttons: input.buttons,
      pointerCount: _activeCount(input),
    ).._matrix = matrix;
  }
}

/// 一条路线上的拖拽：按下协商、起拖判定、轴向锁定与驱动指针交接。
final class _RouteDrags {
  _RouteDrags(this.route) : assert(++BenchmarkProbe.eventRouteDragsInstantiateCount > 0);

  final _Route route;

  bool _moving = false, _draining = false;
  List<(PointerEvent, Iterable<HitTestEntry>?, List<_Observation>)>? _pendingInputs;

  /// 同一批回放中还可能注入新输入，追加到末尾，不递归进入移动回调。
  void _flushInputs() {
    if (_draining) return;
    _draining = true;
    final queue = _pendingInputs!;
    try {
      for (var i = 0; i < queue.length; i++) {
        final (event, path, observers) = queue[i];
        EventInput._dispatch(event, path, observers);
      }
    } finally {
      _draining = false;
      _pendingInputs = null;
    }
  }

  // 路线只保留一份资格表，顺序始终取自 route.hosts。null 是永久截断，不能换形复活。
  // 同一份拖拽状态随驱动指交接，旧路线仍指向它，因而不需要另一份待命名单。
  final _slots = <EventEngin, _Drag?>{};
  Axis? lockedAxis;

  // 一次抬起可能先结束实际拖拽，再为其余候选补发轻扫，两段共用 DragEnd 的传播范围。
  bool _endStopped = false;

  /// 起拖、接棒、结束共用同一处计数，避免速度采样逐帧重扫整条命中链。
  int _tracking = 0;
  bool get tracking => _tracking != 0;

  /// 宿主的进行中拖拽是否由本路线的指针驱动。
  bool drives(EventEngin host) => host._drag?.route == route;

  /// 宿主是本路线的候选或正由本路线驱动。
  bool engages(EventEngin host) => _slots[host]?.route == route;

  void admit(EventEngin host) {
    _slots[host] = _Drag(route);
    _tracking++;
  }

  void _remove(EventEngin host) {
    if (_slots[host] != null && _slots.remove(host)?.route == route) _tracking--;
  }

  /// 仅声明 DragDown 时也能协商按下，不创建拖动状态或速度采样。
  static void beginDown(_Route route, List<EventEngin> live) {
    final stop = _Route._bubble<DragEventDetails>(
      live,
      (e) => e.onDragDown,
      (host) => host._dragDetails(route, route.down, null),
      prepare: (host) => host._belongs(route) && host._canTransform(route.down),
      dispatch: (host, details) {
        host._invoke(host._event?.onDragDown, details);
        route._drags?._slots[host]?.distance = details._dragStartDistance;
      },
    );
    // 依据回调前的稳定命中次序裁剪；回调可能已经同步移除了自身。
    if (stop >= 0) route._drags?._blockAncestors(live.skip(stop + 1));
  }

  void begin() {
    if (_Route.count < 2) return;
    for (final host in route.hosts.reversed) {
      if (host._drag == null || host._shape.scale || _slots[host] == null || !route._allowsRaw(host)) continue;
      _adopt(host);
    }
  }

  bool _accepts(Axis? axis) => lockedAxis == null || axis == null || lockedAxis == axis;

  /// 只切坐标与速度基线；保留原轴、累计偏移与唯一的 Start。
  void _adopt(EventEngin host) {
    final drag = host._drag!;
    if (!_accepts(drag.axis)) return;
    lockedAxis ??= drag.axis;
    final old = drag.route;
    if (!engages(host)) _tracking++;
    if (old._drags!.engages(host)) old._drags!._tracking--;
    _slots[host] = drag;
    drag.route = route;
    if (old._ended) route._resetVelocity();
  }

  /// 回调重接期间暂缓的起拖在下一次移动时补发。
  void defer(EventEngin host, PointerEvent input) => _pending(host)?.changed = input;

  void startDeferred(EventEngin host, PointerEvent event) {
    final drag = _slots[host];
    if (drag != null && drag.queued && drag.route == route) host._startDrag(drag, event);
  }

  _Drag? _pending(EventEngin host) {
    final drag = _slots[host];
    return drag != null && drag.direction == null && !drag.queued ? drag : null;
  }

  void skipMove(EventEngin host, Offset delta) {
    if (_pending(host) case final drag?) drag.skipped += delta;
  }

  // 双轴监听的横向起拖使用更长的 pan slop；轴向锁定后，同轴其余候选随即开始。
  bool _ready(EventEngin host, _Drag drag, Axis intent, double distance, double slop) {
    if (lockedAxis != null && !host._shape.pan) return true;
    final pan = host._shape.pan || intent == .horizontal && host._shape.acceptsDrag(.vertical);
    return distance >
        (host._dragStartDistance ?? drag.distance ?? (pan ? computePanSlop(route.down.kind, null) : slop));
  }

  _Drag? _candidate(EventEngin host) {
    assert(++BenchmarkProbe.eventDragVisitCount > 0);
    if (host._drag != null) return null;
    final drag = _pending(host);
    return drag != null && !host.scaling && route._allowsRaw(host) && host._live ? drag : null;
  }

  /// 一笔移动最多结算一次。先到达的候选也不能在 Up 补发时重复消费后到达宿主已用的位移。
  void charge(PointerEvent event, Offset used) {
    // 消费方可能在回调内退出，此时表里只剩一个待命者也要扣账。
    if (used == Offset.zero) return;
    for (final drag in _slots.values) {
      assert(++BenchmarkProbe.eventDragVisitCount > 0);
      if (drag != null && identical(drag.waitingAt, event)) drag.consumed += used;
    }
  }

  /// 外层先达到阈值时，先让兼容的内层响应，内层停止传播后外层不能抢先起拖。
  /// 返回本笔已查到的最近就绪祖先；走到末尾表示其余候选都还在等待。
  int tryStart(
    List<EventEngin> path,
    int index,
    int next,
    _Drag drag,
    PointerEvent event,
    double distance,
    double slop,
  ) {
    final host = path[index];
    final intent = lockedAxis ?? _Drag.intent(route.moved);
    if (!host._shape.acceptsDrag(intent)) return next;
    if (!_ready(host, drag, intent, distance, slop)) {
      if (next <= index) {
        for (next = index + 1; next < path.length; next++) {
          final outer = path[next];
          final candidate = _candidate(outer);
          if (candidate == null || !outer._shape.acceptsDrag(intent)) continue;
          if (_ready(outer, candidate, intent, distance, slop)) break;
        }
      }
      if (next == path.length) return next;
      // 最近就绪者的默认容差不能缩短内层的显式距离，也不能越过它再借更远的阈值。
      if ((host._dragStartDistance ?? drag.distance) != null &&
          (path[next]._dragStartDistance ?? _slots[path[next]]?.distance) == null) {
        return next;
      }
    }
    if (!host._shape.pan) drag.axis = lockedAxis ??= intent;
    route._taps?.stopLongPress();
    if (identical(drag.changed, event.original ?? event)) {
      drag.queued = true;
      route._taps?.suppress(host);
      if (host._pressed == route.pointer) host._release();
    } else {
      host._startDrag(drag, event);
    }
    return -1;
  }

  /// 只交给仍然合格的同宿主触点；已被截断、取消或失权的路线不能接手。
  void handoff() {
    if (!tracking || _Route.count < 2) return;
    for (final host in route.hosts) {
      if (!drives(host) || host._shape.scale || !host._live) continue;
      _RouteDrags? next;
      for (final other in _Route.active) {
        final drag = other._drags?._slots[host];
        if (drag == null || drag.queued || other._ended || other._closed || !other._allowsRaw(host)) continue;
        if (other.down.viewId == route.down.viewId &&
            other._drags!._accepts(host._drag!.axis) &&
            host._canTransform(other.down)) {
          next = other._drags;
        }
      }
      next?._adopt(host);
    }
  }

  /// 松手时结束仍由本路线驱动的拖拽。
  void finish(PointerEvent event, Offset? velocity) {
    // 终态不再接棒，退出时路径本身写时复制；只有中途取消才需冻结多个驱动。
    final path = route.hosts;
    final hosts = route._ended || path.length < 2 ? path : path.where(drives).toList(growable: false);
    // 只补最后一次物理 Move 到 Up 的差；轻扫由 fling 单独结算。
    final tail = velocity != null && event is PointerUpEvent && event.position != route._lastPosition
        ? event.position - route._lastPosition
        : Offset.zero;
    for (final host in hosts) {
      if (!drives(host)) continue;
      final drag = host._drag!;
      if (tail != Offset.zero) drag.offset += drag.project(tail);
      _finishDriven(host, velocity == null ? route.last : event, velocity);
    }
  }

  void _finishDriven(EventEngin host, PointerEvent event, Offset? velocity) {
    if (host._endDrag(event, _endStopped ? null : velocity)) _endStopped = true;
  }

  /// 未越过起拖距离就快速抬手时，移动超过点击取消距离一半的候选按速度补发一次完整拖拽。
  bool fling(PointerEvent event, Offset velocity) {
    if (velocity == Offset.zero || !tracking) return false;
    final moved = route.moved;
    var flung = false;
    Offset? used = Offset.zero;
    for (final host in route.hosts) {
      final drag = _candidate(host);
      if (drag == null) continue;
      final offset = drag.skipped == Offset.zero ? moved : moved - drag.skipped;
      // 不能因抬手时总位移转向而补发另一轴；自由拖拽仍使用完整位移。
      final axis = lockedAxis ?? _Drag.intent(offset);
      if (!host._shape.acceptsDrag(axis) || offset.distance <= (host._tapCancelDistance ?? 10) / 2) continue;
      if (!flung) route._taps?.cancelAll();
      flung = true;
      if (_slots[host] != drag) continue;
      if (!host._shape.pan) drag.axis = lockedAxis ??= axis;
      host._startDrag(drag, event, offset);
      if (!drives(host)) continue;
      if (used != null) used = host._updateDrag(event, offset, used);
      if (drives(host)) _finishDriven(host, event, velocity);
    }
    return flung;
  }

  // Down 或 Start 截断后，外层不能通过重接回调或指针交接重新参加本轮拖拽。
  void _blockAncestors(Iterable<EventEngin> outside) {
    for (final host in outside) {
      _remove(host);
      _slots[host] = null;
    }
  }

  /// 起拖回调停止传播时，外层候选退出，外层进行中的拖拽取消。
  void stopStart(Iterable<EventEngin> outside) {
    _blockAncestors(outside);
    for (final host in outside) {
      cancelDriven(host);
    }
  }

  /// 宿主退出起拖候选，进行中的拖拽不受影响。
  void exclude(Iterable<EventEngin> hosts) {
    for (final host in hosts) {
      if (_slots[host]?.direction == null) _remove(host);
    }
  }

  /// 取消本路线的全部候选与进行中的拖拽。
  void cancel() {
    _slots.removeWhere((_, drag) => drag != null);
    _tracking = 0;
    finish(route.last, null);
  }

  /// 已开始的拖拽都要收到取消，只有重入销毁时才静默清理。
  void cancelDriven(EventEngin host, {bool notify = true}) {
    if (drives(host)) host._endDrag(route.last, null, notify: notify);
  }

  /// 宿主不再参与本路线的拖拽；[notify] 为 false 时静默丢弃进行中的拖拽。
  void drop(EventEngin host, {required bool notify}) {
    _remove(host);
    cancelDriven(host, notify: notify);
  }

  /// 宿主换了回调结构：按新声明加入或退出候选。
  void reseed(EventEngin host, bool wanted) {
    if (host._drag != null || _slots.containsKey(host) && _slots[host] == null) return;
    if (!wanted) return _remove(host);
    // 换监听不丢掉待命期间的截断和消费记录；已排队的旧起拖不能复活。
    final drag = _slots[host];
    // 原指针交棒后仍指向共享拖拽。换形后必须重新登记本路线，不能覆写别的路线。
    if (drag == null || drag.route != route) return admit(host);
    drag.queued = false;
    drag.changed = null;
    drag.axis = null;
  }
}

/// 一次拖拽的状态，axis 为 null 表示自由拖拽。
final class _Drag {
  _Drag(this.route);
  _Route route;
  Axis? axis;
  AxisDirection? direction;
  Offset offset = Offset.zero;
  // skipped 不计入可见位移；consumed 仍对外可见，只扣掉可消费余额。
  Offset skipped = Offset.zero, consumed = Offset.zero;
  PointerEvent? waitingAt;
  double? distance;
  bool queued = false;
  PointerEvent? changed;

  /// 只抵扣同向、同轴的实际可用分量，避免反向轻扫被扣减或余额越界。
  static Offset rest(Offset delta, Offset used) {
    if (used == Offset.zero) return delta;
    double axis(double d, double c) => c.sign != d.sign ? d : d - c.clamp(-d.abs(), d.abs());
    return Offset(axis(delta.dx, used.dx), axis(delta.dy, used.dy));
  }

  static Axis intent(Offset moved) => moved.dx.abs() >= moved.dy.abs() ? Axis.horizontal : Axis.vertical;

  Offset project(Offset value) => switch (axis) {
    .horizontal when value.dy != 0 => Offset(value.dx, 0),
    .vertical when value.dx != 0 => Offset(0, value.dy),
    _ => value,
  };
}
