import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/gestures.dart'
    show
        Drag,
        GestureBinding,
        PointerDeviceKind,
        PointerScrollEvent,
        PointerScrollInertiaCancelEvent,
        PointerSignalEvent;
import 'package:flutter/services.dart' show HardwareKeyboard;

import '../../../flutter_widgets.dart';
import '../div/event/engin.dart' show EventEngin, EventInput;
import 'internal/drag_relay.dart' show RelayDrag;
import 'internal/smooth_pointer_scroll.dart' show SmoothPointerScrollController;
import 'nested/chain.dart' show NestedScrollParent, NestedScrollChain, NestedScrollNode;
import 'nested/delta_source.dart' show ScrollDeltaSource;
import 'nested/scroll.dart' show nestedScrollNodeOf;

/// Scroll 的滚动位置：只在官方的拖动、松手、惯性三个入口上加逻辑，其余沿用官方实现。
///
/// - 拖动开始时决定这次手势归谁（同轴嵌套接力）。
/// - 拖动和惯性的每段位移按「协作方 pre → 正文 → 协作方 post」分配。
/// - 松手时协作方先分走速度。
///
/// 协作链统一使用手指方向的位移，正值表示内容向起点方向回退，与像素增长方向相反。
final class ScrollHostPosition extends ScrollPositionWithSingleContext {
  /// 创建由 Scroll 内部控制器使用的滚动位置。
  ScrollHostPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  /// 当前拖动及其惯性使用的协作链；没有协作方时为 null，全部走官方路径。
  NestedScrollChain? _chain;
  bool _disposed = false;
  bool _endingByRelease = false;
  bool _rawPointerCanceled = false;
  _OwnDrag? _ownDrag;
  Offset? _pointerOrigin;

  late final _smooth = SmoothPointerScrollController.isSupported ? SmoothPointerScrollController(this) : null;
  PointerScrollEvent? _wheelEvent;
  bool _dispatchingSmooth = false;

  /// 选择滚轮接收者，连续输入停顿满 500ms 才允许换层。
  ///
  /// 独立输入域直接处理当前回调的余额，由 binding 统一应答；普通宿主仍走平台仲裁。
  bool handlePointerSignal(PointerSignalEvent event) {
    if (_disposed || !hasPixels || !hasContentDimensions) return false;
    final direct = EventEngin.ownsView(event.viewId);
    final details = direct ? EventInput.activeSignal(event) : null;
    if (direct && (details == null || details.defaultPrevented)) return false;
    if (details != null && event is PointerScrollInertiaCancelEvent) {
      cancelPointerScroll();
      details.preventDefault();
      return true;
    }
    if (event is! PointerScrollEvent) return false;
    final input = _pointerScrollInput(event, details?.remainingDelta ?? event.scrollDelta);
    if (input.delta == 0 || !input.delta.isFinite) return false;
    final key = (direct ? event.viewId : null, direct ? event.device : null, input.axis);
    final owner = _WheelScrollChain.ownerAt(this, event, key);
    final target = owner ?? this;
    final amount = axisDirectionIsReversed(target.axisDirection) ? -input.delta : input.delta;
    if (details != null) {
      final canMove = target._canConsumePointerScroll(amount);
      if (!canMove && owner == null) return false;
      _WheelScrollChain.claim(target, event, key);
      if (canMove) {
        details.consumePrimaryDelta(input.axis, input.delta);
        target._applyWheel(event, amount);
      } else {
        // 锁内撞边只截留本格，不伪造正文位移。
        details.preventDefault();
        details.stopPropagation();
      }
      return true;
    }
    if (owner == null && !target._canConsumePointerScroll(amount)) return false;
    GestureBinding.instance.pointerSignalResolver.register(event, (signal) {
      if (signal is! PointerScrollEvent || target._disposed) return;
      _WheelScrollChain.claim(target, signal, key);
      signal.respond(allowPlatformDefault: false);
      if (target._canConsumePointerScroll(amount)) target._applyWheel(signal, amount);
    });
    return true;
  }

  void _applyWheel(PointerScrollEvent event, double amount) {
    _wheelEvent = event;
    try {
      pointerScroll(amount);
    } finally {
      _wheelEvent = null;
    }
  }

