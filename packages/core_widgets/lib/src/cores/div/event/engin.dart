import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../../../flutter_widgets.dart';

import '../../../foundation/benchmark_probe.dart';
import '../../../foundation/focus/reason.dart';
import 'browser_context_menu.dart' if (dart.library.js_interop) 'browser_context_menu_web.dart';
import 'drag_pointer_lock.dart';
import 'shape.dart';
import '../../../events/event.dart';

part 'details.dart';
part 'pointer/input.dart';
part 'pointer/observer.dart';
part 'pointer/route.dart';
part 'relay/ownership.dart';
part 'tap/feedback.dart';
part 'tap/tap.dart';
part 'drag/drag.dart';
part 'multi/scale.dart';
part 'keyboard/keyboard.dart';

/// 事件宿主提供的交互状态；派发器直接读取宿主，不另存禁用值。
abstract interface class EventHost {
  /// 当前宿主是否禁用。
  bool get disabled;
}

/// 为任意 RenderBox 接入一次命中、同步派发的事件引擎。
final class EventEngin {
  /// 绑定盒子与声明，重复绑定同一盒子会报错。
  EventEngin(this._render, Event? event) : _event = event, _shape = event?.shape ?? EventShape.none {
    if (_hosts[_render] != null) throw StateError('RenderBox 已绑定 EventEngin');
    _hosts[_render] = this;
    assert(++BenchmarkProbe.eventDispatcherInstantiateCount > 0);
  }

  static final _hosts = Expando<EventEngin>('Event host');
  static final _raw = Expando<PointerEventDetails>('Event input');
  static PointerEventDetails? _active;

  // 路线之外仍持有按压、连击或键盘状态的宿主；子树结清只需查它们和在途路线。
  static final _retaining = Set<EventEngin>.identity();

  final RenderBox _render;
  Event? _event;

  // 当前声明的回调位图，与 [_event] 同步更新；候选筛选和换形比较都读它。
  EventShape _shape;
  bool _disabled = false, _detached = false;
  Matrix4? _matrix;
  bool _disposed = false;
  bool _disposing = false;
  // 同步回调可重申原声明：它能打断外层写入，但不是一次换绑，不能吞掉后续取消通知。
  int _eventWrite = 0;
  int _revision = 0;
  Offset _position = Offset.zero;
  Offset? _focusPosition;

  // 能力状态只在实际输入时建立，宿主挂载和读取状态不会分配集合或计时器。
  _PressState? _pressState;
  VoidCallback? _cancelFeedback;
  _TapSequence? _tapSequence;
  _KeyboardState? _keyboard;
  _Drag? _drag;
  _ScaleState? _scaleState;

  static bool _stillDown(int? id) => id != null && _Route.byPointer(id)?._ended != true;
  bool _pressing(int id) => _pressState?.pointer == id || _pressState?.contacts?.containsKey(id) == true;

  /// 当前仍保留的交互状态，仅用于检查按需分配与清理。
  @visibleForTesting
  Set<String> get debugRetainedStates => {
    if (_pressState != null) 'press',
    if (_tapSequence != null) 'tapSequence',
    if (_keyboard != null) 'keyboard',
    if (_drag != null) 'drag',
    if (_scaleState != null) 'scale',
    if (_myRoutes.isNotEmpty) 'input',
  };

  /// 向宿主同步按压样式。
  ValueChanged<bool>? onTapChanged;

  /// 特殊绘制宿主可调整事件的局部坐标。
  Offset Function(RenderBox, Offset, PositionedEventDetails?)? localPositionResolver;

  /// 宿主的点击边界（圆角、裁剪与变换），默认使用布局盒。
  bool Function(Offset global)? hitBoundsContainsGlobal;

  /// 命中矩阵已经处理绘制变换时，局部坐标还需扣除的内容原点。
  Offset Function()? contentOrigin;

  /// 引擎所属的盒子。
  RenderBox get render => _render;

  /// 在 runApp 或其他 binding 初始化之前调用。
  static WidgetsBinding ensureInitialized() {
    WidgetsBinding? binding;
    try {
      binding = WidgetsBinding.instance;
    } on FlutterError {
      return _EventBinding();
    } on TypeError {
      return _EventBinding();
    }
    if (binding is! EventInputBinding) throw StateError('请在其他 binding 初始化前调用 EventEngin.ensureInitialized()');
    return binding;
  }

