import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show defaultTargetPlatform, precisionErrorTolerance, internal, protected;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart' show FrictionSimulation, ScrollSpringSimulation, Simulation, SpringDescription;
import 'package:flutter/rendering.dart' show BoxHitTestResult, RenderAbstractViewport, RenderClipRect, RevealedOffset;
import 'package:flutter/scheduler.dart' show Ticker, SchedulerBinding;
import 'package:flutter/services.dart' show HardwareKeyboard, LogicalKeyboardKey;

import '../../../flutter_widgets.dart';
import '../../events/event.dart' show Event;
import '../div/index.dart' show Div;
import '../div/event/engin.dart' show DragEventDetails, EventEngin, EventInput, PointerEventDetails, KeyEventDetails;
import 'nested/chain.dart' show NestedScrollParent, NestedScrollChain, NestedScrollNode;
import 'nested/delta_source.dart' show ScrollDeltaSource;
import 'nested/scroll.dart' show nestedScrollNodeOf;
import 'physics/physics.dart';

part 'internal/host.dart';
part 'internal/input.dart';
part 'internal/smooth_pointer_scroll.dart';
part 'physics/motion.dart';
part 'internal/overscroll.dart';

/// 当前活动，任意时刻只有一个写入者。
enum ScrollMotion {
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

/// 分页、双轴、编辑器和自定义滚动条使用的位置绑定。普通单轴 Scroll 请通过 ScrollState 操作。
class ScrollDriver extends ChangeNotifier {
  ScrollDriver({this.initialPixels = 0, this.keepOffset = true, this.onAttach, this.onDetach})
    : assert(initialPixels.isFinite);

  /// 第一次布局的偏移，单位为逻辑像素。超出实际内容时会被修正。
  final double initialPixels;

  /// 是否通过 PageStorage 保存停下时的位置。同一路由内的多个列表请设置不同的 PageStorageKey。
  final bool keepOffset;

  /// 视口接入时调用。此时不一定有尺寸，等 hasDimensions 为 true 再读范围。
  final ValueChanged<ScrollHostPosition>? onAttach;

  /// 视口卸载或更换控制器时调用，可在这里移除位置监听。
  final ValueChanged<ScrollHostPosition>? onDetach;
  final _positions = <ScrollHostPosition>[];

  /// 已挂载的位置。共用控制器时，各视口的输入与范围仍然独立。
  Iterable<ScrollHostPosition> get positions => _positions;

  /// 当前是否接入了至少一个视口。
  bool get attached => _positions.isNotEmpty;

  /// 当前挂载的位置。换绑过渡期间以新视口为准。
  ScrollHostPosition get position => _positions.last;

  /// 最近接入视口的当前偏移。读取前先检查 attached。
  double get offset => position.pixels;

  /// 未绑定时不安排延迟跳转，避免下一页错误继承命令。
  bool jumpTo(double pixels) {
    if (!attached) return false;
    if (_positions.length == 1) {
      position.jumpTo(pixels);
    } else {
      for (final p in _positions.toList()) {
        p.jumpTo(pixels);
      }
    }
    return true;
  }

  /// 由新的命令、按下或卸载打断时也会完成。
  Future<void> animateTo(double pixels, {required Duration duration, Curve curve = Curves.easeOut}) =>
      _positions.length == 1
      ? position.animateTo(pixels, duration: duration, curve: curve)
      : Future.wait([for (final p in _positions.toList()) p.animateTo(pixels, duration: duration, curve: curve)]);

  /// 停止所有已接入视口的运动，保持当前位置。
  void stop() {
    for (final p in _positions.toList()) {
      p.stop();
    }
  }

  void _attach(ScrollHostPosition value) {
    _positions.add(value);
    value.addListener(notifyListeners);
    onAttach?.call(value);
  }

  void _detach(ScrollHostPosition value) {
    if (!_positions.remove(value)) return;
    value.removeListener(notifyListeners);
    onDetach?.call(value);
  }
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

/// 提供最近的自有滚动位置；像素变化不重建依赖该作用域的子树。
class ScrollScope extends InheritedWidget {
  const ScrollScope({super.key, required this.main, this.cross, required super.child});

