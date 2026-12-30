part of '../engin.dart';

/// 一次实际命中的指针序列；移动沿冻结的路径处理，成员退出时才复制名单。
final class _Route {
  _Route(this.down, this._hits, this._commonMatrix) : last = down, _lastPosition = down.position {
    if (_single case final first?) {
      _many[first.pointer] = first;
      _single = null;
    }
    if (_many.isEmpty) {
      _single = this;
    } else {
      _many[pointer] = this;
    }
  }

  // 单指不写哈希表。第二根指针到来后按按下顺序登记，全部释放后再走单指路径。
  static _Route? _single;
  static final _many = <int, _Route>{};
  static int get count => _single == null ? _many.length : 1;
  static Iterable<_Route> get active => _single == null ? _many.values : [_single!];
  static _Route? byPointer(int id) => _single?.pointer == id ? _single : _many[id];

  final PointerEvent down;
  final Iterable<HitTestEntry> _hits;
  PointerEvent last;
  Offset _lastPosition;
  PointerEvent? _velocityStart;
  List<PointerEvent>? _velocitySamples;
  // 按下时依次追加，之后只在宿主退出时复制；正在回调的遍历仍持有原名单。
  List<EventEngin> hosts = [];
  // 同坐标系的短路径直接用 hosts 去重；跨坐标系或超过 16 层才建立索引，限制线性扫描。
  Matrix4? _commonMatrix;
  Map<EventEngin, Matrix4?>? _entries;
  _RouteTaps? _taps;
  _RouteDrags? _drags;
  _Prepress? _prepress;
  RenderBox? _directPress;
  Set<EventEngin>? _scales;
  // 独占仅作用于本指针。已收到取消或没收到按下的宿主不能再收到第二次取消。
  EventEngin? _owner;
  bool _upgrade = false;
  Set<EventEngin>? _inactive;
  bool _closed = false, _begun = false, _ended = false;
  bool _feedback = false, _gestures = false;

  int get pointer => down.pointer;
  Matrix4? _matrixOf(EventEngin host) => _commonMatrix ?? _entries?[host];
  Offset get position => !_ended || last is PointerPanZoomEndEvent ? _lastPosition : last.position;
  Offset get moved => position - down.position;

  _RouteDrags _ensureDrags() => _drags ??= _RouteDrags(this);

  /// 锁的寿命跟随按下路线，而不是某次回调或某个手势的 eager 认领。
  DragPointerLock? lockMouseDrag(EventEngin host) {
    if (_closed || _ended || down.kind != .mouse || down.buttons != kPrimaryButton || !host._live) return null;
    final view = down.viewId, device = down.device;
    final lock = DragPointerLock.claim(host._render, viewId: view, route: this);
    // 普通绑定的设备移除只经过 PointerRouter；独立根已统一处理。
    if (!EventEngin.ownsView(view)) {
      lock.stopObserving ??= EventEngin.observe((event) {
        if (event is PointerRemovedEvent && event.device == device) EventInput.cancelDevices(view, event);
      }, viewId: view);
    }
    return lock;
  }

  bool _inScale(EventEngin host) => _scales?.contains(host) ?? false;

  /// 一次输入只进入一次。物理终态先配对 raw，再交棒，最后结清其余手势。
  void handle(PointerEvent event, [Iterable<HitTestEntry>? hits]) {
    if (_closed || _ended || event.viewId != down.viewId) return;
    last = event;
    final move = event is PointerMoveEvent;
    final moving = move || event is PointerPanZoomUpdateEvent;
    // 进入回调前固定终态，重入取消、换指及点击详情都读同一结果。
    _ended = !moving;
    // 先提交物理位置，同步重入的 Move 或 Up 不能再次结算本笔。被截断的祖先也共用这条基线。
    final previous = _lastPosition;
    if (moving) _lastPosition = move ? event.position : EventEngin._pointerPosition(event);
    final recognize = _gestures;
    // 通常复用 Down 命中路径；外部提供局部路径时只遍历一次，不逐宿主重扫。
    final overlay = moving && hits != null && !identical(hits, _hits)
        ? (Set<HitTestTarget>.identity()..addAll(hits.map((hit) => hit.target)))
        : null;
    try {
      if (moving && recognize && (down is! PointerDownEvent || event.buttons == down.buttons)) {
        _track(event);
        return _move(event, overlay, previous);
      }
      // 原始输入和终态只沿按下时的路径走一遍，不查询手势、容差或速度。
      final path = hosts;
      PointerEventDetails? raw;
      for (var i = 0; i < path.length; i++) {
        final host = path[i];
        if (_closed || !identical(last, event)) return;
        if (!identical(path, hosts) && !host._belongs(this)) continue;
        if (raw?.propagationStopped == true) {
          if (moving) break;
          drop(host, cancelRaw: true);
        } else if (host._live && _allowsRaw(host) && (overlay == null || overlay.contains(host.render))) {
          host._matrix = _matrixOf(host);
          raw = move ? host._dispatchMove(event, raw) : host._dispatchRaw(event, raw);
        }
      }
      if (!recognize || _closed || !identical(last, event)) return;
      if (event is PointerUpEvent || event is PointerPanZoomEndEvent) {
        _end(event);
      } else {
        if (!moving) _drags?.handoff();
        cancel();
      }
    } finally {
      if (!moving) close();
    }
  }