  /// 停止进行中的平滑滚轮动画，例如收到触控板惯性取消信号。
  void cancelPointerScroll() {
    _smooth?.reset();
    if (hasPixels) pointerScroll(0);
  }

  // 和 Scrollable 保持一致，单个列表的行为优先于环境配置。
  ScrollBehavior? get _behavior {
    final host = context;
    return host is ScrollableState && host.mounted
        ? host.widget.scrollBehavior ?? ScrollConfiguration.of(host.context)
        : null;
  }

  ({Axis axis, double delta}) _pointerScrollInput(PointerScrollEvent event, Offset remaining) {
    final behavior = _behavior;
    final flip =
        event.kind == PointerDeviceKind.mouse &&
        (behavior?.pointerAxisModifiers.any(HardwareKeyboard.instance.logicalKeysPressed.contains) ?? false);
    final inputAxis = flip ? flipAxis(axis) : axis;
    final delta = inputAxis == Axis.vertical ? remaining.dy : remaining.dx;
    return (axis: inputAxis, delta: delta);
  }

  bool _canConsumePointerScroll(double delta) {
    if (_disposed || !hasPixels || !hasContentDimensions || !physics.shouldAcceptUserOffset(this)) return false;
    // 优先折叠的页头在正文边界仍有独立的折叠行程，必须先于正文认领滚轮。
    if (_buildChain()?.canPreScroll(delta, .pointerScroll) ?? false) return true;
    return _smooth?.canConsumeDelta(delta) ??
        ((pixels + delta).clamp(minScrollExtent, maxScrollExtent) - pixels).abs() > precisionErrorTolerance;
  }

  bool _containsPointer(Offset point) {
    final host = context;
    if (_disposed || host is! ScrollableState || !host.mounted || !identical(host.position, this)) return false;
    final box = host.notificationContext?.findRenderObject();
    return box is RenderBox &&
        box.attached &&
        box.hasSize &&
        (Offset.zero & box.size).contains(box.globalToLocal(point));
  }

  bool _isAncestorOf(ScrollHostPosition other) {
    var ancestor = other._hostContext?.findAncestorStateOfType<ScrollableState>();
    while (ancestor != null) {
      if (identical(ancestor, context)) return true;
      ancestor = ancestor.context.findAncestorStateOfType<ScrollableState>();
    }
    return false;
  }

  @override
  void pointerScroll(double delta) {
    final event = _wheelEvent;
    final smooth = _smooth;
    if (event != null && !_dispatchingSmooth) {
      // 一笔原始滚轮事件先让协作页头抽走行程，余量再使用平滑滚轮；
      // 平滑器内部的同步直滚不会第二次调用协作链。
      delta -= _buildChain()?.preScroll(delta, .pointerScroll) ?? 0.0;
      if (delta.abs() <= precisionErrorTolerance) return;
    }
    if (event != null && smooth != null && !_dispatchingSmooth) {
      // 触控板的直滚会再调用 pointerScroll；避免再次进入平滑编排。
      _dispatchingSmooth = true;
      try {
        smooth.applyPointerScroll(event, delta);
      } finally {
        _dispatchingSmooth = false;
      }
      return;
    }
    if (!_dispatchingSmooth) smooth?.reset();
    super.pointerScroll(delta);
  }

  /// 新的物理按压开始，重置上一序列的取消标记。
  void resetRawPointerCancellation() {
    _rawPointerCanceled = false;
    _smooth?.reset();
  }

  /// 记录原始按下点，起拖时据此确定接力方向。
  void setRawPointerOrigin(Offset? position) => _pointerOrigin = position;

  /// 已起拖的识别器收到 PointerCancel 后仍可能带速度调用 onEnd，先记录取消原因。
  void markRawPointerCanceled() => _rawPointerCanceled = true;

  /// 当前是否由官方真实 Drag 活动驱动，供刷新物理检查输入来源。
  bool get isDirectDrag => activity is DragScrollActivity;

  /// 视口内部登记的边界协作方，例如下拉刷新器。
  final _edgeParticipants = <NestedScrollNode>[];

  /// 是否有边界协作方；有的话内容不足一屏也要接受拖动。
  bool get hasEdgeParticipants => _edgeParticipants.isNotEmpty;