  /// 主轴位置。双轴视口的主轴为纵向。
  final ScrollHostPosition main;

  /// 双轴视口的横向位置，单轴时为 null。
  final ScrollHostPosition? cross;

  /// 沿祖先查找最近的滚动位置。指定 axis 时跳过不匹配的视口；找不到返回 null，不订阅位置变动。
  static ScrollHostPosition? maybeOf(BuildContext context, {Axis? axis}) {
    ScrollHostPosition? result;
    context.visitAncestorElements((element) {
      if (element.widget case ScrollScope scope) {
        if (axis == null || scope.main.axis == axis) {
          result = scope.main;
          return false;
        }
        if (scope.cross?.axis == axis) {
          result = scope.cross;
          return false;
        }
      }
      return true;
    });
    return result;
  }

  /// 按内到外的顺序显露目标，每层重新读取目标坐标。
  static Future<void> reveal(
    BuildContext context, {
    double alignment = 0,
    Duration duration = .zero,
    Curve curve = Curves.ease,
  }) async {
    final target = context.findRenderObject();
    if (target == null) return;
    // 逐层读取真正包住目标的视口。装饰器、交叉轴和外层宿主不能套用内层偏移。
    var found = false;
    for (var parent = target.parent; parent != null && target.attached; parent = parent.parent) {
      if (parent is! ScrollViewport) continue;
      found = true;
      final p = parent.position;
      final pixels = parent.getOffsetToReveal(target, alignment).offset;
      await p.animateTo(pixels, duration: duration, curve: curve);
    }
    if (!found && target.attached) target.showOnScreen(duration: duration, curve: curve);
  }

  /// 仅在滚动位置实例更换时通知，单次位移不会触发重建。
  @override
  bool updateShouldNotify(ScrollScope oldWidget) => main != oldWidget.main || cross != oldWidget.cross;
}

/// 视口负责提交范围，拖动、惯性、滚轮和显式命令共用同一像素出口。
final class ScrollHostPosition extends ChangeNotifier {
  ScrollHostPosition._(this.context, this.vsync, ScrollDriver driver, this.axisDirection, this._physics)
    : _driver = driver,
      _pixels = driver.initialPixels {
    driver._attach(this);
  }

  /// 创建该位置的滚动宿主，不是某个列表项的上下文。
  final BuildContext context;

  /// 供惯性、刷新和滚轮动画使用的宿主时钟。
  @internal
  final TickerProvider vsync;
  ScrollDriver _driver;

  /// 当前绑定的外部或内置控制器。
  ScrollDriver get driver => _driver;

  /// 偏移增大时沿内容前进的方向，已考虑 reverse 和阅读方向。
  AxisDirection axisDirection;

  /// 本位置对应的水平轴或垂直轴。
  Axis get axis => axisDirectionToAxis(axisDirection);

  /// 所在视图的设备像素比，用于计算物理像素的容差。
  double get devicePixelRatio => View.of(context).devicePixelRatio;

  /// 主轴方向是否朝上或朝左。
  bool get reversed => axisDirectionIsReversed(axisDirection);

  /// 当前轴实际采用的物理实现。先取组件的 physics，再取 Components.scrollPhysics。
  ScrollPhysics get physics => _physics;
  ScrollPhysics _physics;
  bool _primary = false;
  _Stretch? _stretch;
  Set<LogicalKeyboardKey> _modifiers = {.shiftLeft, .shiftRight};

  /// 读屏使用的业务项总数，不包含纯装饰节点。未知时为 null。
  @internal
  int? semanticChildCount;

  /// 后代请求显示自己时是否允许视口自动移动。分页默认为 false。
  @internal
  bool allowImplicitScrolling = true;
  bool _pinToEnd = false;
  double Function(ScrollHostPosition position, double pixels)? _adjust;

  /// 松手后用当前偏移和速度计算目标偏移。未指定时自由滑行。
  @internal
  double Function(double pixels, double velocity)? snap;

  /// 从停止到运动、从运动到停止时通知。拖动接续惯性时仍为 true。
  final isScrollingNotifier = ValueNotifier<bool>(false);

