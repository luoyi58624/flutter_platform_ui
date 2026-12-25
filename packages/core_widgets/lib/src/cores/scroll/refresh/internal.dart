part of '../scroll.dart';

/// 刷新状态：作为滚动协作方接收越界位移，维护拉出距离与刷新状态。
///
/// 位移使用协作链的手指方向：正值朝滚动起点外侧拉出，负值收回。
final class _RefreshMotion extends NestedScrollParent {
  _RefreshMotion(this.position, this.refresher, this.onRefresh)
    : _settle = AnimationController.unbounded(vsync: position.context.vsync) {
    _settle.addListener(() {
      _pulled = math.max(0.0, _settle.value);
      _publish();
    });
  }

  /// 内容让位式指示器使用临界阻尼弹簧停靠和回位。
  static final _settleSpring = SpringDescription.withDampingRatio(mass: 0.5, stiffness: 200, ratio: 1);

  /// 悬浮式停靠与取消时的回位补间，取自 AndroidX SwipeRefreshLayout。
  static const _dockDuration = Duration(milliseconds: 200);
  static const _dockCurve = Curves.easeOutQuart;

  /// 悬浮式完成或主动关闭时缓起缓收。
  static const _finishDuration = Duration(milliseconds: 150);
  static const _finishCurve = Curves.easeInOutSine;

  ScrollHostPosition position;
  Refresher refresher;
  Future<void> Function() onRefresh;

  final AnimationController _settle;
  Timer? _finishHold;
  Completer<void>? _request;
  RefreshIndicatorStatus? _status;
  double _pulled = 0;

  // 刷新器变化在下一次状态变化时进入快照。
  late final _snapshot = ValueNotifier(_compose());

  /// 刷新指示器需要占出的真实滚动范围。
  double get gap => refresher.movesContent ? _pulled : 0;

  /// 是否需要绘制指示器。
  bool get active => _status != null;

  bool get _pulling => _status == .drag || _status == .armed;

  // ───────────────────────── 滚动协作 ─────────────────────────

  /// 更换滚动物理时沿用当前任务和回位动画，只换绑位置与时钟。
  void replacePosition(ScrollHostPosition next) {
    if (position.context.vsync != next.context.vsync) {
      _settle.resync(next.context.vsync);
    }
    position = next;
  }

  @override
  double onNestedPostScroll(double unconsumed, ScrollDeltaSource source) {
    // 只有手指拖动能拉出刷新，惯性撞到边界不算；刷新进行中多余的位移交还正文物理。
    final idle = _status == null || _status == .canceled;
    if (unconsumed <= 0 || source != .touchDrag || refresher.triggerExtent <= 0 || !(idle || _pulling)) {
      return 0;
    }
    _dragTo(_pulledAfter(unconsumed));
    return unconsumed;
  }

  @override
  double onNestedPreScroll(double delta, ScrollDeltaSource source) {
    // 反向移动先收回拉距，收完之前正文不动。
    if (delta >= 0 || !_pulling) return 0;
    final consumed = math.max(delta, -_pulled);
    _dragTo(_pulled + consumed);
    return consumed;
  }

  @override
  double onNestedPreFling(double velocity) {
    if (!_pulling) return velocity;
    if (_status == .armed) {
      unawaited(_startRefresh(byGesture: true));
    } else {
      _cancelPull();
    }
    // 只拦截继续下拉的速度。上甩交还滚动链，让位式的间隙已计入滚动范围。
    return velocity < 0 ? velocity : 0;
  }

  @override
  void onNestedScrollCancel() => _cancelPull();

  // 拖动被其他滚动命令接管时没有松手信号，按取消处理；正常松手到这里时状态已经离开拉出。
  @override
  void onNestedScrollEnd() => _cancelPull();

  double _pulledAfter(double delta) {
    if (!refresher.movesContent) return _pulled + delta;
    // 让位式沿用官方 Bouncing 的越界阻尼：拉得越深越重，并受刷新器的上限约束。
    final depth = (_pulled / position.viewportDimension).clamp(0.0, 1.0);
    final next = _pulled + delta * 0.52 * (1 - depth) * (1 - depth);
    return math.min(next, refresher.maxPullExtent ?? double.infinity);
  }