  /// 登记一个边界协作方，下一次拖动开始时生效。
  ///
  /// 它排在协作链最外侧：折叠头等其他协作方都走不动了才轮到它消费越界位移，
  /// 反向移动时它最先回收。
  void addEdgeParticipant(NestedScrollParent parent) => _edgeParticipants.add(NestedScrollNode(parent: parent));

  /// 注销边界协作方；进行中的手势不再回调它。
  void removeEdgeParticipant(NestedScrollParent parent) {
    final index = _edgeParticipants.indexWhere((node) => identical(node.parent, parent));
    if (index >= 0) _edgeParticipants.removeAt(index).detached = true;
  }

  NestedScrollChain? _buildChain() {
    final host = _hostContext;
    return NestedScrollChain.fromNode(
      host == null ? null : nestedScrollNodeOf(host),
      axis: axis,
      outermost: _edgeParticipants,
    );
  }

  BuildContext? get _hostContext {
    final host = context;
    return host is ScrollableState && host.mounted ? host.context : null;
  }

  // ───────────────────────── 拖动归属 ─────────────────────────

  // 用起拖位置与按下点之差选层，避免第一笔 update 已反向时选错接收者。
  // 选层规则与分页共用：起手贴边时交给第一个仍有行程的同轴祖先，途中撞边不换层。
  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    // 官方 RawScrollbar 在 drag() 返回前要求已释放 ThumbPress 时取得的 hold。
    // 内容拖动仍待第一段 delta 判定接力归属，但不能让 HoldScrollActivity 一直占着位置。
    if (activity is HoldScrollActivity) goIdle();
    final moved = _pointerOrigin == null ? Offset.zero : details.globalPosition - _pointerOrigin!;
    _pointerOrigin = null;
    return RelayDrag(
      origin: this,
      host: () => _hostContext,
      alive: () => !_disposed,
      start: details,
      onCancelled: dragCancelCallback,
      openOwn: _openOwnDrag,
      onPassed: _releaseHold,
      moved: axis == Axis.horizontal ? moved.dx : moved.dy,
    );
  }

  /// 本层接收这次拖动：开始官方 Drag 并建立协作链。
  Drag _openOwnDrag(DragStartDetails start, VoidCallback onCancelled) {
    final drag = _OwnDrag(this, onCancelled);
    drag._drag = super.drag(start, drag._close);
    _ownDrag = drag;
    _chain = _buildChain();
    _chain?.start(this, .touchDrag);
    return drag;
  }

  /// 结束按下时留下的 hold；本层不参与本次拖动时回到静止或回弹。
  void _releaseHold() {
    if (!_disposed && hasPixels && activity is HoldScrollActivity) goBallistic(0);
  }

  // ───────────────────────── 位移分配 ─────────────────────────

  /// 把一段手指方向的位移交给协作链，返回留给正文的量。
  double _split(double delta, ScrollDeltaSource source) {
    final chain = _chain;
    if (chain == null || delta == 0) return delta;
    var rest = delta - chain.preScroll(delta, source);
    // 正文范围内走不完的部分先问协作方，仍有剩余才成为正文自己的越界量。
    final room = math.max(0.0, rest > 0 ? pixels - minScrollExtent : maxScrollExtent - pixels);
    if (rest.abs() > room) rest -= chain.postScroll(rest - rest.sign * room, source);
    return rest;
  }

  @override
  void applyUserOffset(double delta) {
    final rest = _split(delta, .touchDrag);
    if (rest != 0) super.applyUserOffset(rest);
  }

  // ───────────────────────── 松手与惯性 ─────────────────────────

  @override
  void goBallistic(double velocity) {
    final chain = _chain;
    if (chain == null) {
      super.goBallistic(velocity);
      return;
    }
    // PointerCancel 后的 Drag.end 与直接 Drag.cancel 都在这里结算一次。
    // 只有真实松手才向协作方交接速度；取消时保留 Flutter 传给正文的惯性。
    if (activity is DragScrollActivity) {
      if (_endingByRelease && !_rawPointerCanceled) {
        velocity = -chain.preFling(-velocity);
      } else {
        chain.cancel();
      }
    }
    var simulation = physics.createBallisticSimulation(this, velocity);
    if (simulation == null && velocity.abs() > physics.toleranceFor(this).velocity && !outOfRange) {
      // 正文在边界时官方 Clamping 不会启动弹道，但折叠头等协作方可能仍有行程。
      // 只在协作链存在且有有效速度时使用虚拟位置采样，实际像素仍服从正文边界。
      simulation = ClampingScrollSimulation(
        position: pixels,
        velocity: velocity,
        tolerance: physics.toleranceFor(this),
      );
    }
    if (simulation == null) {
      goIdle();
    } else {
      beginActivity(_ChainBallisticActivity(this, simulation, context.vsync, shouldIgnorePointer));
    }
  }

  @override
  void beginActivity(ScrollActivity? newActivity) {
    final wasDragging = activity is DragScrollActivity;
    super.beginActivity(newActivity);
    if (newActivity == null) return;
    // 松手、取消、被新命令接管都算拖动结束；链只在随后的惯性里继续使用。
    if (wasDragging) _chain?.end();
    if (newActivity is! DragScrollActivity && newActivity is! _ChainBallisticActivity) _chain = null;
  }

  @override
  void absorb(ScrollPosition other) {
    super.absorb(other);
    if (other is ScrollHostPosition) {
      _chain = other._chain;
      // 官方会将进行中的 Drag 迁到新位置，同步迁移它的代理与指针状态。
      _pointerOrigin = other._pointerOrigin;
      _rawPointerCanceled = other._rawPointerCanceled;
      _ownDrag = other._ownDrag;
      _ownDrag?._position = this;
      other._ownDrag = null;
      _WheelScrollChain.replace(other, this);
    }
  }

  @override
  void dispose() {
    _WheelScrollChain.release(this);
    _disposed = true;
    _smooth?.dispose();
    super.dispose();
  }
}

