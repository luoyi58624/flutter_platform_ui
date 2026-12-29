part of 'scroll.dart';

/// 已测量的视口长度和可滚动范围（逻辑像素）。
typedef _Dimensions = ({double viewport, double min, double max});

/// 用 `GlobalKey<ScrollState>` 从父级控制，或在正文后代通过 Scroll.of 获取。
/// 未指定坐标的命令沿内容主轴执行。交叉轴没有行程时，对应坐标始终为零。
class ScrollState extends State<Scroll> with TickerProviderStateMixin, RestorationMixin {
  _RefreshMotion? _refresh;
  final _offset = _Reading(0.0);

  final _dimensions = _Reading<_Dimensions?>(null);
  _Reading<_Dimensions?>? _horizontal, _vertical;
  late final _mainEvents = _AxisEvents(_main);
  _AxisEvents? _crossEvents;
  bool _active = true, _writingXY = false, _rebind = false;
  bool _pending = false;

  _Reading<Offset>? _plane;
  _Reading<bool>? _activity;

  ScrollHostPosition? _positionOf(Axis direction) => direction == axis ? _main : _cross;

  /// 读取某一轴的实际方向，未启用该轴时返回 null。
  AxisDirection? axisDirectionOf(Axis direction) => _positionOf(direction)?.axisDirection;

  /// 把外置轨道收到的信号交给对应轴；未消费时仍可由祖先处理。
  /// 横向条带可选择把没有横向分量的纵向滚轮作为横移。
  bool handlePointerSignal(
    Axis axis,
    PointerSignalEvent event,
    PointerEventDetails details, {
    bool verticalAsHorizontal = false,
  }) {
    if (!mounted) return false;
    final p = _positionOf(axis);
    if (p == null) return false;
    if (p.handlePointerSignal(event, details)) return true;
    if (!verticalAsHorizontal ||
        axis != .horizontal ||
        event is! PointerScrollEvent ||
        event.scrollDelta.dx != 0 ||
        details.defaultPrevented ||
        !p.acceptsInput) {
      return false;
    }
    final delta = details.remainingDelta.dy;
    if (!delta.isFinite || delta == 0) return false;
    final amount = p.reversed ? -delta : delta;
    if ((amount < 0 ? p.extentBefore : p.extentAfter) <= .01) return false;
    details.consumePrimaryDelta(.vertical, delta);
    p.pointerScroll(amount);
    return true;
  }

  /// 当前两个方向的逻辑偏移，包含布局校正。未启用的方向为零。
  Offset get offset2D {
    final cross = _cross?.pixels ?? 0;
    return axis == .vertical ? .new(cross, offset) : .new(offset, cross);
  }

  /// 二维位移监听。只在调用方订阅二维坐标时分配。
  ValueListenable<Offset> get offset2DListenable => _plane ??= _Reading(offset2D);

  /// 返回指定方向的实际视口与行程。未启用或尚未布局时返回 null。
  ({double viewport, double min, double max})? dimensionsOf(Axis direction) {
    final p = direction == axis ? _main : _cross;
    if (p == null || !mounted || !p.hasDimensions) return null;
    return (viewport: p.viewportDimension, min: p.minScrollExtent, max: p.maxScrollExtent);
  }

