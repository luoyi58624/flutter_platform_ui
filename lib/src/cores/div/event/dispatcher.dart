import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../foucs/util.dart' show ElFocusReason;
import '../style/internal/benchmark_probe.dart';

import 'browser_context_menu.dart' if (dart.library.js_interop) 'browser_context_menu_web.dart';

import 'event.dart';

import 'drag_pointer_lock.dart';

import 'shape.dart';

part 'tap.dart';
part 'drag.dart';
part 'scale.dart';
part 'keyboard.dart';
part 'pointer_route.dart';
part 'ownership.dart';

/// 事件宿主提供的交互状态；派发器直接读取宿主，不另存禁用值。
abstract interface class EventDispatcherHost {
  /// 当前宿主是否禁用。
  bool get disabled;
}

/// 基于原始指针实现 ElEvent。
///
/// 一次按下命中的宿主由内向外组成一条 [_Route]。点击、连击、长按、拖拽和缩放都沿路线默认冒泡，
/// 回调调用 stopPropagation 即可截断外层；在按下阶段截断时，外层不再参与本次手势。
/// 路线只协调成员、原始输入与认领，三类手势分别由 [_RouteTaps]、[_RouteDrags]、[_RouteScales] 承担，按声明创建。
/// 路线以一个竞技场成员与 Flutter 手势协作：双指缩放预留触点，其余手势开始时认领指针，官方手势胜出时取消本路线。
class EventDispatcher {
  /// 为宿主注册事件入口。
  EventDispatcher(this._render) {
    _hosts[_render] = this;
    assert(() {
      BenchmarkProbe.eventDispatcherInstantiateCount++;
      return true;
    }());
  }

  static final _hosts = Expando<EventDispatcher>('ElEvent host');
  static final _raw = Expando<ElPointerEventDetails>('ElEvent input');
  static final _routes = <int, _Route>{};

  // 路线之外仍持有按压、连击或键盘状态的宿主；子树结清只需查它们和在途路线。
  static final _retaining = Set<EventDispatcher>.identity();

  final RenderBox _render;
  ElEvent? _event;

  // 当前声明的回调位图，与 [_event] 同步更新；候选筛选和换形比较都读它。
  EventShape _shape = EventShape.none;
  bool _disposed = false;
  bool _disposing = false;
  int _revision = 0;
  PointerEvent? _lastInput;
  Offset _position = Offset.zero;
  Offset? _focusPosition;

  // 能力状态只在实际输入时建立，宿主挂载和读取状态不会分配集合或计时器。
  _PressState? _pressState;
  _TapSequence? _tapSequence;
  _KeyboardState? _keyboard;
  _Drag? _drag;
  _ScaleState? _scaleState;

  int? get _pressed => _pressState?.pointer;
  bool get _scaling => _scaleState?.active ?? false;
  int get _tapCount => _tapSequence?.count ?? 1;
  set _deferred(VoidCallback? callback) => _tapSequence?.deferred = callback;

  /// 当前仍保留的交互状态，仅用于检查按需分配与清理。
  @visibleForTesting
  Set<String> get debugRetainedStates => {
    if (_pressState != null) 'press',
    if (_tapSequence != null) 'tapSequence',
    if (_keyboard != null) 'keyboard',
    if (_drag != null) 'drag',
    if (_scaleState != null) 'scale',
    if (_lastInput != null) 'input',
  };

  /// 向宿主同步按压样式。
  ValueChanged<bool>? onTapChanged;

  /// 特殊绘制宿主可调整事件的局部坐标。
  Offset Function(RenderBox, Offset, ElPositionedEventDetails?)? localPositionResolver;

  /// 宿主的点击边界（圆角、裁剪与变换），默认使用布局盒。
  bool Function(Offset global)? hitBoundsContainsGlobal;

  /// 获取对应 RenderBox 的事件入口。
  static EventDispatcher? of(RenderObject render) => _hosts[render];

