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
  bool _active = true, _writingXY = false, _rebind = false;
  bool _pending = false;

  _Reading<Offset>? _plane;
  _Reading<bool>? _activity;

  // 物理轴的数据和监听身份稳定；只在实际使用到另一轴时分配。
  _ScrollData? _x, _y, _cross;
  late _ScrollData _main;
  _ScrollData _data(Axis a) => a == .horizontal ? _x ??= .new(a) : _y ??= .new(a);
  _ScrollData? _enabled(Axis a) => a == axis ? _main : _cross;

  late ScrollPhysics _physics;
  late ScrollBehavior _behavior;
  double _gap = 0, _ratio = 1;
  bool _disposed = false, _implicit = true, _measuringCross = false;
  ({double target, double Function() scale}) Function(double pixels, double velocity)? _snap;
  VoidCallback? _cancelRow;
  NestedScrollNode? _nested, _edge;
  // 换窗时必须同时退出未起拖的候选和已起拖的换指链，不能仅忽略旧 Move。
  final _pointers = <int, VoidCallback?>{};
  DragEventDetails? _down;
  bool _includeStart = false;
  bool _cancelled = false;
  double _previousMain = 0, _previousCross = 0;
  Duration _lastMotion = .zero;
  _Drag? _drag, _pan;
  (PointerCancelEvent, Offset)? _interrupted;

  /// 读取某一轴的实际方向，未启用该轴时返回 null。
  AxisDirection? axisDirectionOf(Axis direction) => _enabled(direction)?.direction;

  /// 把外置轨道收到的信号交给对应轴；未消费时仍可由祖先处理。
  /// 横向条带可选择把没有横向分量的纵向滚轮作为横移。
  bool handlePointerSignal(
    Axis axis,
    PointerSignalEvent event,
    PointerEventDetails details, {
    bool verticalAsHorizontal = false,
  }) {
    if (!mounted) return false;
    final p = _enabled(axis);
    if (p == null) return false;
    if (routeSignal(axis, event, details)) return true;
    if (!verticalAsHorizontal ||
        axis != .horizontal ||
        event is! PointerScrollEvent ||
        event.scrollDelta.dx != 0 ||
        details.defaultPrevented ||
        !acceptsInput(axis)) {
      return false;
    }
    final delta = details.remainingDelta.dy;
    if (!delta.isFinite || delta == 0) return false;
    final amount = _sign(p) * delta;
    if ((_bound(p, p.pixels + amount) - p.pixels).abs() <= .01) return false;
    details.consumePrimaryDelta(.vertical, delta);
    _jump(p, p.pixels + amount, .wheel);
    return true;
  }

  /// 当前两个方向的逻辑偏移，包含布局校正。未启用的方向为零。
  Offset get offset2D {
    final cross = _cross?.pixels ?? 0;
    return axis == .vertical ? .new(cross, offset) : .new(offset, cross);
  }

  /// 二维位移监听。只在调用方订阅二维坐标时分配，同一次立即双轴定位只发布一次最终坐标。
  ValueListenable<Offset> get offset2DListenable => _plane ??= _Reading(offset2D);

  /// 返回指定方向的实际视口与行程。未启用或尚未布局时返回 null。
  ({double viewport, double min, double max})? dimensionsOf(Axis direction) =>
      mounted ? _enabled(direction)?.range : null;

  /// [Scroll.viewport] 的唯一正文布局在 performLayout 中提交真实窗口及完整内容尺寸。
  ///
  /// 两个尺寸均须有限且非负，内容不包含宿主提供的刷新间隙。[correction] 是本轮
  /// 测量产生的物理 X/Y 逻辑偏移增量，只能消费一次。返回 false 时，按 [offset2D]
  /// 重选当前窗口；纯绘制位移不必重新测量。不要在 build、干布局、绘制或异步回调中调用。
  /// 非自定义视口、已卸载或帧外调用返回 false，不会改变行程。
  bool applyDimensions({required Size viewportSize, required Size contentSize, Offset correction = .zero}) {
    if (!mounted || SchedulerBinding.instance.schedulerPhase != .persistentCallbacks) return false;
    final host = _viewportRenderObject;
    if (host is! RenderCustomViewport || !host.acceptsLayout) return false;
    void check(Size size, String name) {
      if (!size.isFinite || size.width < 0 || size.height < 0) throw ArgumentError.value(size, name);
    }

    check(viewportSize, 'viewportSize');
    check(contentSize, 'contentSize');
    if (!correction.isFinite) throw ArgumentError.value(correction, 'correction');
    final before = offset2D;
    host.submit(viewportSize, contentSize, correction);
    return before == offset2D;
  }

  /// 按坐标定位；未指定的轴保持原来的动作。默认立即执行。
  Future<void> scrollTo({double? x, double? y, Duration duration = .zero, Curve curve = Curves.easeOut}) async {
    if (!mounted) return;
    Future<void>? move(_ScrollData? p) {
      if (p == null || p.range == null) return null;
      final pixels = p.axis == .horizontal ? x : y;
      if (pixels == null || !pixels.isFinite) return null;
      if (p == _cross && _measuringCross && duration <= .zero && !movingOn(p.axis)) {
        // 测量修订共用本帧，停止或接管会清除第一次有效写入的起点。
        final delta = pixels - p.pixels;
        if (!delta.isFinite || delta == 0 && p.layoutStart == null) return null;
        p.layoutStart ??= p.pixels;
        _correct(p, delta);
        return SchedulerBinding.instance.endOfFrame;
      }
      return _animate(p, pixels, duration, curve);
    }

    // 两轴同时指定才需要延迟发布，后续动画帧各自提交。
    final batch = !_writingXY && x?.isFinite == true && y?.isFinite == true && _cross?.range != null;
    final Future<void>? main, cross;
    if (batch) _writingXY = true;
    try {
      main = move(_main);
      cross = move(_cross);
    } finally {
      if (batch) {
        _writingXY = false;
        _publish();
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
  AxisDirection get axisDirection => _main.direction;

  /// 当前主轴。
  Axis get axis => _main.axis;

  /// 是否已有可用的滚动范围。
  bool get hasDimensions => mounted && _main.range != null;

  /// 主轴视口长度。
  double get viewportDimension => _main.range?.viewport ?? 0;

  /// 起始偏移，可能为负。
  double get minScrollExtent => _main.range?.min ?? 0;

  /// 末端偏移。
  double get maxScrollExtent => _main.range?.max ?? 0;

  /// 当前位置之前的内容长度。
  double get extentBefore => math.max(0, offset - minScrollExtent);

  /// 当前位置之后的内容长度。
  double get extentAfter => math.max(0, maxScrollExtent - offset);

  /// 到达任一端点或越界。
  bool get atEdge => offset <= minScrollExtent || offset >= maxScrollExtent;

  /// 当前是否越过合法范围。
  bool get outOfRange => _outside(_main);

  /// 位移监听。普通位移同步更新，布局导致的多次修正在帧尾合并。
  ValueListenable<double> get offsetListenable => _offset;

  /// 任一启用方向处于活动状态时为 true，拖动接惯性时不中断。
  ValueListenable<bool> get isScrolling => _activity ??= _Reading(_moving);

  bool get _moving => !_main.instant && _main.active.value || _cross?.instant == false && _cross!.active.value;

  /// 主轴首次布局前为 null。换主轴时原监听对象跟随新主轴。
  ValueListenable<({double viewport, double min, double max})?> get dimensions => _dimensions;

  /// 订阅固定物理轴，不会为了订阅而启用该轴。禁用时为 null，重新启用后沿用原监听。
  ValueListenable<({double viewport, double min, double max})?> dimensionsListenableOf(Axis axis) =>
      axis == .horizontal ? _horizontal ??= _Reading(dimensionsOf(axis)) : _vertical ??= _Reading(dimensionsOf(axis));

  /// 立即定位，尚未测量或数值非有限时忽略。
  void jumpTo(double pixels) {
    if (hasDimensions && pixels.isFinite) _jump(_main, pixels);
  }

  /// 按相对位移立即定位。
  void jumpBy(double delta) => jumpTo(offset + delta);

  /// 停止当前动作，同时完成尚未结束的动画 Future。
  void stop({Axis? axis}) {
    if (!mounted || _disposed) return;
    if (axis == null || axis == _main.axis) _begin(_main, .idle);
    if (_cross case final p? when axis == null || axis == p.axis) _begin(p, .idle);
  }

  /// 在指定时长内定位，零时长等价于 jumpTo。
  Future<void> animateTo(double pixels, {required Duration duration, Curve curve = Curves.easeOut}) =>
      hasDimensions && pixels.isFinite ? _animate(_main, pixels, duration, curve) : .value();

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
    // 两轴只向上查一次；自定义固定区必须与正文共用 SDK 窗口，不能借用外层的行程。
    final host = context.findRenderObject();
    final customFrame = widget.viewportBuilder != null && widget.builder != null;
    RenderAbstractViewport? main, other;
    for (var p = box.parent; p != null && p != host; p = p.parent) {
      if (p is ScrollViewport) {
        if (p.state != this) continue;
        if (p.axis == axis) {
          main = p;
        } else {
          other = p;
        }
        if (other != null || main != null && _cross == null) break;
      } else if (customFrame && main == null && p is RenderAbstractViewport) {
        for (var node = _viewportRenderObject?.parent; node != null && node != host; node = node.parent) {
          if (node == p) main = other = p;
        }
        if (main != null) break;
      }
    }
    final first = main == null ? null : _reveal(_main, main, box, alignment, duration, curve);
    if (other == null || _cross?.range == null) return first ?? .value();
    final second = _reveal(_cross!, other, box, alignment, duration, curve);
    return first == null ? second : Future.wait([first, second]).then((_) {});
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
  // 仅双轴数据记录保存时的主轴。单轴和没有标记的旧数据仍按当前主副轴解释。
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

  bool _loaded = false;

  @override
  String? get restorationId => widget.restorationId;

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    final stored = bucket?.contains('pixels') ?? false;
    registerForRestoration(_saved, 'pixels');
    registerForRestoration(_savedCross, 'crossPixels');
    registerForRestoration(_savedHorizontal, 'horizontal');
    if (!stored) return;
    _loaded = true;
    final horizontal = _savedHorizontal.value ?? (_axis == .horizontal);
    final main = _saved.value, cross = _savedCross.value;
    _restoreXY(horizontal ? .new(main, cross) : .new(cross, main));
  }

  @override
  void didChangeDependencies() {
    if (!_loaded) {
      _bindAxes(_direction, _crossDirection, widget.initialPixels);
      _offset.value = offset;
      _offset.publish();
    }
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      if (!widget.keepOffset) return;
      final saved = PageStorage.maybeOf(context)?.readState(context);
      if (saved is double) correctLayout(saved - _main.pixels);
      if (saved is Offset) _restoreXY(saved);
      _lastStored = saved ?? (_cross == null ? offset : offset2D);
    }
  }

  /// 用新配置解释双轴快照，等新约束就位后再夹断。
  void _restoreXY(Offset value) {
    final vertical = _axis == .vertical;
    correctLayout((vertical ? value.dy : value.dx) - _main.pixels);
    final cross = _cross;
    if (cross != null) _correct(cross, (vertical ? value.dx : value.dy) - cross.pixels);
  }

  /// 只在停稳且所有启用轴已完成测量时保存，避免把布局中间值或半份双轴结果写回。
  void _save() {
    final cross = _cross;
    if (!hasDimensions || cross != null && cross.range == null || restorePending || _viewKey.currentContext == null) {
      return;
    }
    if (_main.active.value || cross?.active.value == true) return;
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
    // 行定位可能在最后一帧的帧尾才完成，此时未必还有下一帧触发系统序列化。
    if (bucket != null) WidgetsBinding.instance.restorationManager.flushData();
  }

  /// 切换主轴时双轴宿主保留 XY；单轴之间沿用逻辑偏移。旧轴退出时同时失效尺寸与活动。
  void _bindAxes(AxisDirection direction, AxisDirection? cross, double initial) {
    _main = _data(axisDirectionToAxis(direction))
      ..direction = direction
      ..pixels = initial;
    _cross = cross == null ? null : (_data(axisDirectionToAxis(cross))..direction = cross);
    _free = widget.scrollAxis == null;
  }

  void _resetViewport() {
    _finishBeforeRebind(_main);
    if (_cross case final p?) _finishBeforeRebind(p);
    _main.range = null;
    _cross?.range = null;
    stop();
    _disposeInput();
    // 代理独立撤下正文时已在帧尾，不能让监听者再等一个可能不存在的帧。
    _publish();
  }

  /// 装饰器可以不重建 Scroll 就撤下视口；同帧已换上新窗口时不能清掉新尺寸。
  void _onViewportUnmount() {
    if (mounted && _viewKey.currentContext == null) _resetViewport();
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
    final direction = _direction, cross = _crossDirection;
    final free = widget.scrollAxis == null;
    if (_main.direction != direction || cross != _cross?.direction || _free != free) {
      final previous = axis != _axis && _cross != null && cross != null ? offset2D : null;
      final initial = offset;
      _disposeInput();
      if (_main.direction != direction) _finishBeforeRebind(_main);
      if (cross != _cross?.direction && _cross != null) _finishBeforeRebind(_cross!);
      stop();
      if (_main.direction != direction) {
        _main.range = null;
        _main.pixels = 0;
      }
      if (_cross case final old? when old.direction != cross) {
        old.range = null;
        old.pixels = 0;
      }
      _bindAxes(direction, cross, initial);
      if (previous != null) _restoreXY(previous);
      _schedule();
    }
    _behavior = widget.scrollBehavior ?? ScrollConfiguration.of(context);
    _physics = widget.physics ?? ComponentProvider.of(context).scrollPhysics(_behavior.getPlatform(context));
    _ratio = View.of(context).devicePixelRatio;
    _nested = nestedScrollNodeOf(context);
    final devices = _behavior.dragDevices;
    if (!_physics.allowUserScrolling || _down != null && !devices.contains(_down!.pointerEvent.kind)) {
      _disposeInput();
      if (_main.motion == .drag) stop(axis: axis);
      if (_cross case final p? when p.motion == .drag) stop(axis: p.axis);
    }
    return Div(
      focusNode: widget.primary == true ? (_keyboard ??= FocusNode()) : null,
      event: _event(devices),
      child: Builder(builder: (context) => _buildViewport(context, devices)),
    );
  }

  @override
  void deactivate() {
    _active = false;
    _resetEvents(_main);
    _resetEvents(_cross);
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
  void _publish({bool activityOnly = false}) {
    if (!_active || _writingXY) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == .persistentCallbacks) return _schedule();
    final measure = !activityOnly && phase == .postFrameCallbacks;
    if (!activityOnly) {
      _offset.value = offset;
      _plane?.value = offset2D;
    }
    _activity?.value = _moving;
    if (measure) {
      _dimensions.value = _main.range;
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
      _sendMetrics(_main);
      if (_cross != null) _sendMetrics(_cross!);
    }
    _save();
    _flush(_main, activityOnly);
    if (_cross != null) _flush(_cross!, activityOnly);
  }

  Widget _buildViewport(BuildContext context, Set<PointerDeviceKind> devices) {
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
      final motion = _refresh ??= _RefreshMotion(this, refresher, callback);
      motion.update(refresher, callback);
      refresh = _ScrollRefresh(motion: motion);
    } else {
      _refresh?.dispose();
      _refresh = null;
    }
    final Widget viewport;
    final padding = widget.padding.resolve(Directionality.maybeOf(context));
    final ViewportConfig config = (
      axisDirection: axisDirection,
      state: this,
      onUnmount: widget.builder == null ? null : _onViewportUnmount,
      crossAxis: cross?.axis,
      clipBehavior: widget.clipBehavior,
      dragDevices: devices,
      hitTestBehavior: widget.hitTestBehavior,
    );
    if (widget.viewportBuilder case final build?) {
      viewport = CustomViewport(
        config: config,
        refresh: refresh,
        onReplace: _resetViewport,
        child: build(context, this),
      );
    } else if (widget.child case final child?) {
      viewport = SingleViewport(config: config, refresh: refresh, padding: padding, child: child);
    } else {
      viewport = VirtualViewport(
        config: config,
        refresh: refresh,
        segments: widget.children,
        padding: padding,
        spacing: widget.children.length > 1 ? widget.spacing : 0,
        paintOrder: widget.paintOrder,
      );
    }
    // 两轴共用实际裁剪窗口；builder 的固定留白不参与显露距离，仍由外层宿主接收输入。
    Widget body = KeyedSubtree(key: _viewKey, child: viewport);
    if (cross != null) body = ScrollAxisPort(config: config, child: body);
    Widget content = widget.builder?.call(context, body) ?? body;
    if (cross != null) content = _decorateOverscroll(cross, effect, content);
    content = _decorateOverscroll(_main, effect, content);
    content = bar.build(context, content, this, axis);
    return cross == null ? content : bar.build(context, content, this, cross.axis);
  }

  @override
  void dispose() {
    _refresh?.dispose();
    _refresh = null;
    _disposeInput();
    _disposed = true;
    _releaseData(_x);
    _releaseData(_y);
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
