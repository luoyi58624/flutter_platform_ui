part of 'dispatcher.dart';

extension _DragEvents on EventDispatcher {
  void _startDrag(_Route route, Axis? axis, PointerEvent input) {
    final moved = route.position - EventDispatcher._pointerPosition(route.down);
    final horizontal = moved.dx.abs() >= moved.dy.abs();
    final direction = horizontal
        ? (moved.dx < 0 ? AxisDirection.left : AxisDirection.right)
        : (moved.dy < 0 ? AxisDirection.up : AxisDirection.down);
    _drag = _Drag(route, axis, direction, route.position);
    final details = _dragDetails(input);
    final handler = switch (axis) {
      null => _event?.onDragStart,
      .horizontal => _event?.onHorizontalDragStart,
      .vertical => _event?.onVerticalDragStart,
    };
    final outside = handler == null ? null : route.hosts.sublist(route.hosts.indexOf(this) + 1);
    _invoke(handler, details);
    if (details.propagationStopped && outside != null) route._drags?.stopStart(outside);
  }

  ElDragEventDetails _updateDrag(PointerEvent input, Offset delta, ElDragEventDetails? previous) {
    final drag = _drag!;
    drag.position = EventDispatcher._pointerPosition(input);
    drag.offset += drag.project(delta);
    // 轻扫补发时各层可能跳过了不同的移动。只传递同向已消费量，不能照搬内层的余量。
    final rebase = input is PointerUpEvent && previous != null && drag.route._drags?._skipped != null;
    final details = _dragDetails(input, delta: delta, remaining: rebase ? null : previous?.remainingDelta);
    if (rebase) details.consumeDelta(previous.delta - previous.remainingDelta);
    _invoke(switch (drag.axis) {
      null => _event?.onDragUpdate,
      .horizontal => _event?.onHorizontalDragUpdate,
      .vertical => _event?.onVerticalDragUpdate,
    }, details);
    return details;
  }

  /// 速度为空时取消拖拽。只有 DragEnd 能截断传播，已开始的外层拖拽仍要收到 DragCancel。
  bool _endDrag(PointerEvent input, Offset? velocity, {bool notify = true}) {
    final drag = _drag;
    if (drag == null) return false;
    _drag = null;
    DragPointerLock.release(_render);
    if (!notify) return false;
    if (velocity == null) {
      _call(switch (drag.axis) {
        null => _event?.onDragCancel,
        .horizontal => _event?.onHorizontalDragCancel,
        .vertical => _event?.onVerticalDragCancel,
      }, input);
      return false;
    }
    // 松手点与最后一次移动不同时，这段位移计入 dragEnd 的累计偏移。
    if (input is PointerUpEvent) {
      drag.offset += drag.project(input.position - drag.position);
      drag.position = input.position;
    }
    final handler = switch (drag.axis) {
      null => _event?.onDragEnd,
      .horizontal => _event?.onHorizontalDragEnd,
      .vertical => _event?.onVerticalDragEnd,
    };
    final details = _dragDetails(input, drag: drag, velocity: velocity);
    _invoke(handler, details);
    return details.propagationStopped;
  }

  ElDragEventDetails _dragDownDetails(PointerEvent input) => ElDragEventDetails(
    originalEvent: input,
    globalPosition: input.position,
    localPosition: _local(input.position),
    buttons: input.buttons,
    pointerCount: activePointerCount,
  );