  // ───────────────────────── 状态 ─────────────────────────

  /// 手指直接决定拉距：状态随距离在未激活、drag、armed 之间切换。
  void _dragTo(double pulled) {
    _settle.stop();
    _pulled = math.max(0.0, pulled);
    _status = _pulled <= precisionErrorTolerance
        ? null
        : _pulled >= refresher.triggerExtent
        ? .armed
        : .drag;
    _publish();
  }

  void _cancelPull() {
    if (!_pulling) return;
    _status = .canceled;
    _settleTo(0);
  }

  Future<void> _startRefresh({required bool byGesture}) {
    if (byGesture && refresher.hapticOnTrigger) HapticFeedback.mediumImpact();
    _status = .refresh;
    // 先登记任务，再触发动画和回调，保证同步重入也能拿到同一 Future。
    final request = _request = Completer<void>();
    final waitForDocking = !refresher.movesContent;
    final docking = _settleTo(refresher.refreshingExtent);
    final result = Future<void>.sync(onRefresh).whenComplete(() async {
      if (!identical(_request, request)) return;
      // 悬浮指示器进入完成态会直接画在停靠位，因此快速刷新也要先播完停靠动画。
      if (waitForDocking) {
        try {
          await docking.orCancel;
        } on TickerCanceled {
          return;
        }
      }
      if (!identical(_request, request)) return;
      _request = null;
      _status = .done;
      _publish();
      // 完成视觉先停留 finishDelay，再收起。
      _finishHold = Timer(refresher.finishDelay, () => _settleTo(0, finishing: true));
    });
    request.complete(result);
    return request.future;
  }

  /// 把拉距送到 [target]；回到 0 后回到未激活。
  TickerFuture _settleTo(double target, {bool finishing = false}) {
    _settle.value = _pulled;
    final run = refresher.movesContent
        ? _settle.animateWith(SpringSimulation(_settleSpring, _pulled, target, 0))
        : _settle.animateTo(
            target,
            duration: finishing ? _finishDuration : _dockDuration,
            curve: finishing ? _finishCurve : _dockCurve,
          );
    // 被新的拖动打断时这个 Future 不会完成，状态交给打断它的一方。
    run.then((_) {
      _pulled = target;
      if (target == 0) _status = null;
      _publish();
    });
    return run;
  }

  RefreshSnapshot _compose() =>
      RefreshSnapshot(status: _status, pulledExtent: _pulled, triggerExtent: refresher.triggerExtent);

  void _publish() => _snapshot.value = _compose();

  void dispose() {
    // 置空状态让仍在进行的 onRefresh 完成后不再回写。
    _status = null;
    _request = null;
    _finishHold?.cancel();
    _settle.dispose();
    _snapshot.dispose();
  }

  ValueListenable<RefreshSnapshot> get snapshot => _snapshot;

  Future<void> show() {
    final request = _request;
    if (request != null) return request.future;
    if (_status == null && refresher.triggerExtent > 0) {
      return _startRefresh(byGesture: false);
    }
    return Future<void>.value();
  }

  void close() {
    if (_status == null || _status == .canceled) return;
    _request = null;
    _finishHold?.cancel();
    _status = .canceled;
    _settleTo(0, finishing: true);
  }
}

/// 两种视口共用的刷新指示器，只在启用下拉刷新时挂载。
final class _ScrollRefresh extends RenderObjectWidget {
  const _ScrollRefresh({required this.onRefresh, required this.refresherBuilder, this.controller});

  /// 松手达到阈值或主动刷新时执行的任务。
  final Future<void> Function() onRefresh;

  /// 在视口内解析刷新策略，嵌套时 Scrollable.of(context) 指向当前列表。
  final RefresherBuilder refresherBuilder;

  /// 仅在当前刷新器挂载期间绑定。
  final RefreshController? controller;

