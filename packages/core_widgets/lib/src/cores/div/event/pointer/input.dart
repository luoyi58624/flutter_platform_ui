part of '../engin.dart';

/// 屏障不下发光标换形命令。滚轮不参与 MouseTracker，拖选文字时仍可滚动正文。
@internal
final HitTestTarget dragPointerLockBarrier = const _DragPointerLockBarrier();

final class _DragPointerLockBarrier extends MouseTrackerAnnotation implements HitTestTarget {
  const _DragPointerLockBarrier() : super(cursor: MouseCursor.uncontrolled);

  @override
  void handleEvent(PointerEvent event, HitTestEntry entry) {
    if (event is PointerSignalEvent) EventInput.dispatchPath(event, EventEngin.hitTestDragTarget(event).path);
  }
}

/// 生产和测试共用同一个分派入口。几何查询保留原始命中表，不会启动手势。
@visibleForTesting
mixin EventInputBinding on RendererBinding {
  final _views = <int>{};

  /// 查询期间只收集实际几何，不再追加组件树的输入目标。
  @override
  void hitTestInView(HitTestResult result, Offset position, int viewId) {
    if (DragPointerLock.blocksView(viewId) && _views.contains(viewId)) {
      result.add(HitTestEntry(dragPointerLockBarrier));
      return;
    }
    final previous = EventInput.collecting;
    EventInput.collecting = _views.contains(viewId);
    try {
      super.hitTestInView(result, position, viewId);
    } finally {
      EventInput.collecting = previous;
    }
  }

  @override
  void dispatchEvent(PointerEvent event, HitTestResult? hitTestResult) {
    if (!_views.contains(event.viewId)) return super.dispatchEvent(event, hitTestResult);
    final observers = _Observation.active;
    if (event.kind == PointerDeviceKind.mouse || event.kind == PointerDeviceKind.stylus) {
      mouseTracker.updateWithEvent(event, event is PointerMoveEvent ? null : hitTestResult);
    }
    var consumed = false;
    try {
      // 独立根不执行命中目标的 handleEvent，信号在这里取实际路径，仍只派发一次。
      if (event is PointerSignalEvent && DragPointerLock.blocksView(event.viewId)) {
        hitTestResult = EventEngin.hitTestDragTarget(event);
      }
      consumed = EventInput._dispatch(event, hitTestResult?.path, observers);
    } finally {
      if (event is PointerSignalEvent) event.respond(allowPlatformDefault: !consumed);
    }
  }
}

final class _EventBinding extends WidgetsFlutterBinding with EventInputBinding {}

final class const _EventRoot(final Widget child) extends StatefulWidget {
  @override
  State<_EventRoot> createState() => _RootState();
}