  /// 结清关闭或禁用的子树里的事件。
  ///
  /// 空闲宿主的结清没有任何效果，这里只下钻到持有活动输入的分支，仍按子先于父的顺序结清。
  static void terminateActivePointerSequencesIn(RenderObject root) {
    final branch = Set<RenderObject>.identity();
    bool mark(RenderObject? node) {
      if (node == null) return false;
      if (identical(node, root) || branch.contains(node)) return true;
      if (!mark(node.parent)) return false;
      branch.add(node);
      return true;
    }

    var active = false;
    for (final host in _retaining) {
      active = mark(host._render) || active;
    }
    for (final route in _routes.values) {
      for (final host in route.hosts) {
        active = mark(host._render) || active;
      }
    }
    if (!active) return;
    void visit(RenderObject node) {
      assert(() {
        BenchmarkProbe.eventTerminateVisitCount++;
        return true;
      }());
      node.visitChildren((child) {
        if (branch.contains(child)) visit(child);
      });
      of(node)?.cancelAllPendingAtLastPosition();
    }

    visit(root);
  }

  /// 路线之外仍持有交互状态的宿主数量，仅用于检查登记与释放成对。
  @visibleForTesting
  static int get debugRetainingHostCount => _retaining.length;

  /// 状态全部释放后退出登记；分配处直接加入 [_retaining]。
  void _settle() {
    if (_pressState == null && _tapSequence == null && _keyboard == null) _retaining.remove(this);
  }

  /// 读取按下路径上对焦点默认动作的保留标记。
  static bool preservesFocus(PointerDownEvent input) => _raw[input.original ?? input]?.focusPreserved ?? false;