  /// [Scroll.viewport] 的唯一正文布局在 performLayout 中提交真实窗口及完整内容尺寸。
  ///
  /// 两个尺寸均须有限且非负，内容不包含宿主提供的刷新间隙。[correction] 是本轮
  /// 测量产生的物理 X/Y 逻辑偏移增量，只能消费一次。返回 false 时，按 [offset2D]
  /// 重选当前窗口；纯绘制位移不必重新测量。不要在 build、干布局、绘制或异步回调中调用。
  /// 非自定义视口、已卸载或帧外调用返回 false，不会改变行程。
  bool applyDimensions({required Size viewportSize, required Size contentSize, Offset correction = .zero}) {
    if (!mounted ||
        widget.viewportBuilder == null ||
        SchedulerBinding.instance.schedulerPhase != .persistentCallbacks) {
      return false;
    }
    final host = _viewportRenderObject;
    if (host is! RenderCustomViewport || !host.acceptsLayout) return false;
    if (!viewportSize.isFinite || viewportSize.width < 0 || viewportSize.height < 0) {
      throw ArgumentError.value(viewportSize, 'viewportSize');
    }
    if (!contentSize.isFinite || contentSize.width < 0 || contentSize.height < 0) {
      throw ArgumentError.value(contentSize, 'contentSize');
    }
    if (!correction.isFinite) throw ArgumentError.value(correction, 'correction');
    final before = offset2D;
    host.submit(viewportSize, contentSize, correction);
    return before == offset2D;
  }

  /// 按坐标定位；未指定的轴保持原来的动作。默认立即执行。
  Future<void> scrollTo({double? x, double? y, Duration duration = .zero, Curve curve = Curves.easeOut}) async {
    if (!mounted) return;
    Future<void>? move(ScrollHostPosition? p) {
      if (p == null || !p.hasDimensions) return null;
      final pixels = p.axis == .horizontal ? x : y;
      if (pixels == null || !pixels.isFinite) return null;
      if (p.measuring && duration <= Duration.zero && !p.moving) {
        return _layoutJump(p, pixels);
      }
      return p.animateTo(pixels, duration: duration, curve: curve);
    }

    // 两轴写入或动画启动全部完成后才允许监听器接管，后续 tick 仍独立提交。
    final together =
        !_writingXY && x?.isFinite == true && y?.isFinite == true && hasDimensions && _cross?.hasDimensions == true;
    final Future<void>? main, cross;
    if (together) _writingXY = true;
    try {
      main = move(_main);
      cross = move(_cross);
    } finally {
      if (together) {
        _writingXY = false;
        _commitMovement();
      }
    }
    if (main != null) await main;
    if (cross != null) await cross;
  }

  /// 按两个方向的相对位移移动，不打断未指定方向的动画。
  Future<void> scrollBy({double? x, double? y, Duration duration = .zero, Curve curve = Curves.easeOut}) => scrollTo(
    x: x == null ? null : offset2D.dx + x,
    y: y == null ? null : offset2D.dy + y,
    duration: duration,
    curve: curve,
  );

  /// 当前逻辑偏移，包含本帧布局校正。
  double get offset => _main.pixels;

  /// 每秒逻辑像素，沿滚动方向递增为正。
  double get velocity => _main.velocity;

  /// 实际滚动方向，包括 reverse 和文字方向。
  AxisDirection get axisDirection => _main.axisDirection;

  /// 当前主轴。
  Axis get axis => _main.axis;

  /// 是否已有可用的滚动范围。
  bool get hasDimensions => mounted && _main.hasDimensions;

  /// 主轴视口长度。
  double get viewportDimension => _main.viewportDimension;

  /// 起始偏移，可能为负。
  double get minScrollExtent => _main.minScrollExtent;

  /// 末端偏移。
  double get maxScrollExtent => _main.maxScrollExtent;

  /// 当前位置之前的内容长度。
  double get extentBefore => _main.extentBefore;

  /// 当前位置之后的内容长度。
  double get extentAfter => _main.extentAfter;

  /// 到达任一端点或越界。
  bool get atEdge => _main.atEdge;

  /// 当前是否越过合法范围。
  bool get outOfRange => _main.outOfRange;

  /// 位移监听。普通位移同步更新，布局导致的多次修正在帧尾合并。
  ValueListenable<double> get offsetListenable => _offset;

  /// 任一启用方向处于活动状态时为 true，拖动接惯性时不中断。
  ValueListenable<bool> get isScrolling => _activity ??= _Reading(_moving);

  bool get _moving => _main.moving || _cross?.moving == true;