  ElDragEventDetails _dragDetails(
    PointerEvent input, {
    _Drag? drag,
    Offset delta = Offset.zero,
    Offset? remaining,
    Offset velocity = Offset.zero,
  }) {
    drag ??= _drag!;
    final position = drag.position;
    final own = drag.project(delta);
    final rest = drag.project(remaining ?? delta);
    final v = drag.project(velocity);
    return ElDragEventDetails(
      originalEvent: input,
      globalPosition: position,
      localPosition: _local(position),
      delta: own,
      localDelta: _localDelta(position, own),
      remainingDelta: rest,
      remainingLocalDelta: _localDelta(position, rest),
      dragOffset: drag.offset,
      dragAxis: drag.axis,
      dragDirection: drag.direction,
      velocity: Velocity(pixelsPerSecond: v),
      primaryVelocity: drag.axis == null ? null : (drag.axis == Axis.horizontal ? v.dx : v.dy),
      buttons: input.buttons,
      pointerCount: activePointerCount,
    )..resolveLocalDelta((value) => _localDelta(position, value));
  }
}

/// 一条路线上的拖拽：按下协商、起拖判定、轴向锁定与驱动指针交接。
///
/// 路线上有宿主声明拖拽时才创建。进行中的拖拽只经 [_DragEvents._startDrag] 与 [adopt] 绑定路线，
/// 两处都在本对象上发生，所以驱动拖拽的路线必有本对象。
final class _RouteDrags {
  _RouteDrags(this.route) {
    assert(() {
      BenchmarkProbe.eventRouteDragsInstantiateCount++;
      return true;
    }());
  }

  final _Route route;

  /// 尚未起拖的候选，由内向外。
  var candidates = <EventDispatcher>[];

  // Down 或 Start 截断后，外层不能通过重接回调或指针交接重新参加本轮拖拽。
  Set<EventDispatcher>? _blocked;

  // 一次抬起可能先结束实际拖拽，再为其余候选补发轻扫，两段共用 DragEnd 的传播范围。
  bool _endStopped = false;

  /// 首个起拖者锁定的轴向。
  Axis? lockedAxis;

  // 仅设备阈值覆盖或回调重接时分配。
  Map<EventDispatcher, double>? startDistances;
  Map<EventDispatcher, (PointerEvent, Axis?)>? deferredStarts;
  Map<EventDispatcher, PointerEvent>? deferMoves;

  /// 宿主的进行中拖拽是否由本路线的指针驱动。
  bool drives(EventDispatcher host) => host._drag?.route == route;

  Iterable<EventDispatcher> get driving => route.hosts.where(drives);

  // 只有起拖前发生截断时，才记录各候选在轻扫结算时应扣除的位移。
  Map<EventDispatcher, Offset>? _skipped;

  void skipMove(EventDispatcher host, Offset delta) {
    if (drives(host)) {
      host._drag!.position = route.position;
    } else if (candidates.contains(host)) {
      final skipped = _skipped ??= {};
      skipped[host] = (skipped[host] ?? Offset.zero) + delta;
    }
  }

  /// 宿主是本路线的候选或正由本路线驱动。
  bool engages(EventDispatcher host) => candidates.contains(host) || drives(host);

  /// 仍有候选或进行中的拖拽。
  bool get engaged => candidates.isNotEmpty || driving.isNotEmpty;

  /// 是否需要为释放速度采样。
  bool get tracking => candidates.isNotEmpty || (deferredStarts?.isNotEmpty ?? false) || driving.isNotEmpty;

  /// 派发拖拽按下并确定候选；已在拖拽的宿主改由本路线的指针驱动。
  void begin(List<EventDispatcher> hosts, List<EventDispatcher> path) {
    final input = route.down;
    candidates = hosts;
    final downDetails = <EventDispatcher, ElDragEventDetails>{};
    // 回调可能同步移除自己。只用稳定的命中顺序计算截断边界，不能按变化后的候选下标裁剪。
    final stop = _Route._bubble(
      path,
      (event) => event.onDragDown,
      (host) => downDetails[host] = host._dragDownDetails(input),
      prepare: candidates.contains,
    );
    for (final MapEntry(key: host, value: details) in downDetails.entries) {
      if (details.dragStartDistance case final distance?) (startDistances ??= {})[host] = distance;
    }
    if (stop >= 0) _blockAncestors(path.skip(stop + 1));
    candidates.removeWhere((host) => !host._shape.drag);
    // 拖拽中落下新手指：与 Flutter 一致，由最新的手指继续驱动。
    for (final host in candidates.where((host) => host._drag != null && !host._shape.scale).toList()) {
      adopt(host);
      route.claim();
    }
  }