  /// 按拖拽、点击、缩放的顺序建立候选；没有宿主声明的能力不创建对应对象。
  void _begin() {
    if (!_gestures) {
      _begun = true;
      return;
    }
    final live = hosts;
    final input = down;
    var tapping = false, dragDown = false, scaling = false;
    for (final host in live) {
      if (!host._live || !_allowsRaw(host)) continue;
      if (input is PointerDownEvent && host._drag == null) {
        tapping = tapping || host._wantsTap(input);
        if (host.onTapChanged != null && input.buttons == kPrimaryButton) _feedback = true;
      }
      if (!host._shape.transform || !host._canTransform(input)) continue;
      if (host._shape.scale) scaling = true;
      if (host._event?.onDragDown != null) dragDown = true;
      if (host._shape.drag) _ensureDrags().admit(host);
    }
    if (dragDown) _RouteDrags.beginDown(this, live);
    _drags?.begin();
    if (tapping && input is PointerDownEvent) {
      if (kIsWeb && input.buttons == kSecondaryButton) WebContextMenu.suppress();
      (_taps ??= _RouteTaps(this)).pair(input);
    } else if (_feedback) {
      _syncFeedback(pressing: true);
    }
    if (scaling) _beginScales(live);
    if (_tracking) _velocityStart = down;
    _begun = true;
    _tryOwnedScaleUpgrades();
  }

  void _move(PointerEvent event, Set<HitTestTarget>? overlay, Offset previous) {
    final move = event is PointerMoveEvent;
    // 成熟拖拽只计算本次位移；仍有点击或起拖候选时才需要按下距离。
    late final slop = computeHitSlop(down.kind, null);
    late final distance = moved.distance;
    final delta = _drags == null ? Offset.zero : _lastPosition - previous;
    Offset? used = Offset.zero;
    PointerEventDetails? raw;
    var scaleStopped = 0, nextReady = -1;
    var waiting = false;
    final path = hosts;
    for (var i = 0; i < path.length; i++) {
      final host = path[i];
      if (_closed || !identical(last, event)) return;
      if (!host._live || !identical(path, hosts) && !host._belongs(this)) continue;
      // 只在本次移动的连续待命区间复用查找；业务代码可能同步改祖先阈值或换指。
      if (nextReady > i &&
          (!move ||
              host._event?.onPointerMove != null ||
              _taps?.eligible(host) == true ||
              host._pressing(pointer) ||
              host._drag != null ||
              host._scaleState != null ||
              _drags?._slots[host]?.queued == true)) {
        nextReady = -1;
      }
      final active = _allowsRaw(host);
      host._matrix = _matrixOf(host);
      if (active) {
        final received = raw?.propagationStopped != true && (overlay == null || overlay.contains(host.render));
        if (received) raw = move ? host._dispatchMove(event, raw) : host._dispatchRaw(event, raw);
        if (_closed || !identical(last, event)) return;
        // 尚未起拖的候选另记被截断位移，轻扫时不能补发。
        if (!received || used == null) _drags?.skipMove(host, delta);
        if (!received) continue;
        _taps?.move(host, event, distance);
        if (_closed || !identical(last, event)) return;
        if (!_allowsRaw(host) || !host._live || !identical(path, hosts) && !host._belongs(this)) continue;
        if (host._pressing(pointer) && !(_taps?.eligible(host) ?? false) && distance > slop) host._release(pointer);
        final drags = _drags;
        if (drags != null) {
          if (host._drag == null) drags.startDeferred(host, event);
          if (used != null && drags.drives(host)) used = host._updateDrag(event, delta, used);
        }
      }
      if (host._scaleState case final state? when (active || _upgrade) && _inScale(host)) {
        state.points[pointer] = position;
        scaleStopped = host._moveScale(state, event, scaleStopped);
      }
      // 只有仍有起拖资格的候选才需要按下距离和本笔消费记录。
      if (_drags?._candidate(host) case final drag? when identical(path, hosts) || host._belongs(this)) {
        if (used != null) {
          drag.waitingAt = event;
          waiting = true;
        }
        nextReady = _drags!.tryStart(path, i, nextReady, drag, event, distance, slop);
      }
    }
    if (waiting && used != null) _drags?.charge(event, used);
  }