  /// 布局完成后通知尺寸或可滚动范围变化。值是修订号，不是像素数。
  final dimensions = ValueNotifier<int>(0);
  bool _disposed = false, _reportPending = false;

  /// 位置未释放且宿主仍然挂载，异步回调中可据此判断是否还能发命令。
  bool get alive => !_disposed && context.mounted;
  bool _measured = false;

  /// 是否已经完成第一次可用的视口测量。
  bool get hasDimensions => _measured;
  double _viewport = 0, _min = 0, _max = 0;

  /// 主轴可视长度，单位为逻辑像素。
  double get viewportDimension => _viewport;

  /// 最小可达偏移。使用中心区段时可以为负。
  double get minScrollExtent => _min;

  /// 最大可达偏移。它不包含当前视口已能显示的部分。
  double get maxScrollExtent => _max;
  double _pixels;

  /// 沿本轴的当前偏移，回弹时可能暂时超出范围。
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
          _primary ||
          physics.alwaysScrollable ||
          _edgeParticipants.isNotEmpty ||
          _nested != null);
  ScrollMotion _motion = .idle;
  bool _dragBlocksHits = false;

  /// 当前控制本轴的动作。
  ScrollMotion get motion => _motion;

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

  /// 行定位和像素运动互斥，新的输入或另一段的定位会撤销前一个请求。
  @internal
  VoidCallback? cancelRowRequest;

  /// 主动定位代次，防止本帧旧锚覆盖用户刚发出的命令。
  @internal
  int command = 0;

  @internal
  bool get preserveAnchor =>
      hasDimensions &&
      cancelRowRequest == null &&
      !outOfRange &&
      motion != .thumb &&
      motion != .driven &&
      _adjust == null &&
      !(_pinToEnd && pixels >= maxScrollExtent - precisionErrorTolerance);

  /// 只在宿主构建时订阅接力链，拖动与语义更新不查找 InheritedWidget。
  void _bind(ScrollDriver next) {
    _nested = nestedScrollNodeOf(context);
    if (_driver == next) return;
    _driver._detach(this);
    _driver = next;
    next._attach(this);
  }

  /// 仅在布局过程中修正锚点，不发起新的输入或驱动动画。
  void correctBy(double delta) {
    if (delta == 0) return;
    _pixels += delta;
    corrected?.call();
  }