final class _RootState extends State<_EventRoot> {
  int? _view;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final view = View.of(context).viewId;
    if (_view == view) return;
    _release();
    final binding = EventEngin.ensureInitialized() as EventInputBinding;
    if (!binding._views.add(view)) throw StateError('每个 view 只能有一个 EventEngin.root');
    _view = view;
  }

  void _release() {
    if (_view == null) return;
    (WidgetsBinding.instance as EventInputBinding)._views.remove(_view);
    EventInput.cancelDevices(_view!);
    _view = null;
  }

  @override
  void deactivate() {
    _release();
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// 只读命中记录内的盒子可以参与按下序列。移动与终态直接访问该序列，绝不回查父链。
@internal
abstract final class EventInput {
  static bool collecting = false;

  /// 合成取消沿用原指针的设备与视图，不替换平台送来的真实 Cancel。
  static PointerCancelEvent _cancel(PointerEvent source, Offset position, Duration timeStamp) => PointerCancelEvent(
    viewId: source.viewId,
    pointer: source.pointer,
    device: source.device,
    kind: source.kind,
    position: position,
    timeStamp: timeStamp,
  );

  /// 取消回调可以同步关闭其他路线。快照中已结清或正处于终态的路线不能再次通知观察者。
  static void cancelDevices(int view, [PointerRemovedEvent? removed]) {
    if (_Route.count == 0) return;
    for (final route in _Route.active.toList()) {
      final down = route.down;
      if (down.viewId != view || route._closed || route._ended) continue;
      if (removed != null) {
        if (down.device != removed.device) continue;
        if (removed.pointer == route.pointer) {
          route.handle(removed);
          continue;
        }
        if (removed.pointer != 0) continue;
      }
      final cancel = _cancel(down, route.position, removed?.timeStamp ?? route.last.timeStamp);
      final observers = _Observation.active;
      route.handle(cancel);
      if (observers.isNotEmpty) _Observation.notify(observers, cancel, false);
    }
  }

  /// 滚动活动只能在当前信号的同步回调内消费余量。
  static PointerEventDetails? activeSignal(PointerSignalEvent event) => EventEngin._current(event);

  /// 独立播放的按压过渡沿用子树取消登记，完成时只释放登记，不再派发输入。
  static bool isFinishingPress(EventEngin? host) => host?._cancelFeedback != null;
  static void finishPress(EventEngin? host) => host?._endFeedback();

  /// 宿主自行结清手势后，可静默退出本次按下的路线，不取消同链其他节点或键盘输入。
  /// 按原始 Down 校验，避免同号指针重用后误删新路线；不持有旧路线及其命中树。
  static VoidCallback? pointerRouteRelease(PointerEventDetails down) {
    final host = down._source;
    if (host == null) return null;
    final input = down._input;
    return () {
      final route = _Route.byPointer(input.pointer);
      if (route != null && identical(route.down, input)) route.leave(host, notify: false);
    };
  }

  // 只在滑行尾段标记真实命中的正文。与 InputPath 共用 path 身份，不持有全局窗口或指针。
  static final _tapOnly = Expando<Map<Object, _TapGuard>>();

  /// 只收集视口本次新增的命中，排除先命中的透明兄弟及后加入的装饰。双轴共用一张票。
  static void markTapOnly(
    Iterable<HitTestEntry> path,
    int start,
    Object scope,
    bool Function(PointerDownEvent, PointerUpEvent) accepts,
  ) {
    final body = path.skip(start).take(path.length - start);
    (_tapOnly[path] ??= {})[scope] ??= .new(body.map((e) => e.target), accepts);
  }

  /// 只有实际参加 DragDown 的宿主能暂存轻点。移动、原始指针和长按仍用同一条真实路线。
  static bool deferChildPress(DragEventDetails down, {Object? scope}) {
    final source = down._source;
    if (source == null || down.pointerEvent.kind != .touch) return false;
    final route = _Route.byPointer(down.pointer);
    if (route == null || !identical(route.down, down.pointerEvent)) return false;
    final guard = scope == null
        ? _TapGuard(route.hosts.takeWhile((h) => h != source).map((h) => h._render))
        : _tapOnly[route._hits]?[scope];
    if (guard == null) return false;
    (route._prepress ??= _Prepress(route)).guards[scope] = (source, guard);
    return true;
  }

  /// 滑选组中跟手的操作只在手指按住时显示反馈，不影响同一路线上的其他节点。
  static void trackTouchPress(PointerEventDetails down, RenderBox item) {
    if (down._source == null || down._input.kind != .touch) return;
    final route = _Route.byPointer(down.pointer);
    if (route != null && identical(route.down, down._input)) route._directPress = item;
  }

  /// 只返回信号是否被消费；停止传播不等于拒绝平台默认动作。
  static bool dispatch(PointerEvent input, Iterable<HitTestEntry>? path) => _dispatch(input, path, const []);

  /// 普通绑定把已消费信号交回 Flutter 统一应答，不重复派发原始指针。
  static void dispatchPath(PointerEvent event, Iterable<HitTestEntry> path) {
    if (dispatch(event, path) && event is PointerSignalEvent) {
      GestureBinding.instance.pointerSignalResolver.register(
        event,
        (input) => input.respond(allowPlatformDefault: false),
      );
    }
  }

  static bool _dispatch(PointerEvent input, Iterable<HitTestEntry>? path, List<_Observation> observers) {
    final event = input.original ?? input;
    var consumed = false;
    if (event is PointerRemovedEvent) {
      cancelDevices(event.viewId, event);
    } else if (event is! PointerAddedEvent) {
      if (EventEngin._pendingEnters != null) EventEngin._flushEnters();
      final transient = event is PointerHoverEvent || event is PointerSignalEvent;
      final current = transient ? null : _Route.byPointer(event.pointer);
      final drags = current?._drags;
      if (drags?._moving == true) {
        // 同指回调重入时先分完本笔余量，连同观察者快照按到达顺序回放。普通输入不建队列。
        (drags!._pendingInputs ??= []).add((input, path, observers));
        return false;
      }
      if (transient || event is PointerDownEvent || event is PointerPanZoomStartEvent) {
        if (current != null) {
          // 旧路线必须先交棒或取消；取消中若已由更新的按下结清，不复活较早的按下。
          current._ended = true;
          current._drags?.handoff();
          current.cancel();
          if (current._closed) return false;
          current.close();
        }
        if (path != null) consumed = _hit(event, path, !transient);
      } else if (drags != null && (event is PointerMoveEvent || event is PointerPanZoomUpdateEvent)) {
        drags._moving = true;
        try {
          current!.handle(event, path);
          if (observers.isNotEmpty) _Observation.notify(observers, input, false);
        } finally {
          drags._moving = false;
          if (drags._pendingInputs != null) drags._flushInputs();
        }
        return false;
      } else {
        current?.handle(event, path);
      }
    }
    return observers.isEmpty ? consumed : _Observation.notify(observers, input, consumed);
  }

  /// 只有按下、悬停与信号遍历命中表。其余输入复用已登记的路线。
  static bool _hit(PointerEvent event, Iterable<HitTestEntry> path, bool down) {
    final press = event is PointerDownEvent;
    final guards = press && event.kind == .touch ? _tapOnly[path] : null;
    HitTestEntry? focus;
    _Route? route;
    var previous = press ? EventEngin._raw[event] : null;
    for (final entry in path) {
      final box = entry.target;
      if (box is! RenderBox) continue;
      if (!down && previous?.propagationStopped == true) break;
      final target = box is EventInputHost ? box as EventInputHost : null;
      final host = target?.eventInput ?? EventEngin._hosts[box];
      if (host != null && host._live && previous?.propagationStopped != true) {
        if (down) {
          if (route == null) {
            route = _Route(event, path, entry.transform);
          } else {
            if (route._closed || host._belongs(route) || route._inactive?.contains(host) == true) continue;
            final common = identical(route._commonMatrix, entry.transform);
            if (!common || route._entries != null || route.hosts.length >= 16) {
              final entries = route._entries ??= {for (final h in route.hosts) h: route._commonMatrix};
              entries[host] = entry.transform;
              if (!common) route._commonMatrix = null;
            }
          }
          route.hosts.add(host);
          route._gestures |= host._shape.gesture || host.onTapChanged != null;
          if (!route._allowsRaw(host)) {
            (route._inactive ??= {}).add(host);
            route._reserveScale(host);
            continue;
          }
        }
        final old = host._matrix;
        host._matrix = entry.transform;
        previous = host._dispatchRaw(event, previous);
        if (!down) host._matrix = old;
      }
      if (press && target != null && focus == null && previous?.focusPreserved != true) {
        // 深层正文已经认领此次按下，祖先不能趁它等待时抢焦点。
        if (guards != null && target.acceptsFocus && guards.values.any((g) => g.body.contains(box))) {
          focus = entry;
        } else {
          target.focusOnDown(event, entry);
        }
      }
    }
    if (route != null && !route._closed) route._begin();
    if (focus != null && route?._closed != true && press) {
      final pending = route?._prepress;
      if (pending != null && pending.covers(focus.target)) {
        pending.focus = focus;
      } else {
        (focus.target as EventInputHost).focusOnDown(event, focus);
      }
    }
    return previous != null &&
        event is PointerSignalEvent &&
        (previous.defaultPrevented || previous.remainingDelta != previous.delta);
  }
}

/// 已持有引擎的控件可直接提供入口和按下聚焦动作；普通 RenderBox 仍可独立绑定。
@internal
abstract interface class EventInputHost {
  EventEngin? get eventInput;
  bool get acceptsFocus;
  void focusOnDown(PointerDownEvent input, HitTestEntry entry);

  /// 可独立收尾的过渡只需留下撤销回调；离散样式仍短暂保留。
  VoidCallback? get cancelFeedback;
}