  @override
  RenderObjectElement createElement() => _RefreshElement(this);

  @override
  _RenderBoxRefresh createRenderObject(BuildContext context) {
    final position = Scrollable.of(context).position as ScrollHostPosition;
    return _RenderBoxRefresh(_RefreshMotion(position, refresherBuilder(context), onRefresh), controller);
  }

  @override
  void updateRenderObject(BuildContext context, _RenderBoxRefresh renderObject) {
    renderObject
      ..position = Scrollable.of(context).position as ScrollHostPosition
      ..controller = controller
      ..refresher = refresherBuilder(context)
      .._motion.onRefresh = onRefresh;
  }
}

/// 仅在 Sliver 视口中把刷新间隙转换成滚动几何。
final class _SliverRefresh extends SingleChildRenderObjectWidget {
  const _SliverRefresh({required _ScrollRefresh super.child});

  @override
  RenderSliver createRenderObject(BuildContext context) => _RenderSliverRefresh();
}

/// 指示器依赖刷新状态，在渲染对象创建后直接挂载为唯一子节点。
final class _RefreshElement extends RenderObjectElement {
  _RefreshElement(_ScrollRefresh super.widget);

  Element? _indicator;

  @override
  _RenderBoxRefresh get renderObject => super.renderObject as _RenderBoxRefresh;

  void _buildIndicator() {
    final motion = renderObject._motion;
    _indicator = updateChild(_indicator, motion.refresher.buildIndicator(this, motion.snapshot), null);
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _buildIndicator();
  }

  @override
  void update(_ScrollRefresh newWidget) {
    super.update(newWidget);
    _buildIndicator();
  }

  @override
  void performRebuild() {
    super.performRebuild();
    _buildIndicator();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_indicator != null) visitor(_indicator!);
  }

  @override
  void forgetChild(Element child) {
    assert(child == _indicator);
    _indicator = null;
    super.forgetChild(child);
  }

  @override
  void insertRenderObjectChild(RenderObject child, Object? slot) => renderObject.child = child as RenderBox;

  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) => renderObject.child = null;

  @override
  void moveRenderObjectChild(RenderObject child, Object? oldSlot, Object? newSlot) {
    assert(false, '刷新指示器只有一个固定插槽');
  }
}

/// 负责刷新状态和指示器绘制，间隙由父视口或 Sliver 计入滚动范围。
final class _RenderBoxRefresh extends RenderProxyBox implements RenderBoxRefresh {
  _RenderBoxRefresh(this._motion, this._controller);

  final _RefreshMotion _motion;
  final _clip = LayerHandle<ClipRectLayer>();
  RefreshController? _controller;

  @override
  bool get movesContent => _motion.refresher.movesContent;

  @override
  double get gap => _motion.gap;

  @override
  bool get active => _motion.active;

  set refresher(Refresher value) {
    if (value.movesContent != movesContent) parent?.markNeedsLayout();
    _motion.refresher = value;
  }

  // 更换物理时 Scrollable 会重建位置，刷新请求和动画仍归同一个指示器。
  set position(ScrollHostPosition value) {
    final old = _motion.position;
    if (identical(old, value)) return;
    if (attached) old.removeEdgeParticipant(_motion);
    _motion.replacePosition(value);
    if (attached) value.addEdgeParticipant(_motion);
  }

  set controller(RefreshController? value) {
    if (identical(_controller, value)) return;
    if (attached) _controller?._detach(_motion);
    _controller = value;
    if (attached) value?._attach(_motion);
  }

  // 指示器铺满视口，约束是紧的。间隙变化需要直接通知使用它的父布局。
  double _gap = 0;
  bool _active = false;

