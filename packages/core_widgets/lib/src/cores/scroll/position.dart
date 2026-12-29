import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, precisionErrorTolerance, internal;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart' show FrictionSimulation, ScrollSpringSimulation, Simulation, SpringDescription;
import 'package:flutter/rendering.dart' show BoxHitTestResult, RenderAbstractViewport, RenderClipRect, RevealedOffset;
import 'package:flutter/scheduler.dart' show Ticker, SchedulerBinding;
import 'package:flutter/services.dart' show HardwareKeyboard;

import '../../../flutter_widgets.dart';
import '../../events/event.dart' show Event;
import '../div/event/engin.dart' show DragEventDetails, EventEngin, EventInput, PointerEventDetails, KeyEventDetails;
import 'nested/chain.dart' show NestedScrollParent, NestedScrollChain, NestedScrollNode;
import 'nested/delta_source.dart' show ScrollDeltaSource;
import 'nested/scroll.dart' show nestedScrollNodeOf;
import 'physics/physics.dart';
import 'scroll.dart' show Scroll, ScrollState, ScrollInternals;

part 'internal/input.dart';
part 'internal/smooth_pointer_scroll.dart';
part 'physics/motion.dart';
part 'internal/overscroll.dart';

/// 当前活动，任意时刻只有一个写入者。
enum _ScrollMotion {
  /// 没有正在进行的滚动。
  idle,

  /// 正在拖动内容。
  drag,

  /// 松手后的惯性、回弹或分页吸附。
  fling,

  /// 控制器主动定位。
  driven,

  /// 连续滚轮输入正在平滑移动内容。
  wheel,

  /// 正在拖动滚动条滑块。
  thumb,
}

/// 选区、编辑器与拖放共用的滚动视口能力。
abstract interface class ScrollViewport implements RenderBox, RenderAbstractViewport {
  /// 当前滚动位置。
  ScrollHostPosition get position;

  /// 滚动偏移变更的稳定监听通道，长期监听必须挂这里而不是 `position.addListener`。
  Listenable get scrollOffsetListenable;

  /// 滚动主轴。
  Axis get axis;

  /// 滚动方向。
  AxisDirection get axisDirection;

  /// 正文可滚动区域的本地矩形。
  Rect get contentViewportRect;

  /// 选区拖动期间把命中的滚轮信号交给本视口滚动。
  bool dispatchSelectionPointerSignal(PointerSignalEvent event);

  /// 选区自动滚动：按滚动位置方向的增量滚动（调用方已处理反向轴），返回实际移动的像素。
  double applySelectionAutoScrollDelta(double delta);

  /// 内容区拖拽滚动认领的 pointer 种类。
  Set<PointerDeviceKind> get effectiveContentDragDevices;
}