  /// 接手宿主进行中的拖拽，坐标基线移到本路线的触点。
  void adopt(EventDispatcher host) {
    candidates.remove(host);
    host._drag!
      ..route = route
      ..position = route.position;
  }

  /// 回调重接期间暂缓的起拖在下一次移动时补发。
  void startDeferred(EventDispatcher host, PointerEvent event) {
    final pending = deferredStarts?.remove(host);
    if (pending != null) host._startDrag(route, pending.$2, event);
  }

  Axis? _axisFor(EventShape shape) {
    if (shape.pan) return null;
    final moved = route.moved;
    return lockedAxis ?? (moved.dx.abs() >= moved.dy.abs() ? Axis.horizontal : Axis.vertical);
  }

  // 双轴监听的横向起拖使用更长的 pan slop；轴向锁定后，同轴其余候选随即开始。
  bool _ready(EventDispatcher host, double distance, double slop) {
    final shape = host._shape;
    final axis = _axisFor(shape);
    final both = shape.acceptsDrag(.horizontal) && shape.acceptsDrag(.vertical);
    final pan = axis == null || both && axis == .horizontal;
    final start =
        host._dragStartDistance ?? startDistances?[host] ?? (pan ? computePanSlop(route.down.kind, null) : slop);
    return (axis == null || shape.acceptsDrag(axis)) && (distance > start || axis != null && lockedAxis != null);
  }

  /// 第一个能以自身轴向和阈值发起拖拽的宿主，决定与 Flutter 识别器竞争的顺序。
  EventDispatcher? proposal(double distance, double slop) {
    candidates.removeWhere((item) => !item._live || !route._allowsRaw(item) || item._scaling || item._drag != null);
    for (final host in candidates) {
      if (_ready(host, distance, slop)) return host;
    }
    return null;
  }

  /// 外层先达到阈值时，先让兼容的内层响应，内层停止传播后外层不能抢先起拖。
  void tryStart(EventDispatcher host, PointerEvent event, double distance, double slop) {
    if (candidates.isEmpty || !host._shape.drag) return;
    final first = proposal(distance, slop);
    if (first == null) return;
    final index = candidates.indexOf(host);
    if (index < 0) return;
    final axis = _axisFor(host._shape);
    if (axis != null && !host._shape.acceptsDrag(axis)) return;
    if (index > candidates.indexOf(first) && !_ready(host, distance, slop)) return;
    candidates.remove(host);
    lockedAxis ??= axis;
    route._taps?.longPress?.cancel();
    route.claim();
    if (!route._allowsRaw(host) || !host._live || !route.hosts.contains(host)) return;
    if (identical(deferMoves?.remove(host), event.original ?? event)) {
      (deferredStarts ??= {})[host] = (event, axis);
      route._taps?.eligible.remove(host);
      if (host._pressed == route.pointer) host._release();
      return;
    }
    host._startDrag(route, axis, event);
  }

  /// 驱动指针离开时沿用已有拖拽，将坐标基线移到最近仍接受输入的触点。
  void handoff() {
    for (final host in driving.toList()) {
      final next = EventDispatcher._routes.values
          .where(
            (other) =>
                other != route &&
                !other._ended &&
                !other._closed &&
                !other._rejected &&
                other._accepted &&
                other.hosts.contains(host) &&
                other._drags?._blocked?.contains(host) != true &&
                host._canTransform(other.down),
          )
          .lastOrNull;
      if (next != null && !host._shape.scale) next._ensureDrags().adopt(host);
    }
  }