  void _handleMotion() {
    if (gap == _gap && active == _active) return;
    _gap = gap;
    _active = active;
    final viewport = parent;
    if (viewport case final RefreshViewport host) {
      host.markNeedsRefreshLayout();
    } else {
      viewport?.markNeedsLayout();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _motion.position.addEdgeParticipant(_motion);
    _controller?._attach(_motion);
    _motion.snapshot.addListener(_handleMotion);
  }

  @override
  void detach() {
    // 同一帧替换列表时，新列表会在旧对象 dispose 前挂载。
    _controller?._detach(_motion);
    _motion.position.removeEdgeParticipant(_motion);
    _motion.snapshot.removeListener(_handleMotion);
    super.detach();
  }

  @override
  void dispose() {
    _motion.dispose();
    _clip.layer = null;
    super.dispose();
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    final sliver = parent;
    final visible = sliver is _RenderSliverRefresh ? sliver._visibleGap : gap - _motion.position.pixels;
    if (!active || (movesContent && visible <= 0)) {
      _clip.layer = null;
      return;
    }
    if (!movesContent) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    final direction = sliver is _RenderSliverRefresh ? sliver._direction : _motion.position.axisDirection;
    final strip = switch (direction) {
      AxisDirection.down => Rect.fromLTWH(0, 0, size.width, visible),
      AxisDirection.up => Rect.fromLTWH(0, size.height - visible, size.width, visible),
      AxisDirection.right => Rect.fromLTWH(0, 0, visible, size.height),
      AxisDirection.left => Rect.fromLTWH(size.width - visible, 0, visible, size.height),
    };
    _clip.layer = context.pushClipRect(needsCompositing, offset, strip, super.paint, oldLayer: _clip.layer);
  }
}

class _RenderSliverRefresh extends RenderSliverSingleBoxAdapter {
  double _gap = 0;
  double _visibleGap = 0;
  AxisDirection _direction = .down;

  // 指示器不随滚动偏移移动，始终贴着本 Sliver 的可见起点。
  @override
  double childMainAxisPosition(RenderBox child) => 0;

  @override
  void performLayout() {
    final constraints = this.constraints;
    final child = this.child! as RenderBoxRefresh;
    final gap = child.gap;
    final change = gap - _gap;
    _gap = gap;
    if (change != 0 && constraints.scrollOffset > precisionErrorTolerance) {
      // 间隙在已经滚过的位置变化（刷新完成时正文已上滚、滚动途中程序触发刷新）：
      // 同步修正滚动偏移，屏幕上的正文不跟着跳。
      geometry = SliverGeometry(scrollOffsetCorrection: math.max(change, -constraints.scrollOffset));
      return;
    }

    final viewport = constraints.viewportMainAxisExtent;
    child.layout(constraints.asBoxConstraints(minExtent: viewport, maxExtent: viewport));
    final visible = math.max(0.0, math.min(gap - constraints.scrollOffset, constraints.remainingPaintExtent));
    // overlap 为负表示正文按物理越界，这段距离同样是露出的间隙。
    _visibleGap = visible - math.min(0.0, constraints.overlap);
    geometry = SliverGeometry(
      scrollExtent: gap,
      // 越界时本 Sliver 被整体推离视口起点，前面有固定头时又会被盖住，按 overlap 钉回可见起点。
      paintOrigin: constraints.overlap,
      paintExtent: visible,
      layoutExtent: visible,
      maxPaintExtent: gap,
      // 悬浮式不占位，仍然需要绘制，并交给视口裁剪。
      visible: child.active,
      hasVisualOverflow: child.active,
    );

    _direction = applyGrowthDirectionToAxisDirection(constraints.axisDirection, constraints.growthDirection);
    // 反向时绘制区域的起点在远端，把铺满视口的指示器对齐到滚动起点一侧。
    (child.parentData! as SliverPhysicalParentData).paintOffset = switch (_direction) {
      AxisDirection.up => Offset(0, visible - viewport),
      AxisDirection.left => Offset(visible - viewport, 0),
      AxisDirection.down || AxisDirection.right => Offset.zero,
    };
  }
}

/// 裸内核仍可触发刷新与回弹，指示器和主题由上层通过 Scroll.refresher 指定。
final class _PlainRefresher extends Refresher {
  const _PlainRefresher() : super(movesContent: false);

  @override
  double get triggerExtent => 72;

  @override
  Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot) => const SizedBox.shrink();
}