  /// 显式接管当前 view 的输入，其他 view 仍由其原有入口处理。
  static Widget root({required Widget child}) => _EventRoot(child);

  /// 文件拖放等需要按当前指针查找实际落点。只返回几何，不派发事件或解除悬停锁。
  static HitTestResult hitTestDragTarget(PointerEvent event) => DragPointerLock.query(() {
    final result = HitTestResult();
    RendererBinding.instance.hitTestInView(result, event.position, event.viewId);
    return result;
  });

  /// 为 Flutter 拖放识别器已接受的 [Drag] 保持鼠标光标，仍允许其更新 DragTarget。
  /// 返回值应直接交给识别器，结束或取消时自动释放；非鼠标输入原样返回。
  static Drag bindMouseDrag(PointerDownEvent down, Drag drag) {
    if (down.kind != .mouse) return drag;
    final view = down.viewId, device = down.device;
    for (final root in RendererBinding.instance.renderViews) {
      if (root.flutterView.viewId != view) continue;
      // 源项可能随滚动被回收，实际控制反馈浮层的是 Flutter 的 Drag。
      final lock = DragPointerLock.claim(root, viewId: view, route: drag);
      lock.stopObserving = observe((event) {
        if (event is PointerRemovedEvent && event.device == device) lock.unlock();
      }, viewId: view);
      return TargetDrag(drag, lock);
    }
    return drag;
  }

  /// 物理取消发生时供滚动活动结算，失权或程序触发的取消不携带速度。
  @internal
  static Offset interruptedVelocity(PointerEvent event) {
    final route = _Route.byPointer(event.pointer);
    return event is PointerCancelEvent && identical(route?.last, event) ? route!._velocity() : Offset.zero;
  }

  /// 判断当前视图的输入是否由独立事件根处理。
  static bool ownsView(int viewId) => switch (WidgetsBinding.instance) {
    EventInputBinding binding => binding._views.contains(viewId),
    _ => false,
  };

  /// 观察命中派发后的真实指针，不参与手势认领。返回可重复调用的注销函数。
  /// 省略 [viewId] 仅用于自行分桶的跨视图观察者；注册期间的当前输入不会补发。
  @internal
  static VoidCallback observe(PointerRoute callback, {int? viewId, int? pointer}) =>
      _Observation(callback, viewId, pointer).dispose;

  /// 获取对应 RenderBox 的事件入口。
  static EventEngin? of(RenderObject render) {
    final host = _hosts[render];
    return host?._detached == true ? null : host;
  }

  /// 结清关闭或禁用的子树里的事件。
  ///
  /// 空闲宿主的结清没有任何效果，这里只下钻到持有活动输入的分支，仍按子先于父的顺序结清。
  static void cancelSubtree(RenderObject root) {
    final branch = Set<RenderObject>.identity();
    bool mark(RenderObject? node) {
      if (node == null) return false;
      if (branch.contains(node)) return true;
      if (identical(node, root) || mark(node.parent)) return branch.add(node);
      return false;
    }

    for (final host in _retaining) {
      mark(host._render);
    }
    for (final route in _Route.active) {
      for (final host in route.hosts) {
        mark(host._render);
      }
    }
    if (branch.isEmpty) return;
    void visit(RenderObject node) {
      assert(++BenchmarkProbe.eventTerminateVisitCount > 0);
      node.visitChildren((child) {
        if (branch.contains(child)) visit(child);
      });
      of(node)?.cancel();
    }

    visit(root);
  }

  /// 路线之外仍持有交互状态的宿主数量，仅用于检查登记与释放成对。
  @visibleForTesting
  static int get debugRetainingHostCount => _retaining.length;

  /// 状态全部释放后退出登记，纯指针输入通常只用活跃路线。
  void _settle() {
    if (_cancelFeedback != null) {
      _retaining.add(this);
    } else if (_retaining.isNotEmpty && _pressState == null && _tapSequence == null && _keyboard == null) {
      _retaining.remove(this);
    }
  }