  void _updateActivity() {
    if (_writingXY || !_active) return;
    if (SchedulerBinding.instance.schedulerPhase == .persistentCallbacks) {
      _schedule();
      return;
    }
    _activity?.value = _moving;
    _activity?.publish();
    _mainEvents.finishIfIdle();
    _crossEvents?.finishIfIdle();
  }

  /// 主轴首次布局前为 null。换主轴时原监听对象跟随新主轴。
  ValueListenable<({double viewport, double min, double max})?> get dimensions => _dimensions;

  /// 订阅固定物理轴，不会为了订阅而启用该轴。禁用时为 null，重新启用后沿用原监听。
  ValueListenable<({double viewport, double min, double max})?> dimensionsListenableOf(Axis axis) =>
      axis == .horizontal ? _horizontal ??= _Reading(dimensionsOf(axis)) : _vertical ??= _Reading(dimensionsOf(axis));

  /// 立即定位，尚未测量或数值非有限时忽略。
  void jumpTo(double pixels) {
    if (hasDimensions && pixels.isFinite) _main.jumpTo(pixels);
  }

  /// 按相对位移立即定位。
  void jumpBy(double delta) => jumpTo(offset + delta);

  /// 停止当前动作，同时完成尚未结束的动画 Future。
  void stop({Axis? axis}) {
    if (!mounted) return;
    if (axis == null || axis == _main.axis) _main.stop();
    if (axis == null || axis == _cross?.axis) _cross?.stop();
  }

  /// 在指定时长内定位，零时长等价于 jumpTo。
  Future<void> animateTo(double pixels, {required Duration duration, Curve curve = Curves.easeOut}) =>
      hasDimensions && pixels.isFinite ? _main.animateTo(pixels, duration: duration, curve: curve) : .value();

  /// 按相对位移动画定位。
  Future<void> animateBy(double delta, {required Duration duration, Curve curve = Curves.easeOut}) =>
      animateTo(offset + delta, duration: duration, curve: curve);

  /// 定位到真实起点，默认立即执行。
  Future<void> scrollToStart({Duration duration = .zero, Curve curve = Curves.easeOut}) =>
      animateTo(minScrollExtent, duration: duration, curve: curve);

  /// 定位到真实末端，默认立即执行。
  Future<void> scrollToEnd({Duration duration = .zero, Curve curve = Curves.easeOut}) =>
      animateTo(maxScrollExtent, duration: duration, curve: curve);

  /// 沿所有启用的轴显露已挂载后代。alignment 为 null 时取最短位移。
  Future<void> ensureVisible(
    BuildContext target, {
    double? alignment,
    Duration duration = .zero,
    Curve curve = Curves.ease,
  }) {
    if (!hasDimensions || !target.mounted) return .value();
    final box = target.findRenderObject();
    if (box == null || !box.attached) return .value();
    final frame = _sharedFrame(box);
    final main = _main.ensureVisible(box, frame: frame, alignment: alignment, duration: duration, curve: curve);
    final cross = _cross?.ensureVisible(box, frame: frame, alignment: alignment, duration: duration, curve: curve);
    return cross == null ? main : Future.wait([main, cross]).then((_) {});
  }

  /// 自定义布局可在 builder 中安放和正文联动的固定区域。只认本层内同时
  /// 包含目标和正文的 SDK 视口，不能把其他滚动区或外层的坐标拿来当作本层行程。
  RenderAbstractViewport? _sharedFrame(RenderObject target) {
    if (widget.viewportBuilder == null || widget.builder == null) return null;
    final body = _viewportRenderObject;
    if (body == null || !body.attached) return null;
    final host = context.findRenderObject();
    for (var node = target.parent; node != null && node != host; node = node.parent) {
      if (node == body) return null;
      if (node is! RenderAbstractViewport || node is ScrollViewport) continue;
      for (var parent = body.parent; parent != null && parent != host; parent = parent.parent) {
        if (parent == node) return node;
      }
    }
    return null;
  }