  /// 在帧尾发布布局中的静默修正，不伪造滚动事件。
  void _reportDimensions() {
    if (_reportPending) return;
    _reportPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reportPending = false;
      if (alive) dimensions.value++;
    });
  }

  /// 运动阶段比布尔活动状态更细，按需接入单轴 State。
  @internal
  VoidCallback? motionChanged;

  /// 范围没有改变也可能发生锚点校正，独立于尺寸观察者。
  @internal
  VoidCallback? corrected;

  /// 一次提交可见长度与偏移范围。返回 false 表示位置被修正，虚拟窗口需要重新定位。
  bool applyDimensions({required double viewport, required double max, double min = 0}) {
    final first = !hasDimensions;
    if (!first && viewport == viewportDimension && min == minScrollExtent && max == maxScrollExtent) {
      if (!outOfRange || isScrollingNotifier.value && physics.allowOverscroll) return true;
      _pixels = _bound(_pixels);
      corrected?.call();
      return false;
    }
    final follow = _pinToEnd && !first && pixels >= maxScrollExtent - precisionErrorTolerance;
    _viewport = viewport;
    _min = min;
    _max = math.max(min, max);
    _measured = true;
    final before = pixels;
    if (follow) _pixels = maxScrollExtent;
    if (first || _motion == .driven || !physics.allowOverscroll || !isScrollingNotifier.value) {
      _pixels = _bound(_pixels);
    }
    if (_adjust case final fn?) _pixels = _bound(fn(this, pixels));
    _reportDimensions();
    return pixels == before;
  }

  double _bound(double value) => value.clamp(minScrollExtent, maxScrollExtent).toDouble();

  /// 写入当帧偏移并返回未移动的余量。bounce 为 true 时允许越界，不会启动新动画。
  @internal
  double setPixels(double target, {bool bounce = false}) {
    if (!target.isFinite || !alive) return 0;
    final value = bounce || !hasDimensions ? target : _bound(target);
    if (value != _pixels) {
      _pixels = value;
      notifyListeners();
    }
    return target - value;
  }

  /// 所有打断都使先前的 tick 和输入凭证失效；结束回调可能立即发起新命令。
  @internal
  int begin(ScrollMotion motion, {VoidCallback? onStop, bool keepChain = false}) {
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
    final changed = _motion != motion;
    _motion = motion;
    if (endWheel) _WheelScrollChain.finish(this);
    previous?.call();
    chain?.end();
    if (id == _generation && !_disposed) isScrollingNotifier.value = motion != .idle;
    if (changed && id == _generation && !_disposed) motionChanged?.call();
    return id;
  }

  /// 中止本轴的运动，完成尚未结束的动画请求。
  void stop() {
    if (_disposed) return;
    begin(.idle);
  }

  /// 立即定位，自动停下正在进行的动作。非有限值或已卸载时忽略。
  void jumpTo(double value) {
    if (!alive || !value.isFinite) return;
    final id = begin(.driven);
    if (id != _generation) return;
    setPixels(value);
    if (id == _generation) stop();
  }

  /// 先将目标限制在可滚动范围内，再按 duration 和 curve 定位。时长为零时立即移动，被打断也会完成 Future。
  Future<void> animateTo(double value, {required Duration duration, required Curve curve}) {
    if (!alive || !value.isFinite) return .value();
    // 显露首尾项时，理想对齐点可能在内容之外。不能先滚过边界再靠手势物理回弹。
    if (hasDimensions) value = _bound(value);
    if (value == pixels) {
      if (_motion != .idle) stop();
      return .value();
    }
    if (duration <= Duration.zero) {
      jumpTo(value);
      return .value();
    }
    final id = begin(.driven);
    if (id != _generation) return .value();
    final done = _completion = Completer<void>();
    final from = pixels;
    _ticker = vsync.createTicker((elapsed) {
      final t = (elapsed.inMicroseconds / duration.inMicroseconds).clamp(0.0, 1.0);
      // 接管已越界的手势时允许平滑回程；正常定位不因曲线过冲或视口变宽而产生新越界。
      setPixels(from + (value - from) * curve.transform(t), bounce: outOfRange && physics.allowOverscroll);
      if (id == _generation && t == 1) _settle(0);
    })..start();
    return done.future;
  }

  /// 沿本轴显露后代 target。alignment 为 0 时对齐起点，1 对齐末端，传 null 只移动使目标可见的最短距离。
  Future<void> ensureVisible(
    RenderObject target, {
    double? alignment = 0,
    Duration duration = .zero,
    Curve curve = Curves.ease,
  }) {
    for (var parent = target.parent; parent != null; parent = parent.parent) {
      if (parent is ScrollViewport && parent.position == this) {
        final reveal = alignment == null
            ? RevealedOffset.clampOffset(
                leadingEdgeOffset: parent.getOffsetToReveal(target, 0),
                trailingEdgeOffset: parent.getOffsetToReveal(target, 1),
                currentOffset: pixels,
              )
            : parent.getOffsetToReveal(target, alignment);
        if (reveal == null) {
          // 快速换目标时取消上一条定位，但不打断用户正在进行的拖动。
          if (_motion == .driven) stop();
          return .value();
        }
        return animateTo(reveal.offset, duration: duration, curve: curve);
      }
    }
    return .value();
  }

  /// 只在起手贴边时向外查找；本次手势中途撞边不重新选层。
  ScrollHostPosition _resolve(double delta) {
    var candidate = this;
    while (!candidate.outOfRange &&
        delta != 0 &&
        (delta * candidate._sign > 0 ? candidate.extentBefore : candidate.extentAfter) <
            1 / View.of(candidate.context).devicePixelRatio) {
      var parent = ScrollScope.maybeOf(candidate.context, axis: axis);
      while (parent != null && !parent.acceptsInput) {
        parent = ScrollScope.maybeOf(parent.context, axis: axis);
      }
      if (parent == null) break;
      candidate = parent;
    }
    return candidate;
  }

  /// 新序列持有唯一代号；回调里发出的同步跳转可使该代号立即失效。
  int _startDrag(DragEventDetails event) {
    _dragBlocksHits = event.pointerEvent.kind != .trackpad;
    final id = begin(.drag, onStop: event.lockMouseDrag());
    if (id != _generation) return id;
    _chain = _buildChain();
    _chain?.start(this, .touchDrag);
    return id;
  }

  void _dragBy(double delta) {
    final rest = _split(delta * _sign, .touchDrag);
    if (rest == 0 || !isDirectDrag) return;
    final excess = setPixels(pixels - physics.applyDrag(this, rest), bounce: physics.allowOverscroll);
    if (isDirectDrag) _stretch?.drag(excess, viewportDimension);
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
      if (snap == null) v = -physics.releaseVelocity(this, -v, previous);
      v = _chain?.preFling(v) ?? v;
    }
    if (id == _generation) _settle(-v);
  }

  /// 视口内部登记的边界协作方，例如下拉刷新器。
  final _edgeParticipants = <NestedScrollNode>[];

  /// 登记一个边界协作方，下一次拖动开始时生效。
  ///
  /// 它排在协作链最外侧：折叠头等其他协作方都走不动了才轮到它消费越界位移，
  /// 反向移动时它最先回收。
  void addEdgeParticipant(NestedScrollParent parent) => _edgeParticipants.add(.new(parent: parent));

  /// 注销边界协作方；进行中的手势不再回调它。
  void removeEdgeParticipant(NestedScrollParent parent) {
    final index = _edgeParticipants.indexWhere((node) => identical(node.parent, parent));
    if (index >= 0) _edgeParticipants.removeAt(index).detached = true;
  }

  NestedScrollChain? _buildChain() => NestedScrollChain.fromNode(_nested, axis: axis, outermost: _edgeParticipants);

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
    final flip = event.kind == .mouse && _modifiers.any(HardwareKeyboard.instance.logicalKeysPressed.contains);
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
  void pointerScroll(double delta) => jumpTo(pixels + delta);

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
    for (
      var p = ScrollScope.maybeOf(other.context, axis: axis);
      p != null;
      p = ScrollScope.maybeOf(p.context, axis: axis)
    ) {
      if (p == this) return true;
    }
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    _WheelScrollChain.release(this);
    _driver._detach(this);
    begin(.idle);
    _stretch?.dispose();
    _smooth?.dispose();
    dimensions.dispose();
    isScrollingNotifier.dispose();
    super.dispose();
  }
}