  // 同一输入只在同步派发期间提供可操作的详情，嵌套调用不能借用外层输入。
  static PointerEventDetails? _current(PointerEvent input) =>
      identical(_active?._input, input.original ?? input) ? _active : null;

  /// 读取按下路径上对焦点默认动作的保留标记。
  static bool preservesFocus(PointerDownEvent input) =>
      (_current(input) ?? _raw[input.original ?? input])?.focusPreserved ?? false;

  /// Flutter 控件接管按压时，阻止后续 Event 宿主登记手势并保留当前焦点。
  /// 已有节点停止传播时返回 false。
  static bool stopPointerDownPropagation(PointerDownEvent input) {
    final original = input.original ?? input;
    final previous = _current(original) ?? _raw[original];
    if (previous?.propagationStopped == true) return false;
    _raw[original] =
        (previous ??
              PointerEventDetails(
                originalEvent: original,
                globalPosition: input.position,
                localPosition: input.localPosition,
                buttons: input.buttons,
              ))
          ..stopPropagation()
          ..preserveFocus();
    return true;
  }

  /// 测试结束后清理残留指针。
  @visibleForTesting
  static void debugReset() {
    for (final route in _Route.active.toList()) {
      route.cancel();
      route.close();
    }
  }

  /// 当前事件声明，闭包变化不影响进行中的手势。
  Event? get event => _event;
  set event(Event? value) {
    if (_disposed || _disposing) return;
    final write = ++_eventWrite;
    final old = _event;
    if (identical(old, value)) return;
    _revision = write;
    final was = _shape;
    final next = value?.shape ?? EventShape.none;
    final reshaped = old != null && value != null && was != next;
    final tapsChanged = old != null && value != null && !(_sameTapSettings(old, value) && was.sameDiscrete(next));
    final routes = reshaped || tapsChanged ? _myRoutes : const <_Route>[];
    if (tapsChanged) {
      _resetTaps();
      for (final route in routes) {
        route._taps?.clearLongPress(this);
      }
    }
    if (value == null) {
      cancel();
    } else if (_drag case final drag? when reshaped) {
      // 回调结构变化：新声明接得住的拖拽继续；接不住或指针已在结束时，由旧回调取消。
      final accepted = drag.axis == null ? next.pan : next.acceptsDrag(drag.axis!);
      if (!accepted || drag.route._ended) _endDrag(drag.route.last, null);
    }
    if (write != _eventWrite || _disposed) return;
    if (_keyboard != null &&
        value != null &&
        (old?.keyboardActivation != value.keyboardActivation || (old?.onTap == null) != (value.onTap == null))) {
      // 策略或点击能力变更后需重新按下；替换闭包和监听原始按键不打断现有按压。
      _releaseKeys();
      if (write != _eventWrite || _disposed) return;
    }
    if (_keyboard?.repeats != null && value?.onKeyRepeat == null) {
      _keyboard!.repeats = null;
      _releaseKeys(onlyIfIdle: true);
    }
    if (reshaped) {
      for (final route in routes) {
        if (route._ended) {
          route._taps?.drop(this);
          // 同步更换监听后不再派发旧 TapUp，按压也在退出时释放。
          _release(route.pointer);
          if (write != _eventWrite || _disposed) return;
        }
        if (!was.sameScale(next)) route._releaseScale(this);
        if (write != _eventWrite || _disposed) return;
        if (route.down is PointerPanZoomStartEvent &&
            value.onPointerPanZoomStart == null &&
            value.onPointerPanZoomUpdate == null &&
            value.onPointerPanZoomEnd == null) {
          route.leave(this);
        }
        if (write != _eventWrite || _disposed) return;
      }
    }
    _event = value;
    _shape = next;
    if (reshaped) {
      for (final route in _myRoutes) {
        route.reseed(this);
      }
    }
    if (_render.attached &&
        (old?.cursor != value?.cursor ||
            old?.behavior != value?.behavior ||
            (old?.onPointerEnter == null) != (value?.onPointerEnter == null) ||
            (old?.onPointerExit == null) != (value?.onPointerExit == null))) {
      RendererBinding.instance.ensureVisualUpdate();
    }
  }