/// 独立输入按视图、设备和原始输入轴隔离；未接管的宿主沿用原来的单轴锁。
typedef _WheelKey = (int? view, int? device, Axis axis);

final class _WheelScrollChain {
  static final _states = <_WheelKey, _WheelScrollClaim>{};

  static ScrollHostPosition? ownerAt(ScrollHostPosition querier, PointerScrollEvent event, _WheelKey key) {
    final state = _states[key];
    if (state == null || state.timer == null) return null;
    final owner = state.owner;
    final related = identical(owner, querier) || owner._isAncestorOf(querier) || querier._isAncestorOf(owner);
    if (!owner._containsPointer(event.position) ||
        !owner.physics.shouldAcceptUserOffset(owner) ||
        (!related && (event.position - state.startPosition).distanceSquared >= 100)) {
      _states.remove(key)?.timer?.cancel();
      owner._smooth?.reset();
      return null;
    }
    return owner;
  }

  static void claim(ScrollHostPosition owner, PointerScrollEvent event, _WheelKey key) {
    final state = _states.putIfAbsent(key, () => _WheelScrollClaim(owner, event.position));
    if (!identical(state.owner, owner)) {
      state.owner._smooth?.reset();
      state
        ..owner = owner
        ..startPosition = event.position;
    }
    state.timer?.cancel();
    // 过期不打断长动画。独立设备的键立即移除，避免暂时接入的设备滞留视图和位置。
    state.timer = Timer(const Duration(milliseconds: 500), () {
      state.timer = null;
      if (key.$1 != null) _states.remove(key);
    });
  }

  static void replace(ScrollHostPosition previous, ScrollHostPosition next) {
    for (final state in _states.values) {
      if (identical(state.owner, previous)) state.owner = next;
    }
  }

  static void release(ScrollHostPosition owner) {
    _states.removeWhere((_, state) {
      if (!identical(state.owner, owner)) return false;
      state.timer?.cancel();
      return true;
    });
  }
}

final class _WheelScrollClaim {
  _WheelScrollClaim(this.owner, this.startPosition);

  ScrollHostPosition owner;
  Offset startPosition;
  Timer? timer;
}