/// 视口负责提交范围，拖动、惯性、滚轮和显式命令共用同一像素出口。
abstract base class ScrollHostPosition.internal(
  final ScrollState state,
  var double _pixels,

  /// 沿内容前进的方向，已经考虑反转与阅读方向。
  var AxisDirection axisDirection,
) extends ChangeNotifier {
  BuildContext get context => state.context;

  /// 物理算法只接收当前轴的只读快照，不获得修改宿主的能力。
  FixedScrollMetrics get metrics => .new(
    minScrollExtent: minScrollExtent,
    maxScrollExtent: maxScrollExtent,
    pixels: pixels,
    viewportDimension: viewportDimension,
    axisDirection: axisDirection,
    devicePixelRatio: devicePixelRatio,
  );

  /// 供惯性、刷新和滚轮动画使用的宿主时钟。
  @internal
  TickerProvider get vsync => state;

  /// 本位置对应的水平轴或垂直轴。
  Axis get axis => axisDirectionToAxis(axisDirection);

  /// 所在视图的设备像素比，用于计算物理像素的容差。
  // 拖动中卸载时也需要完成取消与回弹判断，此时不能再通过 context 访问祖先。
  late double devicePixelRatio;

  /// 主轴方向是否朝上或朝左。
  bool get reversed => axisDirectionIsReversed(axisDirection);

  /// 当前轴实际采用的物理实现。先取组件的 physics，再取 Components.scrollPhysics。
  late ScrollPhysics physics;
  late ScrollBehavior _behavior;
  _Stretch? _stretch;

  // 主轴专属配置直接读当前宿主，避免自由平移时副轴也参与贴尾和语义计数。
  bool get _main => this == state.position;
  int? get semanticChildCount => _main ? state.widget.semanticChildCount : null;
  bool get _pinToEnd => _main && state.widget.pinToEnd;

  /// 后代请求显示自己时是否允许视口自动移动。分页默认为 false。
  @internal
  bool allowImplicitScrolling = true;

  /// 松手后用当前偏移和速度计算目标偏移。未指定时自由滑行。
  @internal
  double Function(double pixels, double velocity)? snap;

  /// 从停止到运动、从运动到停止时通知。拖动接续惯性时仍为 true。
  final isScrollingNotifier = ValueNotifier<bool>(false);

  bool _disposed = false;

  /// 未提交范围时为 null。布局、状态读取和通知使用同一份尺寸。
  ({double viewport, double min, double max})? _range;
  ({double viewport, double min, double max})? get range => _range;
  bool get hasDimensions => _range != null;
  bool get alive => !_disposed && state.mounted;

  /// 已计入本轴坐标的刷新占位。换布局时与候选偏移一起保留，不能重复累加。
  double refreshGap = 0;

  double get viewportDimension => _range?.viewport ?? 0;
  double get minScrollExtent => _range?.min ?? 0;
  double get maxScrollExtent => _range?.max ?? 0;
  double get pixels => _pixels;

  /// 到起点还可滚动的距离，最小为零。
  double get extentBefore => math.max(0, pixels - minScrollExtent);

  /// 到终点还可滚动的距离，最小为零。
  double get extentAfter => math.max(0, maxScrollExtent - pixels);

  /// 是否越过任一边界。
  bool get outOfRange => pixels < minScrollExtent || pixels > maxScrollExtent;

  /// 是否已经到达或越过起点或终点。
  bool get atEdge => pixels <= minScrollExtent || pixels >= maxScrollExtent;

  /// 是否能接收用户输入。除内容尺寸外，还考虑锁定、刷新和嵌套协作。
  bool get acceptsInput =>
      alive &&
      physics.allowUserScrolling &&
      hasDimensions &&
      (maxScrollExtent > minScrollExtent ||
          _main && state.widget.primary == true ||
          physics.alwaysScrollable ||
          _edge != null ||
          _nested != null);
  _ScrollMotion _motion = .idle;
  bool _dragBlocksHits = false;

  /// 虚拟段按当前输入方式保留不同长度的滚动缓存。
  bool get isFlinging => _motion == .fling;
  bool get isWheeling => _motion == .wheel;
  bool get isDriven => _motion == .driven;

  /// 拖动滑块会中断其它写入者，结束时释放指针捕获。
  void beginThumb(VoidCallback onStop) => _begin(.thumb, onStop: onStop);

  /// 当前是否由手指或允许的指针直接拖动，不包括惯性。
  bool get isDirectDrag => _motion == .drag;

  /// 惯性或平滑滚轮在当前帧的速度，单位为逻辑像素每秒，正值表示偏移增加。
  double velocity = 0;
  double get _sign => reversed ? -1 : 1;
  NestedScrollNode? _nested;
  NestedScrollChain? _chain;
  SmoothPointerScrollController? _smooth;
  Ticker? _ticker;
  Completer<void>? _completion;
  VoidCallback? _onStop;
  int _generation = 0;

  /// 实测期间修订的目标只记一次起点。停止或新运动接管会撤销它，最终位移在宿主帧尾发布。
  double? layoutStart;
  bool measuring = false;

  Future<void> layoutJump(double target) {
    final delta = target - pixels;
    if (!delta.isFinite || delta == 0 && layoutStart == null) return .value();
    layoutStart ??= pixels;
    correctBy(delta);
    return SchedulerBinding.instance.endOfFrame;
  }

  /// 行定位和像素运动互斥，新的输入或另一段的定位会撤销前一个请求。
  @internal
  VoidCallback? cancelRowRequest;

  /// 写入、布局纠偏和剩余越界分别进入宿主的三条通知路径。
  void moved(double before);
  void corrected();
  void overscroll(double excess);

  /// 仅真实输入改变用户方向，回弹、惯性和程序命令不伪造反向输入。
  bool get userInput => isDirectDrag || isWheeling || _motion == .thumb;

  bool _instant = false;

  /// 立即跳转仍须唤醒轨道，但对外不制造一个瞬时的忙碌状态。
  bool get moving => !_instant && isScrollingNotifier.value;

  /// 行定位和普通位移共用通知通道。等所有段完成校正、裁到视口行程后再发布一次。
  @internal
  void commitRowJump(double before) {
    if (!alive || (pixels - before).abs() <= precisionErrorTolerance) return;
    moved(before);
  }

  /// 主动定位代次，防止本帧旧锚覆盖用户刚发出的命令。
  @internal
  int command = 0;

  @internal
  bool get preserveAnchor =>
      hasDimensions &&
      cancelRowRequest == null &&
      !outOfRange &&
      _motion != .thumb &&
      _motion != .driven &&
      !(_pinToEnd && pixels >= maxScrollExtent - precisionErrorTolerance);

  /// 只在宿主构建时订阅接力链，拖动与语义更新不查找 InheritedWidget。
  @internal
  void bind(AxisDirection direction, ScrollPhysics physics, ScrollBehavior behavior) {
    devicePixelRatio = View.of(context).devicePixelRatio;
    if (axisDirection != direction) _range = null;
    axisDirection = direction;
    this.physics = physics;
    _behavior = behavior;
    _nested = nestedScrollNodeOf(context);
  }

  /// 仅在布局过程中修正锚点，不发起新的输入或驱动动画。
  void correctBy(double delta) {
    if (delta == 0) return;
    _pixels += delta;
    corrected();
  }

  /// 更换布局时保留候选像素，但不能再用上一窗口的行程处理输入。
  @internal
  void invalidateDimensions() {
    if (!alive) return;
    _range = null;
    stop();
  }

  /// 一次提交可见长度与偏移范围。返回 false 表示位置被修正，虚拟窗口需要重新定位。
  bool applyDimensions({required double viewport, required double max, double min = 0, double correction = 0}) {
    final next = (viewport: viewport, min: min, max: math.max(min, max));
    final changed = _range != next;
    // 先判断测量前是否贴尾；前缀的锚点校正不等于用户滚至尾部。
    final follow = changed && hasDimensions && _pinToEnd && pixels >= maxScrollExtent - precisionErrorTolerance;
    final clamp = !hasDimensions || changed && isDriven || !physics.allowOverscroll || !isScrollingNotifier.value;
    final before = _pixels + correction;
    _range = next;
    final target = follow
        ? next.max
        : clamp
        ? _bound(before)
        : before;
    if (changed || target != _pixels) {
      _pixels = target;
      corrected();
    }
    return target == before;
  }

  double _bound(double value) => value.clamp(minScrollExtent, maxScrollExtent).toDouble();

  /// 写入当帧偏移并返回未移动的余量。bounce 为 true 时允许越界，不会启动新动画。
  @internal
  double setPixels(double target, {bool bounce = false}) {
    if (!target.isFinite || !alive) return 0;
    final value = bounce || !hasDimensions ? target : _bound(target);
    if (value != _pixels) {
      final before = _pixels;
      _pixels = value;
      moved(before);
    }
    return target - value;
  }

  /// 所有打断都使先前的 tick 和输入凭证失效；结束回调可能立即发起新命令。
  int _begin(_ScrollMotion motion, {VoidCallback? onStop, bool keepChain = false, bool instant = false}) {
    layoutStart = null;
    cancelRowRequest?.call();
    final id = ++_generation;
    final previous = _onStop;
    final chain = keepChain ? null : _chain;
    if (!keepChain) _chain = null;
    _onStop = onStop;
    _ticker?.dispose();
    _ticker = null;
    _completion?.complete();
    _completion = null;
    velocity = 0;
    if (isDirectDrag) _stretch?.release();
    // 程序定位结束也可能进入分页吸附，不能沿用上次手势的命中策略。
    if (motion == .driven) {
      command++;
      _dragBlocksHits = false;
    }
    final endWheel = _motion == .wheel && motion != .wheel;
    _motion = motion;
    _instant = instant;
    if (endWheel) _WheelScrollChain.finish(this);
    previous?.call();
    chain?.end();
    if (id == _generation && !_disposed) isScrollingNotifier.value = motion != .idle;
    return id;
  }

  /// 中止本轴的运动，完成尚未结束的动画请求。
  void stop() {
    if (_disposed) return;
    _begin(.idle);
  }

  /// 立即定位，自动停下正在进行的动作。非有限值或已卸载时忽略。
  void jumpTo(double value) => _jump(value, .driven);

  void _jump(double value, _ScrollMotion motion) {
    if (!alive || !value.isFinite) return;
    final id = _begin(motion, instant: true);
    if (id != _generation) return;
    setPixels(value);
    if (id == _generation) stop();
  }

  /// 先将目标限制在可滚动范围内，再按 duration 和 curve 定位。时长为零时立即移动，被打断也会完成 Future。
  /// 传入 [trajectory] 时，先写入实际像素端点。布局改变坐标比例后可更新这两个端点，不重启时钟。
  Future<void> animateTo(double value, {required Duration duration, required Curve curve, Tween<double>? trajectory}) {
    if (!alive || !value.isFinite) return .value();
    // 显露首尾项时，理想对齐点可能在内容之外。不能先滚过边界再靠手势物理回弹。
    if (hasDimensions) value = _bound(value);
    if (value == pixels) {
      // 同轴命令即使无需移动，也要撤销尚未进入布局的行定位。
      if (_motion != .idle || cancelRowRequest != null) stop();
      return .value();
    }
    if (duration <= Duration.zero) {
      jumpTo(value);
      return .value();
    }
    final id = _begin(.driven);
    if (id != _generation) return .value();
    final done = _completion = Completer<void>();
    final from = pixels;
    trajectory
      ?..begin = from
      ..end = value;
    _ticker = vsync.createTicker((elapsed) {
      final t = (elapsed.inMicroseconds / duration.inMicroseconds).clamp(0.0, 1.0);
      final progress = curve.transform(t);
      final target = trajectory?.transform(progress) ?? from + (value - from) * progress;
      // 接管已越界的手势时允许平滑回程；正常定位不因曲线过冲或视口变宽而产生新越界。
      setPixels(target, bounce: outOfRange && physics.allowOverscroll);
      if (id == _generation && t == 1) _settle(0);
    })..start();
    return done.future;
  }

  /// 在宿主已匹配的正文或联动装饰窗口内显露目标。可见时只撤销此前的定位，不打断手势。
  Future<void> reveal(
    RenderAbstractViewport view,
    RenderObject target,
    double? alignment,
    Duration duration,
    Curve curve,
  ) {
    RevealedOffset at(double edge) => view.getOffsetToReveal(target, edge, axis: axis);
    final goal = alignment != null
        ? at(alignment)
        : RevealedOffset.clampOffset(leadingEdgeOffset: at(0), trailingEdgeOffset: at(1), currentOffset: pixels);
    if (goal != null) return animateTo(goal.offset, duration: duration, curve: curve);
    if (isDriven || cancelRowRequest != null) stop();
    return .value();
  }

  ScrollHostPosition? get _parent => Scroll.maybeOf(context, axis: axis)?.positionOf(axis);

  /// 起手贴边才接力；锁轴宿主即使允许溢出，也不接收该轴的正文拖动。
  ScrollHostPosition _resolve(double delta) {
    var target = this;
    for (var p = this; delta != 0;) {
      final room = delta * target._sign > 0 ? target.extentBefore : target.extentAfter;
      if (target.outOfRange || room >= 1 / target.devicePixelRatio) break;
      final next = p._parent;
      if (next == null) break;
      p = next;
      final lock = p.state.widget.scrollAxis;
      if ((lock == null || lock == axis) && p.acceptsInput) target = p;
    }
    return target;
  }

  /// 新序列持有唯一代号；回调里发出的同步跳转可使该代号立即失效。
  int _startDrag(DragEventDetails event) {
    _dragBlocksHits = event.pointerEvent.kind != .trackpad;
    final id = _begin(.drag, onStop: event.lockMouseDrag());
    if (id != _generation) return id;
    _chain = _buildChain();
    _chain?.start(state, axis, .touchDrag);
    return id;
  }

  void _dragBy(double delta) {
    final rest = _split(delta * _sign, .touchDrag);
    if (rest == 0 || !isDirectDrag) return;
    final excess = setPixels(pixels - physics.applyDrag(metrics, rest), bounce: physics.allowOverscroll);
    if (!isDirectDrag || excess == 0) return;
    if (_stretch case final effect?) {
      effect.drag(excess, viewportDimension);
    } else {
      overscroll(excess);
    }
  }

  void _release(double speed, {required bool cancel, required double previous}) {
    if (!isDirectDrag) return;
    final id = _generation;
    var v = speed * _sign;
    if (cancel) {
      final interrupted = _chain;
      _chain = null;
      interrupted
        ?..cancel()
        ..end();
    } else {
      if (snap == null) v = -physics.releaseVelocity(metrics, -v, previous);
      v = _chain?.preFling(v) ?? v;
    }
    if (id == _generation) _settle(-v);
  }

  // 每个位置只有一个随正文挂载的刷新器。已开始的协作链保留节点，卸载后跳过。
  NestedScrollNode? _edge;
  void addEdgeParticipant(NestedScrollParent parent) => _edge = .new(parent: parent);

  void removeEdgeParticipant(NestedScrollParent parent) {
    if (!identical(_edge?.parent, parent)) return;
    _edge!.detached = true;
    _edge = null;
  }

  NestedScrollChain? _buildChain() => NestedScrollChain.fromNode(_nested, axis: axis, outermost: _edge);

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

  /// 在当前 EventEngin 派发中消费滚轮增量。若没有可用增量则返回 false。
  bool handlePointerSignal(PointerSignalEvent event, [PointerEventDetails? signal]) {
    if (!alive || !hasDimensions) return false;
    final details = signal ?? EventInput.activeSignal(event);
    if (details == null || details.defaultPrevented) return false;
    if (event is PointerScrollInertiaCancelEvent) {
      cancelPointerScroll();
      details.preventDefault();
      return true;
    }
    if (event is! PointerScrollEvent || !acceptsInput) return false;
    final flip =
        event.kind == .mouse &&
        _behavior.pointerAxisModifiers.any(HardwareKeyboard.instance.logicalKeysPressed.contains);
    final inputAxis = flip ? flipAxis(axis) : axis;
    final delta = inputAxis == .vertical ? details.remainingDelta.dy : details.remainingDelta.dx;
    if (!delta.isFinite || delta == 0) return false;
    final key = (event.viewId, event.device, inputAxis);
    final owner = _WheelScrollChain.ownerAt(this, event, key);
    final target = owner ?? this;
    final amount = delta * target._sign;
    final can = target._canConsumePointerScroll(amount);
    if (!can && owner == null) return false;
    _WheelScrollChain.claim(target, event, key);
    if (!can) {
      details.preventDefault();
      details.stopPropagation();
      return true;
    }
    details.consumePrimaryDelta(inputAxis, delta);
    final rest = amount - (target._buildChain()?.preScroll(amount, .pointerScroll) ?? 0);
    if (rest.abs() > precisionErrorTolerance) {
      if (SmoothPointerScrollController.isSupported) {
        (target._smooth ??= SmoothPointerScrollController(target)).applyPointerScroll(event, rest);
      } else {
        target.pointerScroll(rest);
      }
    }
    return true;
  }

  /// 按逻辑像素立即移动，正值使偏移增大。不做滚轮事件的选轴或加速处理。
  void pointerScroll(double delta) => _jump(pixels + delta, .wheel);

  /// 取消仍在平滑执行的滚轮位移，不影响其他运动。
  @internal
  void cancelPointerScroll() => _smooth?.reset();

  bool _canConsumePointerScroll(double delta) =>
      (_buildChain()?.canPreScroll(delta, .pointerScroll) ?? false) ||
      (_smooth?.canConsumeDelta(delta) ?? (_bound(pixels + delta) - pixels).abs() > precisionErrorTolerance);

  bool _containsPointer(Offset point) {
    if (!alive) return false;
    final box = context.findRenderObject();
    return box is RenderBox &&
        box.attached &&
        box.hasSize &&
        (Offset.zero & box.size).contains(box.globalToLocal(point));
  }

  bool _isAncestorOf(ScrollHostPosition other) {
    for (var p = other._parent; p != null; p = p._parent) {
      if (p == this) return true;
    }
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    _WheelScrollChain.release(this);
    _begin(.idle);
    _stretch?.dispose();
    _smooth?.dispose();
    isScrollingNotifier.dispose();
    super.dispose();
  }
}

