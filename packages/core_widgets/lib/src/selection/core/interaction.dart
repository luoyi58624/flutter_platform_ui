part of 'session.dart';

/// 一次抓取保留固定端和按下时的偏移。滚动后重新命中使用同一个偏移。
class _HandleDrag {
  _HandleDrag(this.session, this.anchor, this.side, Offset finger, this.kind, this.pointer) : policy = session.policy {
    final points = session.endpointsListenable.value;
    final edge = side == .start ? points?.start : points?.end;
    grab = edge == null ? Offset.zero : finger - edge.globalPosition - Offset(0, edge.lineHeight / 2);
    if (pointer != null) GestureBinding.instance.pointerRouter.addRoute(pointer!, _route);
  }

  final SelectionSession session;
  final SelectionSessionPolicy policy;
  final Object anchor;
  final PointerDeviceKind kind;
  final int? pointer;
  late final Offset grab;
  SelectionHandleSide side;
  int? _lastMove, _lastHaptic, _frame;
  Offset? _pending;

  void _route(PointerEvent event) {
    if (event is PointerMoveEvent) {
      session.updateHandleDrag(event.position);
    } else if (event is PointerUpEvent || event is PointerCancelEvent || event is PointerRemovedEvent) {
      session.endHandleDrag();
    }
  }

  void update(Offset global) {
    final now = session._clock();
    if (_lastMove case final last? when now - last <= 4000) {
      _pending = global;
      _frame ??= SchedulerBinding.instance.scheduleFrameCallback((_) {
        _frame = null;
        flush();
      });
    } else {
      _pending = null;
      apply(global);
    }
  }

  void flush() {
    final global = _pending;
    _pending = null;
    if (global != null) apply(global);
  }

  void apply(Offset global, {bool scrolling = false}) {
    if (session._handle != this || !session.attached || !session._validAnchor(anchor)) return;
    final backend = session.backend;
    final now = session._clock();
    if (!scrolling) _lastMove = now;
    final haptic = !scrolling && policy.handleHaptics && (_lastHaptic == null || now - _lastHaptic! > 8000);
    final before = haptic ? backend.capturePosition(side) : null;
    session._updatingHandleGeometry = true;
    try {
      final result = backend.moveHandle(anchor, side, global - grab);
      if (session._handle != this) return;
      final crossed = result.side != side;
      if (crossed) session._handlesSwapped = !session._handlesSwapped;
      side = result.side;
      if (haptic && (crossed || result.changed)) {
        final after = backend.capturePosition(side);
        if (after != null && (crossed || after != before)) {
          _lastHaptic = now;
          unawaited(HapticFeedback.selectionClick());
        }
      }
      backend.refreshGeometry();
    } finally {
      // 正文可能同步发布几何。换边后一次性发布正确的物理句柄位置。
      session._updatingHandleGeometry = false;
      session._geometryChanged();
    }
    if (session._handle != this) return;
    session._dragInfo.value = (kind: .handle, side: side, globalPosition: global);
    if (!scrolling) session._autoScroll.updateForDrag(global);
  }

  void dispose() {
    if (pointer != null) GestureBinding.instance.pointerRouter.removeRoute(pointer!, _route);
    if (_frame != null) SchedulerBinding.instance.cancelFrameCallbackWithId(_frame!);
  }
}