  /// Flutter 控件接管按压时，阻止后续 ElEvent 宿主登记手势并保留当前焦点。
  /// 已有节点停止传播时返回 false。
  static bool stopPointerDownPropagation(PointerDownEvent input) {
    final original = input.original ?? input;
    final previous = _raw[original];
    if (previous?.propagationStopped == true) return false;
    _raw[original] =
        (previous ??
              ElPointerEventDetails(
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
    for (final route in _routes.values.toList()) {
      route.cancel();
      route.close();
    }
  }

  /// 当前事件声明，闭包变化不影响进行中的手势。
  ElEvent? get event => _event;
  set event(ElEvent? value) {
    final old = _event;
    if (_disposed || _disposing || identical(old, value)) return;
    final revision = ++_revision;
    final was = _shape;
    final next = value?.shape ?? EventShape.none;
    final reshaped = old != null && value != null && was != next;
    final routes = _myRoutes;
    if (old != null && value != null && !(_sameTapSettings(old, value) && was.sameDiscrete(next))) {
      _resetTaps();
      for (final route in routes) {
        route._taps?.longPressTargets?.remove(this);
      }
    }
    if (value == null) {
      cancelAllPendingAtLastPosition();
    } else if (_drag case final drag? when reshaped) {
      // 回调结构变化：新声明接得住的拖拽继续；接不住或指针已在结束时，由旧回调取消。
      final accepted = drag.axis == null ? next.pan : next.acceptsDrag(drag.axis!);
      if (!accepted || drag.route._ended) _endDrag(drag.route.last, null);
    }
    if (revision != _revision || _disposed) return;
    if (_keyboard != null &&
        value != null &&
        (old?.keyboardActivation != value.keyboardActivation || (old?.onTap == null) != (value.onTap == null))) {
      // 策略或点击能力变更后需重新按下；替换闭包和监听原始按键不打断现有按压。
      _releaseKeys();
      if (revision != _revision || _disposed) return;
    }
    if (_keyboard?.repeats != null && value?.onKeyRepeat == null) {
      _keyboard!.repeats = null;
      _pruneKeyboard();
    }
    if (reshaped) {
      for (final route in routes) {
        if (route._ended) {
          route._taps
            ?..eligible.remove(this)
            ..pressed.remove(this);
          // 同步更换监听后不再派发旧 TapUp，按压也在退出时释放。
          if (_pressed == route.pointer) _release();
          if (revision != _revision || _disposed) return;
        }
        if (!was.sameScale(next) && (route._scales?.members.remove(this) ?? false)) {
          _scaleState?.points.remove(route.pointer);
          _endScale(route.last, null);
        }
        if (revision != _revision) return;
        if (route.down is PointerPanZoomStartEvent &&
            value.onPointerPanZoomStart == null &&
            value.onPointerPanZoomUpdate == null &&
            value.onPointerPanZoomEnd == null) {
          route.leave(this);
        }
        if (revision != _revision) return;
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
  static bool _sameTapSettings(ElEvent a, ElEvent b) =>
      (a.config?.doubleTapInterval ?? ElEvent.defaultConfig.doubleTapInterval) ==
          (b.config?.doubleTapInterval ?? ElEvent.defaultConfig.doubleTapInterval) &&
      (a.config?.ignoreDoubleTapDelay ?? ElEvent.defaultConfig.ignoreDoubleTapDelay) ==
          (b.config?.ignoreDoubleTapDelay ?? ElEvent.defaultConfig.ignoreDoubleTapDelay) &&
      (a.config?.longPressDelay ?? ElEvent.defaultConfig.longPressDelay) ==
          (b.config?.longPressDelay ?? ElEvent.defaultConfig.longPressDelay) &&
      setEquals(
        a.config?.longPressDevices ?? ElEvent.defaultConfig.longPressDevices,
        b.config?.longPressDevices ?? ElEvent.defaultConfig.longPressDevices,
      ) &&
      (a.config?.longPressCancelDistance ?? ElEvent.defaultConfig.longPressCancelDistance) ==
          (b.config?.longPressCancelDistance ?? ElEvent.defaultConfig.longPressCancelDistance) &&
      (a.config?.tapCancelDistance ?? ElEvent.defaultConfig.tapCancelDistance) ==
          (b.config?.tapCancelDistance ?? ElEvent.defaultConfig.tapCancelDistance);

  Duration get _doubleTapInterval =>
      _e.config?.doubleTapInterval ?? ElEvent.defaultConfig.doubleTapInterval ?? const Duration(milliseconds: 300);
  bool get _ignoreDoubleTapDelay =>
      _e.config?.ignoreDoubleTapDelay ?? ElEvent.defaultConfig.ignoreDoubleTapDelay ?? false;
  Duration get _longPressDelay =>
      _e.config?.longPressDelay ?? ElEvent.defaultConfig.longPressDelay ?? const Duration(milliseconds: 500);
  Set<PointerDeviceKind>? get _longPressDevices =>
      _e.config?.longPressDevices ?? ElEvent.defaultConfig.longPressDevices;
  double get _longPressCancelDistance =>
      _e.config?.longPressCancelDistance ?? ElEvent.defaultConfig.longPressCancelDistance ?? kTouchSlop;
  double? get _tapCancelDistance => _e.config?.tapCancelDistance ?? ElEvent.defaultConfig.tapCancelDistance;
  Duration get _delayTouchDown => _e.config?.delayTouchDown ?? ElEvent.defaultConfig.delayTouchDown ?? Duration.zero;
  Duration get _delayTouchUp =>
      _e.config?.delayTouchUp ?? ElEvent.defaultConfig.delayTouchUp ?? const Duration(milliseconds: 100);
  Duration get _keyRepeatInterval =>
      _e.config?.keyRepeatInterval ?? ElEvent.defaultConfig.keyRepeatInterval ?? const Duration(milliseconds: 100);
  double? get _dragStartDistance => _e.config?.dragStartDistance ?? ElEvent.defaultConfig.dragStartDistance;
  Set<PointerDeviceKind>? get _dragDevices => _e.config?.dragDevices ?? ElEvent.defaultConfig.dragDevices;

  /// 当前是否禁用；普通 RenderBox 宿主默认启用。
  bool get disabled => _render is EventDispatcherHost && (_render as EventDispatcherHost).disabled;

  /// 指针或键盘是否处于按压状态。
  bool get isTapPressed => (_pressState?.shown ?? false) || (_keyboard?.held?.isNotEmpty ?? false);

  /// 当前按在本节点上的指针数量。
  int get activePointerCount => _routes.values
      .where(
        (route) =>
            route.down is PointerDownEvent && !route._ended && route.hosts.contains(this) && route._allowsRaw(this),
      )
      .length;

  bool get _live => !_disposed && !disabled;

  List<_Route> get _myRoutes => _routes.values.where((route) => route.hosts.contains(this)).toList();

  ElEvent get _e => _event ?? const ElEvent();

  /// 刷新渲染宿主注册。
  void attach() => _hosts[_render] = this;

  /// 离树时结束输入，临时重挂沿用原宿主。
  void detach({bool preserveEvent = false}) {
    if (!preserveEvent) dispose();
  }

  /// 是否具有自身命中回调。
  bool hitTestSelf(Offset position) => _shape.isNotEmpty;

  /// 按 Flutter 命中顺序接收原始输入。
  void handleEvent(PointerEvent input, HitTestEntry entry) {
    if (_pendingEnters != null) _flushEnters();
    if (!_live) return;
    final original = input.original ?? input;
    if (_raw[original]?.propagationStopped == true) return;
    if (input is PointerDownEvent || input is PointerPanZoomStartEvent) {
      _Route.join(original, this);
      if (_routes[input.pointer]?.interceptRaw(this, input) == true) return;
    } else if (input is! PointerHoverEvent && input is! PointerSignalEvent) {
      final route = _routes[input.pointer];
      if (route == null || !route.hosts.contains(this)) return;
      route.last = input;
      if (route.interceptRaw(this, input)) return;
    }
    _dispatchRaw(input);
  }

  /// 交付一次真实命中输入；认领期间暂缓的祖先输入仍从这里结算。
  void _dispatchRaw(PointerEvent input) {
    if (!_live) return;
    final original = input.original ?? input;
    final previous = _raw[original];
    if (previous?.propagationStopped == true) return;
    // 只有路线内的输入需要身份比对，随路线结束清空；悬停与指针信号不保留事件对象。
    if (input is! PointerHoverEvent && input is! PointerSignalEvent) _lastInput = original;
    _position = _pointerPosition(input);
    // 取消通知逐节点送达，不写入共享的传播状态。
    if (input is PointerCancelEvent) return _call(_event?.onPointerCancel, input);
    if (input is PointerRemovedEvent) {
      return _cancelPointer(input, input.position, input.timeStamp);
    }
    if (input is PointerPanZoomUpdateEvent) {
      final handler = _event?.onPointerPanZoomUpdate;
      if (handler == null) return;
      final global = _position;
      final details = ElPanZoomEventDetails(
        originalEvent: input,
        globalPosition: global,
        localPosition: _local(global),
        buttons: input.buttons,
        pointerCount: activePointerCount,
        delta: input.panDelta,
        localDelta: _localDelta(global, input.panDelta),
      )..resolveLocalDelta((value) => _localDelta(global, value));
      _prepareRaw(original, details, previous);
      return _invoke(handler, details);
    }
    var details = previous;
    // 没有原始事件监听时只更新输入位置，点击节点不为每次 Move 构建无用详情与坐标闭包。
    final handler = switch (input) {
      PointerDownEvent() => _event?.onPointerDown,
      PointerMoveEvent() => _event?.onPointerMove,
      PointerUpEvent() => _event?.onPointerUp,
      PointerPanZoomStartEvent() => _event?.onPointerPanZoomStart,
      PointerPanZoomEndEvent() => _event?.onPointerPanZoomEnd,
      PointerHoverEvent() => _event?.onPointerHover,
      PointerSignalEvent() => _event?.onPointerSignal,
      _ => null,
    };
    if (handler != null) {
      details = _pointer(input, position: _position);
      _prepareRaw(original, details, previous);
      final revision = _revision;
      final shape = _shape;
      _invoke(handler, details);
      // 移动回调中换了监听，本次移动仍归旧声明，新声明从下一次移动起拖。
      if (input is PointerMoveEvent && revision != _revision && shape != _shape) {
        final drags = _routes[input.pointer]?._drags;
        if (drags != null && drags.candidates.contains(this)) (drags.deferMoves ??= {})[this] = original;
      }
    }
    if (input is PointerSignalEvent &&
        details != null &&
        (details.defaultPrevented || details.delta != Offset.zero && details.remainingDelta == Offset.zero)) {
      GestureBinding.instance.pointerSignalResolver.register(
        input,
        (event) => event.respond(allowPlatformDefault: false),
      );
    }
  }

  void _prepareRaw(PointerEvent original, ElPointerEventDetails details, ElPointerEventDetails? previous) {
    if (previous != null) {
      if (previous.defaultPrevented) details.preventDefault();
      if (previous.focusPreserved) details.preserveFocus();
      if (original is! PointerMoveEvent) {
        details.remainingDelta = previous.remainingDelta;
        details.remainingLocalDelta = _localDelta(_position, previous.remainingDelta);
      }
    }
    _raw[original] = details;
  }

  /// 设备移除或当前节点提前退出时，沿用原指针身份补发取消。
  void _cancelPointer(PointerEvent source, Offset position, Duration timeStamp) {
    final handler = _event?.onPointerCancel;
    if (handler == null) return;
    _call(
      handler,
      PointerCancelEvent(
        pointer: source.pointer,
        device: source.device,
        kind: source.kind,
        position: position,
        timeStamp: timeStamp,
        viewId: source.viewId,
      ),
    );
  }

  // MouseTracker 从外向内报告进入；同一输入只收集真正跨越边界的宿主。
  // 正常输入在首个 raw 回调前反向交付，静止鼠标的帧后重命中由微任务结算。
  static List<(EventDispatcher, PointerEnterEvent)>? _pendingEnters;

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
  void _dispatchBoundary(ElEventHandler<ElPointerEventDetails>? handler, PointerEvent event) {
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
    PointerPanZoomEndEvent() => _routes[input.pointer]?._lastPosition ?? input.position,
    _ => input.position,
  };

  ElPointerEventDetails _pointer(PointerEvent input, {Offset? position}) {
    final global = position ?? _pointerPosition(input);
    final delta = input is PointerScrollEvent ? input.scrollDelta : input.delta;
    return ElPointerEventDetails(
      originalEvent: input,
      globalPosition: global,
      localPosition: _local(global),
      delta: delta,
      localDelta: _localDelta(global, delta),
      buttons: input.buttons,
      pointerCount: activePointerCount,
    )..resolveLocalDelta((value) => _localDelta(global, value));
  }

  Offset _local(Offset position, [ElPositionedEventDetails? details]) {
    if (!_render.attached) return details?.localPosition ?? position;
    return localPositionResolver?.call(_render, position, details) ?? _render.globalToLocal(position);
  }

  Offset _localDelta(Offset end, Offset delta) =>
      delta == Offset.zero ? Offset.zero : _local(end) - _local(end - delta);

  void _invoke<T extends ElEventDetails>(ElEventHandler<T>? handler, T details, {_ScaleState? scale}) {
    if (_disposed || handler == null) return;
    if (details is ElGestureDetails) _bindOwnership(details, scale);
    // 冒泡会复用事件，焦点只属于正在执行回调的宿主。
    if (_render is EventFocusHost && _render.attached && !disabled) {
      details.bindFocus((_render as EventFocusHost).eventFocus);
    }
    try {
      _call(handler, details);
    } finally {
      details.bindFocus(null);
    }
  }

  /// 取消回调直接使用 Flutter 输入，和普通回调共享异常隔离。
  void _call<T>(void Function(T)? handler, T event) {
    if (_disposed || handler == null) return;
    try {
      handler(event);
    } catch (error, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: error, stack: stack, library: 'ElEvent'));
    }
  }

  /// 保存指针请求焦点时的坐标。
  void rememberFocusPosition(Offset global, Offset local) => _rememberFocusPosition(global, local);

  /// 沿当前渲染祖先链派发焦点变化。
  void notifyFocusChanged(
    bool focused, {
    ElFocusReason reason = .programmatic,
    Offset? globalPosition,
    Offset? localPosition,
  }) => _notifyFocusChanged(focused, reason: reason, globalPosition: globalPosition, localPosition: localPosition);

  /// 转发键盘事件与激活键的按压状态。
  ElKeyEventDetails? notifyKeyEvent(KeyEvent event) => _notifyKeyEvent(event);

  /// 结束宿主跟踪的输入和反馈。
  void cancelAllPendingAtLastPosition() {
    final routes = _myRoutes;
    final revision = _revision;
    _resetTaps();
    _release();
    _pressState?.holdTimer?.cancel();
    _show(false);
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
    cancelAllPendingAtLastPosition();
    _disposed = true;
    if (identical(_hosts[_render], this)) _hosts[_render] = null;
    _retaining.remove(this);
    _event = null;
    _shape = EventShape.none;
    _lastInput = null;
    onTapChanged = null;
  }
}