typedef _WheelKey = (int view, int device, Axis axis);

/// 每台设备、每个轴只保留一个接收者。连滚更换计时器，保留首次命中的指针位置。
final class _WheelScrollChain(final ScrollHostPosition owner, final Offset start) {
  static final _states = <_WheelKey, _WheelScrollChain>{};
  late Timer timer;

  static ScrollHostPosition? ownerAt(ScrollHostPosition querier, PointerScrollEvent event, _WheelKey key) {
    final state = _states[key];
    if (state == null || !state.timer.isActive) return null;
    final owner = state.owner;
    // 未移动 10px 时无需遍历祖先；超过阈值也只允许无关的滚动区域抢占。
    final near = (event.position - state.start).distanceSquared < 100;
    if (owner._containsPointer(event.position) &&
        owner.acceptsInput &&
        (near || identical(owner, querier) || owner._isAncestorOf(querier) || querier._isAncestorOf(owner))) {
      return owner;
    }
    _states.remove(key)?.timer.cancel();
    owner.cancelPointerScroll();
    return null;
  }

  static void claim(ScrollHostPosition owner, PointerScrollEvent event, _WheelKey key) {
    final old = _states[key];
    final state = old != null && old.owner == owner ? old : (_states[key] = .new(owner, event.position));
    old?.timer.cancel();
    // 过期只解除接收权；动画没结束时保留所有者，新输入接管时可以停止前一段。
    state.timer = Timer(const .new(milliseconds: 500), () {
      if (!owner.isWheeling) _states.remove(key);
    });
    if (old != state) old?.owner.cancelPointerScroll();
  }

  static void finish(ScrollHostPosition owner) => release(owner, expiredOnly: true);

  static void release(ScrollHostPosition owner, {bool expiredOnly = false}) {
    _states.removeWhere((_, state) {
      if (state.owner != owner || expiredOnly && state.timer.isActive) return false;
      state.timer.cancel();
      return true;
    });
  }
}