  void _end(PointerEvent event) {
    _taps?.stopLongPress();
    final velocity = _drags?.tracking == true ? _velocity(sparse: true) : Offset.zero;
    _drags
      ?..handoff()
      ..finish(event, velocity);
    if (_closed) return;
    final up = event is PointerUpEvent;
    if (up) _taps?.settle(event);
    if (_closed) return;
    // 短促轻扫可能直到抬手才被认领，纯样式也必须等它判定完再补亮。
    final flung = up && (_drags?.fling(event, velocity) ?? false);
    if (_closed) return;
    if (up && _taps != null) {
      _taps!.pair(event, flung: flung);
    } else {
      _syncFeedback(tapped: up && !flung);
    }
    if (_scales != null) _finishScales(event);
  }

  /// 只有拖拽与缩放需要速度，纯点击路线不采样。
  bool get _tracking => _drags?.tracking == true || _scales?.isNotEmpty == true;

  /// 新的驱动指不继承接棒前的速度。
  void _resetVelocity() {
    _velocityStart = last;
    _velocitySamples = null;
  }

  /// 首次真实移动才建缓冲。只保留最近 20 个原始事件，移动时不再打包时间和坐标。
  void _track(PointerEvent event) {
    if (!_tracking || event.synthesized) return;
    var samples = _velocitySamples;
    if (samples == null) {
      final start = _velocityStart;
      samples = _velocitySamples = [if (start != null && !start.synthesized) start];
      assert(++BenchmarkProbe.eventVelocityBufferInstantiateCount > 0);
    }
    samples.add(event);
    if (samples.length > 20) samples.removeAt(0);
  }

  /// 至少三点才可拟合。稀疏拖拽按当前驱动指到松手的两倍均速估计，避免丢失短促轻扫。
  Offset _velocity({bool sparse = false}) {
    final samples = _velocitySamples;
    if (!_tracking || samples == null || samples.length < 2) return Offset.zero;
    if (last.timeStamp - samples.last.timeStamp > const Duration(milliseconds: 80)) return Offset.zero;
    var speed = Offset.zero;
    if (samples.length >= 3) {
      final tracker = VelocityTracker.withKind(down.kind);
      for (final sample in samples) {
        tracker.addPosition(sample.timeStamp, EventEngin._pointerPosition(sample));
      }
      speed = tracker.getVelocityEstimate()?.pixelsPerSecond ?? Offset.zero;
    }
    if (sparse && speed == Offset.zero) {
      final start = _velocityStart ?? down;
      final elapsed = (last.timeStamp - start.timeStamp).inMicroseconds;
      if (elapsed <= 0) return Offset.zero;
      var end = EventEngin._pointerPosition(samples.last);
      if (last is PointerUpEvent && (position - end).distance <= kTouchSlop * 4) end = position;
      speed = (end - EventEngin._pointerPosition(start)) * (2 * Duration.microsecondsPerSecond / elapsed);
    }
    final squared = speed.distanceSquared;
    if (squared < kMinFlingVelocity * kMinFlingVelocity) return Offset.zero;
    return squared > kMaxFlingVelocity * kMaxFlingVelocity ? speed / speed.distance * kMaxFlingVelocity : speed;
  }

  /// 缩放或长按接管路线，保留自身 tapUp。双指未截断传播时，允许外层缩放继续参与。
  void exclusive(EventEngin owner, {bool keepScale = false, List<EventEngin>? outside}) {
    final targets = outside ?? hosts.skip(hosts.indexOf(owner) + 1).toList();
    _cancelTaps();
    _drags?.exclude(targets);
    for (final host in targets) {
      _taps?.drop(host);
      _drags?.cancelDriven(host);
      if (!keepScale) _releaseScale(host);
    }
  }

  /// 纯样式也走按下路线。配对抬起后只结清剩余反馈，失权的目标不能因收到 TapUp 补亮。
  void _syncFeedback({bool pressing = false, bool tapped = false}) {
    if (tapped) _prepress?.settle(last as PointerUpEvent);
    if (!_feedback) return;
    final path = hosts;
    for (final host in path) {
      if (_closed) return;
      if (pressing) {
        if (!identical(path, hosts) && !host._belongs(this)) continue;
        if (host.onTapChanged != null && host._drag == null && host._live && _allowsRaw(host)) host._press(this);
      } else if (host._pressState != null) {
        final eligible = _taps?._slot(host)?.active ?? !host._shape.gesture;
        host._release(pointer, tapped: tapped && eligible && host._live);
      }
    }
  }