  // 拖拽订阅独立更新，不清除点击历史；点击识别条件改变才让旧连击和延迟回调失效。
  static bool _sameTapSettings(Event a, Event b) {
    final x = a.config, y = b.config, d = Event.defaultConfig;
    return identical(x, y) ||
        (x?.doubleTapInterval ?? d.doubleTapInterval) == (y?.doubleTapInterval ?? d.doubleTapInterval) &&
            (x?.ignoreDoubleTapDelay ?? d.ignoreDoubleTapDelay) ==
                (y?.ignoreDoubleTapDelay ?? d.ignoreDoubleTapDelay) &&
            (x?.longPressDelay ?? d.longPressDelay) == (y?.longPressDelay ?? d.longPressDelay) &&
            setEquals(x?.longPressDevices ?? d.longPressDevices, y?.longPressDevices ?? d.longPressDevices) &&
            (x?.longPressCancelDistance ?? d.longPressCancelDistance) ==
                (y?.longPressCancelDistance ?? d.longPressCancelDistance) &&
            (x?.tapCancelDistance ?? d.tapCancelDistance) == (y?.tapCancelDistance ?? d.tapCancelDistance);
  }

  Duration get _doubleTapInterval =>
      _e.config?.doubleTapInterval ?? Event.defaultConfig.doubleTapInterval ?? const Duration(milliseconds: 300);
  bool get _ignoreDoubleTapDelay =>
      _e.config?.ignoreDoubleTapDelay ?? Event.defaultConfig.ignoreDoubleTapDelay ?? false;
  Duration get _longPressDelay =>
      _e.config?.longPressDelay ?? Event.defaultConfig.longPressDelay ?? const Duration(milliseconds: 500);
  Set<PointerDeviceKind>? get _longPressDevices => _e.config?.longPressDevices ?? Event.defaultConfig.longPressDevices;
  double get _longPressCancelDistance =>
      _e.config?.longPressCancelDistance ?? Event.defaultConfig.longPressCancelDistance ?? kTouchSlop;
  double? get _tapCancelDistance => _e.config?.tapCancelDistance ?? Event.defaultConfig.tapCancelDistance;
  Duration get _keyRepeatInterval =>
      _e.config?.keyRepeatInterval ?? Event.defaultConfig.keyRepeatInterval ?? const Duration(milliseconds: 100);
  double? get _dragStartDistance => _e.config?.dragStartDistance ?? Event.defaultConfig.dragStartDistance;
  Set<PointerDeviceKind>? get _dragDevices => _e.config?.dragDevices ?? Event.defaultConfig.dragDevices;

  /// 当前是否禁用；普通 RenderBox 宿主默认启用。
  bool get disabled => _disabled || _render is EventHost && (_render as EventHost).disabled;
  set disabled(bool value) {
    if (_disabled == value) return;
    _disabled = value;
    if (value) cancel();
  }

  /// 当前指针是否仍然按下，不含释放后的视觉保持时间。
  bool get pressed => _pressState?.contacts?.keys.any(_stillDown) ?? _stillDown(_pressState?.pointer);

  /// 当前是否处于拖动中。
  bool get dragging => _drag != null;

  /// 当前是否处于缩放中。
  bool get scaling => _scaleState?.active ?? false;

  /// 当前是否显示按压反馈。滚动区内的触摸可先按下再显示，轻点时反馈可延续到松手后。
  bool get pressVisible => !_detached && ((_pressState?.shown ?? false) || (_keyboard?.held?.isNotEmpty ?? false));

  /// 当前按在本节点上的指针数量。
  int get pointerCount {
    if (_Route.count == 0) return 0;
    var count = 0;
    for (final route in _Route.active) {
      if (route.down is PointerDownEvent && !route._ended && route._allowsRaw(this) && _belongs(route)) {
        count++;
      }
    }
    return count;
  }

  bool get _live => !_disposed && !_detached && !disabled;

  bool _belongs(_Route route) => route._entries?.containsKey(this) ?? route.hosts.contains(this);

  List<_Route> get _myRoutes => _Route.count == 0 ? const [] : _Route.active.where(_belongs).toList();

  Event get _e => _event ?? const Event();