  RenderVirtualItems? _list(Key? key) =>
      mounted && widget._mixed ? VirtualViewport.findList(_viewportRenderObject, key) : null;

  /// 本层是否有唯一匹配的按需列表。多列表时需传入 VirtualList 自身的 key。
  bool hasList({Key? listKey}) => _list(listKey) != null;

  /// 在下一帧定位到业务行号；alignment 为 0 对齐起点，1 对齐末端。
  /// 多列表用 [listKey] 消歧，越界行号取当前首行或末行。
  /// 列表缺失、为空、卸载、目标被删除或被同轴新命令、[stop] 打断时返回 false。
  Future<bool> jumpToIndex(int index, {Key? listKey, double alignment = 0}) {
    if (!alignment.isFinite) return .value(false);
    return _list(listKey)?.revealIndex(index, alignment) ?? .value(false);
  }

  /// 通知在 index 处插入 count 行。下次布局跟随原可见内容，不自行修改业务数据。
  void notifyItemsInserted(int index, int count, {Key? listKey}) {
    if (count > 0) _list(listKey)?.shift(index, count);
  }

  /// 通知从 index 起移除 count 行。锚点本身被移除时跟随下一项。
  void notifyItemsRemoved(int index, int count, {Key? listKey}) {
    if (count > 0) _list(listKey)?.shift(index, -count);
  }

  /// 主动刷新当前视口。重复调用或与下拉重合时返回同一个请求 Future；未启用时安全完成。
  Future<void> showRefresh() => _refresh?.show() ?? .value();

  /// 提前收起指示器，不取消业务请求。
  void closeRefresh() => _refresh?.close();

  final _viewKey = GlobalKey();

  /// 只指向本层视口，不穿过 builder 查找别的滚动区。
  RenderObject? get _viewportRenderObject => _viewKey.currentContext?.findRenderObject();
  final _saved = RestorableDouble(0), _savedCross = RestorableDouble(0);
  final _savedHorizontal = RestorableBoolN(null);
  Object? _lastStored;
  // 只为显式参与 Tab 遍历的主滚动区保留焦点节点。
  FocusNode? _keyboard;
  Axis get _axis => widget.scrollAxis ?? .vertical;
  AxisDirection get _direction => getAxisDirectionFromAxisReverseAndDirectionality(context, _axis, widget.reverse);
  AxisDirection? get _crossDirection {
    if (widget.scrollAxis != null && !(_axis == .vertical ? widget.overflowX : widget.overflowY)) return null;
    if (_axis == .horizontal) return .down;
    return Directionality.maybeOf(context) == .rtl ? .left : .right;
  }

  ScrollBehavior get _behavior => widget.scrollBehavior ?? ScrollConfiguration.of(context);
  ScrollPhysics get _physics =>
      widget.physics ?? ComponentProvider.of(context).scrollPhysics(_behavior.getPlatform(context));
  late final _main = ScrollHostPosition.internal(this, widget.initialPixels, _direction, _physics);
  ScrollHostPosition? _cross;
  late ScrollInput _input = ScrollInput(_main, _cross);
  bool _loaded = false;

  void _changed() {
    _mainEvents.moved();
    _commitMovement();
  }

  void _pan() {
    _crossEvents?.moved();
    _commitMovement();
  }

  void _commitMovement() {
    if (_writingXY || !_active) return;
    if (SchedulerBinding.instance.schedulerPhase == .persistentCallbacks) {
      _schedule();
    } else {
      // 普通输入、动画只更新位移；布局命令仍需读同帧最终尺寸。
      _publish(measure: SchedulerBinding.instance.schedulerPhase == .postFrameCallbacks);
    }
  }