  /// 手势接管时一并撤销纯样式和暂存的焦点；视口失效只撤销该段正文。
  void _cancelTaps([_TapGuard? guard]) {
    if (guard == null || guard.body.contains(_prepress?.focus?.target)) _prepress?.focus = null;
    if (_taps == null && !_feedback) return;
    _taps?.stopLongPress();
    for (final host in hosts) {
      if (_closed) return;
      if (guard != null && !guard.body.contains(host._render)) continue;
      _taps?.cancel(host);
      if (!_closed) host._release(pointer);
    }
  }

  /// 取消本路线的全部派生手势，宿主仍接收原始事件。
  void cancel() {
    _drags?.cancel();
    if (_scales != null) _finishScales(null);
    _cancelTaps();
  }

  /// 统一退出本次交互。原始输入也中断时，只通知实际参与过的宿主一次。
  void drop(EventEngin host, {bool notify = true, bool cancelRaw = false}) {
    final revision = host._revision;
    if (cancelRaw && down.kind == .mouse) DragPointerLock.release(host._render, route: this);
    if (notify && cancelRaw && (_owner == null || (_inactive ??= {}).add(host))) {
      if (down is PointerPanZoomStartEvent) {
        if (!_ended) {
          final end = PointerPanZoomEndEvent(
            viewId: down.viewId,
            pointer: pointer,
            device: down.device,
            position: position,
            timeStamp: last.timeStamp,
          );
          host._invoke(host._event?.onPointerPanZoomEnd, host._pointer(end));
        }
      } else {
        host._cancelPointer(down, position, last.timeStamp);
      }
    }
    // Down 尚在遍历时，已退出的宿主即使再次命中也不能重新登记。
    if (!_begun) (_inactive ??= {}).add(host);
    if (notify && revision == host._revision) _taps?.cancel(host);
    _taps?.drop(host);
    _drags?.drop(host, notify: notify && revision == host._revision);
    if (!_upgrade || _ended || !host._belongs(this)) {
      _releaseScale(host, notify: notify && revision == host._revision);
    }
    host._release(pointer);
  }

  /// 宿主换了回调结构：按新声明加入或退出未结束路线的点击与拖拽候选。
  void reseed(EventEngin host) {
    final input = down;
    if (_ended || !host._live || input is! PointerDownEvent) return;
    if (!_begun) {
      // 按下途中换结构：本次按下不再交给新声明。
      drop(host);
      _remove(host);
      if (hosts.isEmpty) close();
      return;
    }
    _gestures |= host._shape.gesture || host.onTapChanged != null;
    final draggable = host._drag == null && host._canTransform(input) && host._shape.drag;
    if (draggable || _drags != null) _ensureDrags().reseed(host, draggable);
    final tappable = host._wantsTap(input);
    if (tappable || _taps != null) (_taps ??= _RouteTaps(this)).reseed(host, tappable);
  }

  /// 宿主中途退出（卸载、禁用）。
  void leave(EventEngin host, {bool notify = true}) {
    // 取消反馈可能同步复用指针编号，已关闭的旧路线不得再次释放新按压。
    if (_closed || !host._belongs(this)) return;
    _remove(host);
    drop(host, notify: notify, cancelRaw: !_ended);
    if (hosts.isEmpty) close();
  }

  void _remove(EventEngin host) {
    _entries?.remove(host);
    hosts = hosts.toList()..remove(host);
    host._matrix = null;
  }

  void close() {
    if (_closed) return;
    _closed = true;
    if (down.kind == .mouse) DragPointerLock.endRoute(this);
    _taps?.stopLongPress();
    for (final host in hosts) {
      host._matrix = null;
      // 同号按下重入可能直接替换路线，未走普通释放的按压仍须可被子树取消。
      if (host._pressing(pointer)) EventEngin._retaining.add(host);
    }
    if (identical(_single, this)) {
      _single = null;
    } else if (identical(_many[pointer], this)) {
      _many.remove(pointer);
    }
  }

  /// 由内向外派发，返回停止传播的宿主下标，未停止返回 -1。
  static int _bubble<T extends GestureDetails>(
    Iterable<EventEngin> hosts,
    EventHandler<T>? Function(Event) select,
    T Function(EventEngin) make, {
    bool Function(EventEngin)? prepare,
    void Function(EventEngin, T)? dispatch,
  }) {
    T? previous;
    var i = -1;
    for (final host in hosts) {
      i++;
      if (!host._live || prepare?.call(host) == false) continue;
      final handler = select(host._e);
      if (handler == null) continue;
      final details = make(host);
      final pointer = details.pointerEvent?.pointer;
      if (pointer != null && _Route.byPointer(pointer)?._allowsRaw(host) == false) continue;
      if (previous != null) details._inherit(previous);
      if (dispatch == null) {
        host._invoke(handler, details);
      } else {
        dispatch(host, details);
      }
      previous = details;
      if (details.propagationStopped) return i;
    }
    return -1;
  }
}