  /// 同一帧内允许重新挂接，已销毁的宿主不能复用。
  void attach() {
    if (_disposed) throw StateError('EventEngin 已销毁');
    _detached = false;
  }

  int? get _viewId => switch (_render.owner?.rootNode) {
    RenderView root => root.flutterView.viewId,
    _ => null,
  };

  /// 同一视图内换父保留按压。帧尾仍未重挂或移到另一视图时，结清旧输入。
  void detach() {
    if (_disposed || _detached) return;
    _detached = true;
    final view = _viewId;
    RendererBinding.instance.addPostFrameCallback((_) {
      if (!_disposed && (_detached || view != _viewId)) cancel();
    });
  }

  /// 仅回答自身是否挡住后方；纯键盘和焦点声明不会占用空白命中。
  bool hitTestSelf(Offset position) =>
      _event?.behavior == HitTestBehavior.opaque && (_shape.pointer || _event?.cursor != null);

  /// 高频移动在路线入口判别一次，不对每层重复检查滚轮、悬停和触控板。
  PointerEventDetails? _dispatchMove(PointerMoveEvent input, PointerEventDetails? previous) {
    _position = input.position;
    final handler = _event?.onPointerMove;
    if (handler == null) return previous;
    final details = _snapshot(input, _position, input.delta, _Route.count == 1 ? 1 : pointerCount);
    if (previous != null) details._inherit(previous);
    if (_disposed) return details;
    final shape = _shape, revision = _revision;
    // 高频 Move 的详情类型固定，直接调用，不逐层判别取消、缩放和消费类型。
    details._source = this;
    try {
      handler(details);
    } catch (error, stack) {
      _report(error, stack);
    } finally {
      details._source = null;
      details._expire();
    }
    // 换形时，新声明从下一次移动起拖。
    if (revision != _revision && shape != _shape) {
      final route = _Route.byPointer(input.pointer);
      if (identical(route?.last, input)) route?._drags?.defer(this, input);
    }
    return details;
  }

  /// 其他原始输入按命中顺序传递；没有回调时不创建详情。
  PointerEventDetails? _dispatchRaw(PointerEvent input, PointerEventDetails? previous) {
    final down = input is PointerDownEvent;
    final EventHandler<PointerEventDetails>? handler;
    if (down || input is PointerUpEvent) {
      _position = input.position;
      handler = down ? _event?.onPointerDown : _event?.onPointerUp;
      if (handler == null) return previous;
    } else {
      _position = _pointerPosition(input);
      handler = switch (input) {
        PointerPanZoomStartEvent() => _event?.onPointerPanZoomStart,
        PointerPanZoomEndEvent() => _event?.onPointerPanZoomEnd,
        PointerHoverEvent() => _event?.onPointerHover,
        PointerSignalEvent() => _event?.onPointerSignal,
        _ => null,
      };
      if (handler == null && !(input is PointerPanZoomUpdateEvent && _event?.onPointerPanZoomUpdate != null)) {
        if (input is PointerCancelEvent) _invoke(_event?.onPointerCancel, input);
        if (input is PointerRemovedEvent) _cancelPointer(input, input.position, input.timeStamp);
        return previous;
      }
    }
    final details = _pointer(input, active: true);
    if (previous != null) {
      details._inherit(previous);
      if (previous._remaining != previous.delta) {
        details._remaining = previous._remaining;
        details._localRemaining = _localDelta(_position, previous._remaining, details._matrix);
      }
    }
    if (details is PanZoomEventDetails) {
      _invoke(_event?.onPointerPanZoomUpdate, details);
    } else if (down || input is PointerSignalEvent) {
      final outer = _active;
      _active = details;
      try {
        _invoke(handler, details);
      } finally {
        _active = outer;
      }
      if (down && (details.propagationStopped || details.focusPreserved)) _raw[input] = details;
    } else {
      _invoke(handler, details);
    }
    return details;
  }

  /// 设备移除或当前节点提前退出时，沿用原指针身份补发取消。
  void _cancelPointer(PointerEvent source, Offset position, Duration timeStamp) {
    final handler = _event?.onPointerCancel;
    if (handler == null) return;
    _invoke(handler, EventInput._cancel(source, position, timeStamp));
  }