  /// 松手时结束仍由本路线驱动的拖拽。
  void finish(PointerEvent event, Offset velocity) {
    for (final host in driving.toList()) {
      _finishDriven(host, event, velocity);
    }
  }

  void _finishDriven(EventDispatcher host, PointerEvent event, Offset velocity) {
    if (drives(host) && host._endDrag(event, _endStopped ? null : velocity)) _endStopped = true;
  }

  /// 未越过起拖距离就快速抬手时，移动超过点击取消距离一半的候选按速度补发一次完整拖拽。
  bool fling(PointerEvent event, Offset velocity) {
    if (velocity == Offset.zero || candidates.isEmpty) return false;
    final moved = route.moved;
    var flung = false;
    ElDragEventDetails? previous;
    for (final host in candidates.toList()) {
      if (!host._live || host._drag != null) continue;
      final skipped = _skipped?[host];
      final offset = skipped == null ? moved : moved - skipped;
      // 不能因抬手时总位移转向而补发另一轴；自由拖拽仍使用完整位移。
      final axis = lockedAxis ?? (offset.dx.abs() >= offset.dy.abs() ? Axis.horizontal : Axis.vertical);
      if (!host._shape.acceptsDrag(axis) || offset.distance <= (host._tapCancelDistance ?? 10) / 2) continue;
      if (!flung) route._taps?.cancelAll();
      flung = true;
      if (!candidates.remove(host)) continue;
      host._startDrag(route, host._shape.pan ? null : axis, event);
      if (!drives(host)) continue;
      if (previous?.propagationStopped != true) previous = host._updateDrag(event, offset, previous);
      _finishDriven(host, event, velocity);
    }
    return flung;
  }

  void _blockAncestors(Iterable<EventDispatcher> outside) {
    final blocked = _blocked ??= {};
    blocked.addAll(outside);
    candidates.removeWhere(blocked.contains);
  }

  /// 起拖回调停止传播时，外层候选退出，外层进行中的拖拽取消。
  void stopStart(List<EventDispatcher> outside) {
    _blockAncestors(outside);
    for (final host in outside) {
      deferredStarts?.remove(host);
      cancelDriven(host);
    }
  }

  /// 取消本路线的全部候选与进行中的拖拽。
  void cancel() {
    deferredStarts?.clear();
    deferMoves?.clear();
    candidates.clear();
    for (final host in driving.toList()) {
      cancelDriven(host);
    }
  }

  /// 宿主退出起拖候选，进行中的拖拽不受影响。
  void withdraw(EventDispatcher host) {
    candidates.remove(host);
    deferredStarts?.remove(host);
    deferMoves?.remove(host);
  }

  /// 已开始的拖拽都要收到取消，只有重入销毁时才静默清理。
  void cancelDriven(EventDispatcher host, {bool notify = true}) {
    if (drives(host)) host._endDrag(route.last, null, notify: notify);
  }

  /// 宿主不再参与本路线的拖拽；[notify] 为 false 时静默丢弃进行中的拖拽。
  void drop(EventDispatcher host, {required bool notify}) {
    withdraw(host);
    startDistances?.remove(host);
    cancelDriven(host, notify: notify);
  }

  /// 宿主换了回调结构：按新声明加入或退出候选。
  void reseed(EventDispatcher host, bool wanted) {
    deferredStarts?.remove(host);
    deferMoves?.remove(host);
    if (_blocked?.contains(host) == true) return;
    candidates = route._resync(candidates, host, wanted);
  }
}

/// 一次拖拽的状态，axis 为 null 表示自由拖拽。
final class _Drag {
  _Drag(this.route, this.axis, this.direction, this.position);
  _Route route;
  final Axis? axis;
  final AxisDirection direction;
  Offset position;
  Offset offset = Offset.zero;

  Offset project(Offset value) => switch (axis) {
    null => value,
    Axis.horizontal => Offset(value.dx, 0),
    Axis.vertical => Offset(0, value.dy),
  };
}