typedef _WheelKey = (int view, int device, Axis axis);

final class _WheelScrollChain {
  static final _states = <_WheelKey, _WheelScrollClaim>{};

  static ScrollHostPosition? ownerAt(ScrollHostPosition querier, PointerScrollEvent event, _WheelKey key) {
    final state = _states[key];
    if (state == null || state.timer == null) return null;
    final owner = state.owner;
    final related = identical(owner, querier) || owner._isAncestorOf(querier) || querier._isAncestorOf(owner);
    if (!owner._containsPointer(event.position) ||
        !owner.acceptsInput ||
        (!related && (event.position - state.startPosition).distanceSquared >= 100)) {
      _states.remove(key)?.timer?.cancel();
      owner._smooth?.reset();
      return null;
    }
    return owner;
  }

  static void claim(ScrollHostPosition owner, PointerScrollEvent event, _WheelKey key) {
    final state = _states.putIfAbsent(key, () => .new(owner, event.position));
    if (!identical(state.owner, owner)) {
      final old = state.owner;
      state.owner = owner;
      old._smooth?.reset();
      state.startPosition = event.position;
    }
    state.timer?.cancel();
    // 过期只解除接收权；动画没结束时保留所有者，新输入接管时可以停止前一段。
    state.timer = Timer(const .new(milliseconds: 500), () {
      state.timer = null;
      if (owner.motion != .wheel) _states.remove(key);
    });
  }

  static void finish(ScrollHostPosition owner) {
    _states.removeWhere((_, state) => state.owner == owner && state.timer == null);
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