  // MouseTracker 从外向内报告进入；同一输入只收集真正跨越边界的宿主。
  // 正常输入在首个 raw 回调前反向交付，静止鼠标的帧后重命中由微任务结算。
  static List<(EventEngin, PointerEnterEvent)>? _pendingEnters;

  /// 交付鼠标进入事件。
  void handlePointerEnter(PointerEnterEvent event) {
    final first = _pendingEnters?.first.$2;
    if (first != null && !identical(first.original ?? first, event.original ?? event)) _flushEnters();
    if (_pendingEnters == null) scheduleMicrotask(_flushEnters);
    (_pendingEnters ??= []).add((this, event));
  }

  static void _flushEnters() {
    final pending = _pendingEnters;
    if (pending == null) return;
    _pendingEnters = null;
    for (var i = pending.length - 1; i >= 0; i--) {
      final (host, event) = pending[i];
      if (host._live && host._render.attached) host._dispatchBoundary(host._event?.onPointerEnter, event);
    }
  }

  /// MouseTracker 按命中顺序报告离开，可直接由内向外派发。
  void handlePointerExit(PointerExitEvent event) {
    if (_pendingEnters != null) _flushEnters();
    _dispatchBoundary(_event?.onPointerExit, event);
  }

  // 仅阻止事件回调。每个渲染宿主仍然独立维护自己的悬停状态。
  void _dispatchBoundary(EventHandler<PointerEventDetails>? handler, PointerEvent event) {
    if (handler == null) return;
    final source = event.original ?? event;
    final previous = _raw[source];
    if (previous?.propagationStopped == true) return;
    final details = _pointer(event);
    if (previous?.defaultPrevented == true) details.preventDefault();
    _raw[source] = details;
    _invoke(handler, details);
  }

  static Offset _pointerPosition(PointerEvent input) => switch (input) {
    PointerPanZoomUpdateEvent() => input.position + input.pan,
    PointerPanZoomEndEvent() => _Route.byPointer(input.pointer)?._lastPosition ?? input.position,
    _ => input.position,
  };

  /// 当前输入沿已登记路线派发时，单指无需逐条查询归属；悬停、滚轮没有此前提。
  int _activeCount(PointerEvent input) {
    if (_Route.count != 1) return pointerCount;
    if (input is PointerDownEvent || input is PointerMoveEvent) return 1;
    return input is PointerHoverEvent || input is PointerSignalEvent ? pointerCount : 0;
  }

  PointerEventDetails _pointer(PointerEvent input, {bool active = false}) {
    final global = active ? _position : _pointerPosition(input);
    final count = active ? _activeCount(input) : pointerCount;
    if (input is PointerPanZoomUpdateEvent) return _snapshot(input, global, input.panDelta, count, input);
    final delta = input is PointerScrollEvent ? input.scrollDelta : input.delta;
    return _snapshot(input, global, delta, count);
  }

  /// 快照保留当前命中矩阵和内容原点，读取局部坐标时才变换。
  @pragma('vm:prefer-inline')
  PointerEventDetails _snapshot(
    PointerEvent input,
    Offset global,
    Offset delta,
    int count, [
    PointerPanZoomUpdateEvent? zoom,
  ]) {
    // MouseTracker 自带本次进入或上次离开的命中矩阵，不能借用按下路线的旧矩阵。
    final matrix = input.transform ?? _matrix;
    final lazy = matrix != null && _render.attached && (localPositionResolver == null || contentOrigin != null);
    final origin = lazy ? contentOrigin?.call() ?? Offset.zero : null;
    final local = lazy ? global : _local(global, matrix);
    final localDelta = lazy ? delta : _localDelta(global, delta, matrix);
    if (zoom != null) {
      return PanZoomEventDetails(
          originalEvent: zoom,
          globalPosition: global,
          localPosition: local,
          delta: delta,
          localDelta: localDelta,
          buttons: input.buttons,
          pointerCount: count,
        )
        .._matrix = matrix
        .._origin = origin;
    }
    return PointerEventDetails(
        originalEvent: input,
        globalPosition: global,
        localPosition: local,
        delta: delta,
        localDelta: localDelta,
        buttons: input.buttons,
        pointerCount: count,
      )
      .._matrix = matrix
      .._origin = origin;
  }