  @override
  String? get restorationId => widget.restorationId;

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    final stored = bucket?.contains('pixels') ?? false;
    registerForRestoration(_saved, 'pixels');
    registerForRestoration(_savedCross, 'crossPixels');
    registerForRestoration(_savedHorizontal, 'horizontal');
    if (stored) {
      final swap = _savedHorizontal.value != null && _savedHorizontal.value != (_axis == .horizontal);
      _main.correctBy((swap ? _savedCross.value : _saved.value) - _main.pixels);
      final cross = _cross;
      if (cross != null) cross.correctBy((swap ? _saved.value : _savedCross.value) - cross.pixels);
      _loaded = true;
    }
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    if (!_started) {
      _started = true;
      _main.isScrollingNotifier.addListener(_save);
      _main.isScrollingNotifier.addListener(_updateActivity);
      _main.dimensions.addListener(_publish);
      _main
        ..addListener(_changed)
        ..corrected = _schedule;
      _offset.value = offset;
      _offset.publish();
      _syncCross();
    }
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      if (!widget.keepOffset) return;
      final saved = PageStorage.maybeOf(context)?.readState(context);
      if (saved is double) _main.correctBy(saved - _main.pixels);
      if (saved is Offset) _restoreXY(saved);
    }
  }

  /// 用新配置解释双轴快照，等新约束就位后再夹断。
  void _restoreXY(Offset value) {
    final vertical = _axis == .vertical;
    _main.correctBy((vertical ? value.dy : value.dx) - _main.pixels);
    final cross = _cross;
    if (cross != null) cross.correctBy((vertical ? value.dx : value.dy) - cross.pixels);
  }

  /// 只在停稳且所有启用轴已完成测量时保存，避免把布局中间值或半份双轴结果写回。
  void _save() {
    final cross = _cross;
    if (!_active ||
        _writingXY ||
        !hasDimensions ||
        cross?.hasDimensions == false ||
        _main.isScrollingNotifier.value ||
        cross?.isScrollingNotifier.value == true ||
        _viewKey.currentContext == null ||
        restorePending) {
      return;
    }
    if (SchedulerBinding.instance.schedulerPhase == .persistentCallbacks) {
      _schedule();
      return;
    }
    if (widget.keepOffset) {
      final value = cross == null ? offset : offset2D;
      if (_lastStored != value) {
        _lastStored = value;
        PageStorage.maybeOf(context)?.writeState(context, value);
      }
    }
    final other = cross?.pixels ?? 0.0;
    final horizontal = cross == null ? null : axis == .horizontal;
    if (_saved.value == offset && _savedCross.value == other && _savedHorizontal.value == horizontal) return;
    _saved.value = offset;
    _savedCross.value = other;
    _savedHorizontal.value = horizontal;
    if (bucket != null) WidgetsBinding.instance.restorationManager.flushData();
  }

  /// 仅更换发生变化的副轴；主轴位置和正在使用的公开监听保持稳定。
  void _syncCross() {
    final direction = _crossDirection;
    final old = _cross;
    if (direction == old?.axisDirection) return;
    old
      ?..removeListener(_pan)
      ..corrected = null;
    old?.dimensions.removeListener(_publish);
    old?.isScrollingNotifier.removeListener(_save);
    old?.isScrollingNotifier.removeListener(_updateActivity);
    final next = _cross = direction == null ? null : ScrollHostPosition.internal(this, 0, direction, _physics);
    _crossEvents = next == null ? null : _AxisEvents(next);
    next
      ?..addListener(_pan)
      ..corrected = _schedule;
    next?.dimensions.addListener(_publish);
    next?.isScrollingNotifier.addListener(_save);
    next?.isScrollingNotifier.addListener(_updateActivity);
    if (old != null || _plane != null || _activity != null) _schedule();
    // GlobalKey 移接视口时会先按旧配置 attach，再收到新位置；等换绑完成再释放。
    if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  /// 构造类型或自定义正文根更换时，旧窗口的手势、行命令和动画不能接管新布局。
  void _resetViewport() {
    _mainEvents.reset();
    _crossEvents?.reset();
    _main.invalidateDimensions();
    _cross?.invalidateDimensions();
    _input.dispose();
    // 代理独立撤下正文时已在帧尾，不能让监听者再等一个可能不存在的帧。
    if (SchedulerBinding.instance.schedulerPhase == .postFrameCallbacks) {
      _publish();
    } else {
      _schedule();
    }
  }

  /// 装饰器可以不重建 Scroll 就撤下视口；同帧已换上新窗口时不能清掉新尺寸。
  void _onCustomUnmount() {
    if (mounted && widget.viewportBuilder != null && _viewKey.currentContext == null) _resetViewport();
  }

  @override
  void didUpdateWidget(Scroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._mixed != widget._mixed || (oldWidget.child == null) != (widget.child == null)) {
      _resetViewport();
    }
  }

  bool _free = false;

  @override
  Widget build(BuildContext context) {
    final direction = _direction;
    final free = widget.scrollAxis == null;
    if (_main.axisDirection != direction || _crossDirection != _cross?.axisDirection || _free != free) {
      if (_main.axisDirection != direction) _mainEvents.finishBeforeRebind();
      if (_crossDirection != _cross?.axisDirection) _crossEvents?.finishBeforeRebind();
      final previous = axis != _axis && _cross != null && _crossDirection != null ? offset2D : null;
      _input.dispose();
      _main.stop();
      _cross?.stop();
      _syncCross();
      if (previous != null) _restoreXY(previous);
      _schedule();
      _free = free;
      _input = ScrollInput(_main, _cross);
    }
    final behavior = _behavior;
    final physics = _physics;
    final devices = behavior.dragDevices;
    _main.bind(
      direction: direction,
      physics: physics,
      modifiers: behavior.pointerAxisModifiers,
      primary: widget.primary == true,
      childCount: widget.semanticChildCount,
      pinToEnd: widget.pinToEnd,
    );
    _cross?.bind(direction: _crossDirection!, physics: physics, modifiers: behavior.pointerAxisModifiers);
    _input.dismissKeyboard = widget.keyboardDismissBehavior == .onDrag;
    return Div(
      focusNode: widget.primary == true ? (_keyboard ??= FocusNode()) : null,
      event: _input.event(
        devices,
        keyboard: widget.primary == true,
        axis: widget.scrollAxis,
        // 默认连固定内边距也能接收滚轮和轨道悬停，不只命中缩小后的正文。
        behavior: widget.hitTestBehavior,
        dragStartBehavior: widget.dragStartBehavior,
        gestureSettings: MediaQuery.maybeGestureSettingsOf(context),
      ),
      child: Builder(builder: (context) => _buildViewport(context, devices, _viewKey)),
    );
  }

  @override
  void deactivate() {
    _active = false;
    _mainEvents.reset();
    _crossEvents?.reset();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _active = true;
    _rebind = true;
    _lastStored = null;
    _schedule();
  }

  /// 业务观察不得在布局中触发重建；回调只读取位置最终值。
  void _schedule() {
    if (_pending) return;
    _pending = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      if (mounted) _publish();
    });
  }

  /// 全部可读值已落定后再逐一通知。重入的命令会替换待发位移，不重播旧快照。
  void _publish({bool measure = true}) {
    if (!_active || _writingXY) return;
    _offset.value = offset;
    _plane?.value = offset2D;
    _activity?.value = _moving;
    if (measure) {
      _dimensions.value = dimensionsOf(axis);
      _horizontal?.value = dimensionsOf(.horizontal);
      _vertical?.value = dimensionsOf(.vertical);
    }
    _offset.publish();
    _plane?.publish();
    _activity?.publish();
    if (measure) {
      final rebind = _rebind;
      _rebind = false;
      _dimensions.publish();
      _horizontal?.publish(rebind: rebind);
      _vertical?.publish(rebind: rebind);
      _mainEvents.dimensions();
      _crossEvents?.dimensions();
    }
    _save();
    _mainEvents.flush();
    _crossEvents?.flush();
  }

  Widget _buildViewport(BuildContext context, Set<PointerDeviceKind> devices, Key key) {
    final components = ComponentProvider.of(context);
    final cross = _cross;
    final bar = widget.scrollbar ?? components.scrollbarBuilder(context);
    final effect = widget.overscrollBuilder ?? components.overscrollBuilder;
    if (widget.children.length > 1 && (!widget.spacing.isFinite || widget.spacing < 0)) {
      throw ArgumentError.value(widget.spacing, 'spacing', '列表间距必须非负且有限');
    }
    // 请求、动画属于滚动状态。不同布局各挂载自己的指示器，不移接旧渲染节点。
    Widget? refresh;
    if (widget.onRefresh case final callback?) {
      final refresher = widget.refresher ?? components.refresherBuilder(context);
      final motion = _refresh ??= _RefreshMotion(_main, refresher, callback);
      motion.update(refresher, callback);
      refresh = _ScrollRefresh(motion: motion);
    } else {
      _refresh?.dispose();
      _refresh = null;
    }
    final Widget viewport;
    if (widget.viewportBuilder case final build?) {
      viewport = CustomViewport(
        axisDirection: axisDirection,
        offset: _main,
        crossOffset: cross,
        clipBehavior: widget.clipBehavior,
        dragDevices: devices,
        hitTestBehavior: widget.hitTestBehavior,
        refresh: refresh,
        onReplace: _resetViewport,
        onUnmount: _onCustomUnmount,
        child: build(context, this),
      );
    } else if (widget.child case final child?) {
      viewport = SingleViewport(
        axisDirection: axisDirection,
        offset: _main,
        crossOffset: cross,
        clipBehavior: widget.clipBehavior,
        dragDevices: devices,
        hitTestBehavior: widget.hitTestBehavior,
        refresh: refresh,
        padding: widget.padding.resolve(Directionality.maybeOf(context)),
        child: child,
      );
    } else {
      viewport = VirtualViewport(
        axisDirection: axisDirection,
        offset: _main,
        crossOffset: cross,
        clipBehavior: widget.clipBehavior,
        dragDevices: devices,
        hitTestBehavior: widget.hitTestBehavior,
        refresh: refresh,
        segments: widget.children,
        padding: widget.padding.resolve(Directionality.maybeOf(context)),
        spacing: widget.children.length > 1 ? widget.spacing : 0,
        paintOrder: widget.paintOrder,
        scrollCacheExtent: widget.scrollCacheExtent,
      );
    }
    // 两轴共用实际裁剪窗口；builder 的固定留白不参与显露距离，仍由外层宿主接收输入。
    Widget body = KeyedSubtree(key: key, child: viewport);
    if (cross != null) body = ScrollAxisPort(position: cross, dragDevices: devices, child: body);
    Widget content = widget.builder?.call(context, body) ?? body;
    if (cross != null) content = cross.decorateOverscroll(effect, content);
    content = _main.decorateOverscroll(effect, content);
    content = bar.build(context, content, this, axis);
    return cross == null ? content : bar.build(context, content, this, cross.axis);
  }

  @override
  void dispose() {
    _refresh?.dispose();
    _refresh = null;
    _main.isScrollingNotifier.removeListener(_save);
    _cross?.isScrollingNotifier.removeListener(_save);
    _input.dispose();
    _main.dispose();
    _cross?.dispose();
    _keyboard?.dispose();
    _savedHorizontal.dispose();
    // 等永久卸载后再向外部轨道发失效，绝不在构建或 GlobalKey 暂时移接时发 null。
    if (_horizontal != null || _vertical != null) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _horizontal?.value = null;
        _vertical?.value = null;
        _horizontal?.publish();
        _vertical?.publish();
        _horizontal?.dispose();
        _vertical?.dispose();
      });
    }
    _savedCross.dispose();
    _saved.dispose();
    _activity?.dispose();
    _plane?.dispose();
    _offset.dispose();
    _dimensions.dispose();
    super.dispose();
  }
}