/// Scroll 固定叠在调用方物理之上的一层：有边界协作方时，内容不足一屏也接受拖动。
///
/// 官方物理在内容不足一屏时会关闭拖动识别，刷新就无法从短列表拉出；
/// 调用方显式禁止用户滚动（NeverScrollableScrollPhysics）时仍然尊重。
final class ScrollHostPhysics extends ScrollPhysics {
  /// 创建叠加层，[parent] 是调用方或环境提供的物理。
  const ScrollHostPhysics({super.parent});

  @override
  ScrollHostPhysics applyTo(ScrollPhysics? ancestor) => ScrollHostPhysics(parent: buildParent(ancestor));

  // allowUserScrolling 不会沿 parent 传递，需要自己走一遍物理链。
  bool get _userCanScroll {
    for (var physics = parent; physics != null; physics = physics.parent) {
      if (!physics.allowUserScrolling) return false;
    }
    return true;
  }

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) {
    if (position is ScrollHostPosition && position.hasEdgeParticipants && _userCanScroll) return true;
    return super.shouldAcceptUserOffset(position);
  }
}

/// 逐帧把惯性位移交给协作链的惯性活动。
///
/// 模拟由物理在起飞时按真实位置创建；协作方消费位移后，真实像素会落后于模拟位置，
/// 所以这里按帧差推进。Bouncing 这类自带边界的模拟在这种情况下仍按起飞时的位置判断边界。
final class _ChainBallisticActivity extends BallisticScrollActivity {
  _ChainBallisticActivity(ScrollHostPosition super.delegate, super.simulation, super.vsync, super.shouldIgnorePointer)
    : _last = delegate.pixels;

  double _last;

  @override
  bool applyMoveTo(double value) {
    final delta = _last - value;
    _last = value;
    final position = delegate as ScrollHostPosition;
    final rest = position._split(delta, .fling);
    return rest == 0 || position.setPixels(position.pixels - rest).abs() < precisionErrorTolerance;
  }
}

/// 转发官方 Drag，在滚动位置上区分正常松手和取消。
final class _OwnDrag implements Drag {
  _OwnDrag(this._position, this._onCancelled);

  ScrollHostPosition _position;
  final VoidCallback _onCancelled;
  Drag? _drag;

  @override
  void update(DragUpdateDetails details) => _drag?.update(details);

  // 官方 Drag 也可能被 jumpTo、其它活动或卸载直接终止。
  void _close() {
    _drag = null;
    _position._ownDrag = null;
    _onCancelled();
  }

  @override
  void end(DragEndDetails details) {
    _position._endingByRelease = true;
    try {
      _drag?.end(details);
    } finally {
      _position._endingByRelease = false;
    }
  }

  @override
  void cancel() => _drag?.cancel();
}

/// 将外部 ScrollController 连接到官方 Scrollable 的同一个真实位置，位置类型固定为 [ScrollHostPosition]。
final class ScrollHostController extends ScrollController {
  ScrollController? _user;

  /// 首指按下或最后一指离开时，同步起拖方向和真实取消状态。
  void updatePointerOrigin(Offset? origin, {bool cancelled = false}) {
    for (final position in positions) {
      if (position is! ScrollHostPosition) continue;
      if (origin != null) position.resetRawPointerCancellation();
      position.setRawPointerOrigin(origin);
      if (cancelled) position.markRawPointerCanceled();
    }
  }

  /// 把已创建的位置同步挂到调用方控制器，更换控制器不重建位置。
  void bind(ScrollController? next) {
    final previous = _user;
    if (identical(previous, next)) return;
    _user = next;
    for (final position in positions) {
      previous?.detach(position);
      next?.attach(position);
    }
  }

  @override
  ScrollPosition createScrollPosition(ScrollPhysics physics, ScrollContext context, ScrollPosition? oldPosition) {
    final user = _user;
    return ScrollHostPosition(
      physics: physics,
      context: context,
      initialPixels: user?.initialScrollOffset ?? 0,
      keepScrollOffset: user?.keepScrollOffset ?? true,
      oldPosition: oldPosition,
      debugLabel: user?.debugLabel,
    );
  }

  @override
  void attach(ScrollPosition position) {
    super.attach(position);
    _user?.attach(position);
  }

  @override
  void detach(ScrollPosition position) {
    _user?.detach(position);
    super.detach(position);
  }
}