  /// 必须显式指定本笔命中矩阵，不能把无变换的输入误当成沿用宿主最近一次变换。
  Offset _local(Offset position, Matrix4? matrix, [PositionedEventDetails? details]) {
    if (!_render.attached) return details?.localPosition ?? position;
    if (matrix != null && details == null && (localPositionResolver == null || contentOrigin != null)) {
      final point = MatrixUtils.transformPoint(matrix, position);
      final origin = contentOrigin?.call();
      return origin == null || origin == Offset.zero ? point : point - origin;
    }
    return localPositionResolver?.call(_render, position, details) ?? _render.globalToLocal(position);
  }

  Offset _localDelta(Offset end, Offset delta, Matrix4? matrix) {
    if (delta == Offset.zero) return delta;
    if (matrix != null && (localPositionResolver == null || contentOrigin != null)) {
      return _transformDelta(matrix, end, delta);
    }
    return _local(end, matrix) - _local(end - delta, matrix);
  }

  /// 仿射变换直接作用于向量，透视变换必须取两个端点的差。
  static Offset _transformDelta(Matrix4 matrix, Offset end, Offset delta) {
    if (delta == Offset.zero) return delta;
    final m = matrix.storage;
    if (m[3] == 0 && m[7] == 0 && m[15] == 1) {
      if (m[0] == 1 && m[1] == 0 && m[4] == 0 && m[5] == 1) return delta;
      return Offset(m[0] * delta.dx + m[4] * delta.dy, m[1] * delta.dx + m[5] * delta.dy);
    }
    return MatrixUtils.transformPoint(matrix, end) - MatrixUtils.transformPoint(matrix, end - delta);
  }

  /// 不访问焦点的事件无需读取宿主的 FocusNode。
  EventFocusTarget? get _currentFocus =>
      _render is EventFocusHost && _render.attached && !disabled ? (_render as EventFocusHost).eventFocus : null;

  static void _report(Object error, StackTrace stack) =>
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'Event'));

  /// 直接调用业务处理器。普通详情只在同步范围内绑定宿主，取消回调沿用原始输入。
  void _invoke<T>(void Function(T)? handler, T details, {_ScaleState? scale}) {
    if (_disposed || handler == null) return;
    if (details is EventDetails) details._source = this;
    if (scale != null) (details as ScaleEventDetails)._group = scale;
    try {
      handler(details);
    } catch (error, stack) {
      _report(error, stack);
    } finally {
      if (details is EventDetails) details._source = null;
      if (details is MotionEventDetails) details._expire();
      if (scale != null) (details as ScaleEventDetails)._group = null;
    }
  }

  /// 保存指针请求焦点时的坐标。
  void rememberFocusPosition(Offset global, Offset local) {
    _position = global;
    _focusPosition = local;
  }

  /// 沿当前渲染祖先链派发焦点变化。
  void notifyFocusChanged(
    bool focused, {
    FocusReason reason = .programmatic,
    Offset? globalPosition,
    Offset? localPosition,
  }) => _notifyFocusChanged(focused, reason, globalPosition, localPosition);

  /// 转发键盘事件与激活键的按压状态。
  KeyEventDetails? notifyKeyEvent(KeyEvent event) => _notifyKeyEvent(event);

  /// 结束宿主跟踪的输入和反馈。
  void cancel() {
    final routes = _myRoutes;
    final revision = _revision;
    _endFeedback()?.call();
    _resetTaps();
    // 只结清当前这次反馈。通知 false 时业务可能已同步开始另一根指针。
    _release(null);
    _releaseKeys();
    DragPointerLock.release(_render);
    for (final route in routes) {
      route.leave(this, notify: revision == _revision);
    }
  }

  /// 释放宿主注册。
  void dispose() {
    if (_disposed || _disposing) return;
    _disposing = true;
    cancel();
    _disposed = true;
    if (identical(_hosts[_render], this)) _hosts[_render] = null;
    _retaining.remove(this);
    _event = null;
    _shape = EventShape.none;
    onTapChanged = null;
  }
}
