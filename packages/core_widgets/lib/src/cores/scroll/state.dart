part of 'scroll.dart';

/// 已测量的视口长度和可滚动范围（逻辑像素）。
typedef _Dimensions = ({double viewport, double min, double max});

/// 控制一个 [Scroll]，读取它的位置、监听滚动，或让它滚到指定位置。
///
/// 在滚动区域内用 [Scroll.of] 获取；在外部可以通过 `GlobalKey<ScrollState>` 的
/// `currentState` 获取。不需要另外创建滚动控制器。
class ScrollState extends State<Scroll> with TickerProviderStateMixin, RestorationMixin {
  // ── 位置和范围 ──

  /// 主要滚动方向。默认是竖向；自由拖动时也按竖向排列内容。
  Axis get axis => _main.axis;

  /// 内容从哪一边开始排列。会考虑反向滚动和当前文字方向。
  AxisDirection get axisDirection => _main.direction;

  /// 指定方向的实际滚动朝向。如果这一层不能沿该轴滚动，返回 null。
  AxisDirection? axisDirectionOf(Axis direction) => _enabled(direction)?.direction;

  /// 沿主轴从起点滚过的距离，单位是逻辑像素。普通竖向列表向下翻页时，这个值会增大。
  double get offset => _main.pixels;

  /// 横向和竖向各滚过了多少。未开启的方向为 0，布局期间读取的是本轮校正后的位置。
  Offset get offset2D {
    final cross = _cross?.pixels ?? 0;
    return axis == .vertical ? .new(cross, offset) : .new(offset, cross);
  }

  /// 主轴当前的滚动速度，单位是逻辑像素/秒。正数表示正在向末尾移动。
  double get velocity => _main.velocity;

  /// 是否已测出滚动范围。首次布局前和正文被移除后为 false。
  bool get hasDimensions => mounted && _main.range != null;

  /// 窗口沿主轴的可见长度。竖向列表里是窗口高度，不是所有行的总高度。
  double get viewportDimension => _main.range?.viewport ?? 0;

  /// 主轴起点对应的位置，可能为负数。
  double get minScrollExtent => _main.range?.min ?? 0;

  /// 主轴能滚到的最远位置，不是内容总长。例如 1000 高的内容放在 300 高的窗口里，通常是 700。
  double get maxScrollExtent => _main.range?.max ?? 0;

  /// 窗口前面还有多长的内容。普通竖向列表中就是上方已经滚过去的距离。
  double get extentBefore => math.max(0, offset - minScrollExtent);

  /// 距离滚到底还剩多少。比如小于 200 个逻辑像素时，可以提前加载下一页。
  double get extentAfter => math.max(0, maxScrollExtent - offset);

  /// 是否已经到达或越过主轴的任一端。
  bool get atEdge => offset <= minScrollExtent || offset >= maxScrollExtent;

  /// 是否暂时超出了正常滚动范围，例如列表正在回弹时。
  bool get outOfRange => _outside(_main);

  /// 读取某个方向的窗口长度、起点和终点。该方向未开启或还没完成布局时返回 null。
  ({double viewport, double min, double max})? dimensionsOf(Axis direction) =>
      mounted ? _enabled(direction)?.range : null;

  // ── 监听变化 ──

  /// 监听主轴位置。普通滚动会立即通知；同一帧布局导致的多次调整合并到帧尾通知。
  ValueListenable<double> get offsetListenable => _offset;

  /// 同时监听横向和竖向位置。一次立即设置两个坐标时，只通知一次最终位置。
  ValueListenable<Offset> get offset2DListenable => _plane ??= _Reading(offset2D);

  /// 任一方向正在拖动或执行滚动动画时为 true。松手后继续滑动时不会短暂变为 false。
  ValueListenable<bool> get isScrolling => _activity ??= _Reading(_moving);

  /// 监听主轴窗口长度和可滚动范围。首次布局前为 null；切换主轴后自动监听新主轴。
  ValueListenable<({double viewport, double min, double max})?> get dimensions => _dimensions;

  /// 只监听指定方向的尺寸，例如让横向滚动条始终读取宽度。
  /// 关闭该方向时值变为 null，再次开启后不用重新订阅。
  ValueListenable<({double viewport, double min, double max})?> dimensionsListenableOf(Axis axis) =>
      axis == .horizontal ? _horizontal ??= _Reading(dimensionsOf(axis)) : _vertical ??= _Reading(dimensionsOf(axis));

  // ── 按距离滚动 ──

  /// 立即滚到主轴的指定位置。超出范围时停在边界；还没布局或数值不是有限数时不移动。
  void jumpTo(double pixels) {
    if (hasDimensions && pixels.isFinite) _jump(_main, pixels);
  }

  /// 从当前位置立即移动 [delta] 个逻辑像素。负数往起点方向移动。
  void jumpBy(double delta) => jumpTo(offset + delta);

  /// 用 [duration] 指定的时间滚到主轴位置 [pixels]。时长为零时立即跳转。
  Future<void> animateTo(double pixels, {required Duration duration, Curve curve = Curves.easeOut}) =>
      hasDimensions && pixels.isFinite ? _animate(_main, pixels, duration, curve) : .value();

  /// 从当前位置再滚动 [delta] 个逻辑像素，正数向末尾，负数向起点。
  Future<void> animateBy(double delta, {required Duration duration, Curve curve = Curves.easeOut}) =>
      animateTo(offset + delta, duration: duration, curve: curve);

  /// 滚到主轴起点。默认立即到达，传入 [duration] 可以播放动画。
  Future<void> scrollToStart({Duration duration = .zero, Curve curve = Curves.easeOut}) =>
      animateTo(minScrollExtent, duration: duration, curve: curve);

  /// 滚到主轴末尾，例如打开聊天记录后查看最新消息。默认立即到达。
  Future<void> scrollToEnd({Duration duration = .zero, Curve curve = Curves.easeOut}) =>
      animateTo(maxScrollExtent, duration: duration, curve: curve);

  /// 滚到指定的横向位置 [x] 或竖向位置 [y]，不传的方向保持原样。
  /// 例如 `scrollTo(x: 120)` 只横向滚动，不打断正在进行的纵向动画。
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

  /// 从当前位置继续移动。例如 `scrollBy(y: 100)` 会在普通竖向列表里再向下滚 100 个逻辑像素。
  Future<void> scrollBy({double? x, double? y, Duration duration = .zero, Curve curve = Curves.easeOut}) => scrollTo(
    x: x == null ? null : offset2D.dx + x,
    y: y == null ? null : offset2D.dy + y,
    duration: duration,
    curve: curve,
  );

  /// 停止滚动，并让等待中的动画 Future 完成。不传 [axis] 时同时停止两个方向。
  void stop({Axis? axis}) {
    if (!mounted || _disposed) return;
    if (axis == null || axis == _main.axis) _begin(_main, .idle);
    if (_cross case final p? when axis == null || axis == p.axis) _begin(p, .idle);
  }

  // ── 定位控件和列表行 ──

  /// 只滚动当前这一层，让 [target] 对应的控件出现在窗口内。
  ///
  /// 默认走最短距离，控件已经完整可见时不移动。指定 [alignment] 后会尽量对齐：
  /// 普通竖向列表中，0 表示顶部，0.5 表示居中，1 表示底部。
  ///
  /// [target] 必须是已经创建的后代控件的 context。要让外层页面也一起滚动，
  /// 请用 [Scroll.reveal]；只有行号、还没有目标控件时，请用 [jumpToIndex]。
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
    final customFrame = widget.builder != null && widget._viewportType == CustomViewport;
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

  /// 当前滚动区域里能否找到唯一一个可按行号定位的虚拟列表。
  /// 如果有多个列表，用 [listKey] 指定列表本身的 key，而不是某一行的 key。
  bool hasList({Key? listKey}) => _list(listKey) != null;

  /// 把虚拟列表中下标为 [index] 的那一行滚到可见区域。下标从 0 开始，不算分隔线。
  /// 例如 `jumpToIndex(499)` 会定位第 500 条数据，即使这一行还没有创建。
  ///
  /// 默认尽量对齐窗口起点，[alignment] 为 0.5 时居中，为 1 时对齐末端。
  /// 超出范围的行号会取第一行或最后一行。多个列表时传入列表本身的 [listKey]。
  ///
  /// 布局完成并到达目标时返回 true。找不到列表、列表为空、目标被删除、
  /// 视口卸载或请求被 [stop] 或新的同轴滚动命令打断时，返回 false。
  Future<bool> jumpToIndex(int index, {Key? listKey, double alignment = 0}) {
    if (!alignment.isFinite) return .value(false);
    return _list(listKey)?.revealIndex(this, index, alignment) ?? .value(false);
  }

  /// 告诉列表：数据已从 [index] 处插入 [count] 行。下次布局会尽量保持原来的阅读位置。
  /// 这个方法不会替你修改数据或重建列表。
  void notifyItemsInserted(int index, int count, {Key? listKey}) {
    if (count > 0) _list(listKey)?.shift(index, count);
  }

  /// 告诉列表：数据已从 [index] 处删除 [count] 行。如果正在看的行被删，尽量让下一行接上来。
  /// 这个方法不会替你修改数据或重建列表。
  void notifyItemsRemoved(int index, int count, {Key? listKey}) {
    if (count > 0) _list(listKey)?.shift(index, -count);
  }

  // ── 下拉刷新 ──

  /// 不用手动下拉，直接触发 [Scroll.onRefresh] 并显示刷新指示器。
  /// 刷新期间重复调用会得到同一个 Future。没有配置刷新或窗口还没准备好时，不发起请求。
  Future<void> showRefresh() => _refresh?.show() ?? .value();

  /// 收起刷新指示器，但不会取消已经发出的网络请求或其他刷新任务。
  void closeRefresh() => _refresh?.close();

  // ── 自定义视口和外部输入 ──

  /// 告诉 [Scroll.viewport] 窗口有多大、全部内容有多大。只在正文的 `performLayout` 中调用。
  ///
  /// [viewportSize] 是可见区域的大小，[contentSize] 是完整内容的大小，不包含刷新指示器留出的距离。
  /// 如果上方内容变高，需要让用户正在看的内容留在原处，可以通过 [correction] 补上位置差。
  /// 同一笔差值只传一次。
  ///
  /// 有效布局中返回 false 表示位置发生了变化。重新读取 [offset2D]，用新位置确定本帧要显示的内容。
  /// 非自定义视口、已卸载或帧外调用也会返回 false，但不会更新滚动范围。
  /// 尺寸必须有限且非负，校正量必须有限。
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

  /// 把外部控件收到的滚轮信号交给这一层，例如鼠标停在固定表头时仍能滚动表格。
  /// 返回 true 表示已处理。[verticalAsHorizontal] 允许横向区域用竖向滚轮左右滚动。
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

  // ── 内部状态 ──

  // 物理轴的数据和监听身份稳定；只在实际使用到另一轴时分配。
  _ScrollData? _x, _y, _cross;
  late _ScrollData _main;
  late ScrollPhysics _physics;
  late ScrollBehavior _behavior;
  bool _free = false;
  bool _implicit = true, _measuringCross = false;
  double _ratio = 1;
  ({double target, double Function() scale}) Function(double pixels, double velocity)? _snap;
  VoidCallback? _cancelRow;

  final _offset = _Reading(0.0);
  _Reading<Offset>? _plane;
  _Reading<bool>? _activity;
  final _dimensions = _Reading<_Dimensions?>(null);
  _Reading<_Dimensions?>? _horizontal, _vertical;
  bool _active = true, _writingXY = false, _rebind = false;
  bool _pending = false;
  bool _disposed = false;

  _RefreshMotion? _refresh;
  double _gap = 0;
  NestedScrollNode? _nested;
  // 只为显式参与 Tab 遍历的主滚动区保留焦点节点。
  FocusNode? _keyboard;

  // 换窗时必须同时退出未起拖的候选和已起拖的换指链，不能仅忽略旧 Move。
  final _pointers = <int, VoidCallback?>{};
  DragEventDetails? _down;
  bool _includeStart = false;
  bool _cancelled = false;
  double _previousMain = 0, _previousCross = 0;
  Duration _lastMotion = .zero;
  _Drag? _drag, _pan;
  (PointerCancelEvent, Offset)? _interrupted;

  final _viewKey = GlobalKey();
  final _saved = RestorableDouble(0), _savedCross = RestorableDouble(0);
  // 仅双轴数据记录保存时的主轴。单轴和没有标记的旧数据仍按当前主副轴解释。
  final _savedHorizontal = RestorableBoolN(null);
  Object? _lastStored;
  bool _loaded = false;

  _ScrollData _data(Axis a) => a == .horizontal ? _x ??= .new(a) : _y ??= .new(a);
  _ScrollData? _enabled(Axis a) => a == axis ? _main : _cross;
  bool get _moving => !_main.instant && _main.active.value || _cross?.instant == false && _cross!.active.value;

  /// 只指向本层视口，不穿过 builder 查找别的滚动区。
  RenderObject? get _viewportRenderObject => _viewKey.currentContext?.findRenderObject();

  // 新构建器执行时上一帧的正文可能还未卸载，不能把行命令交给旧视口。
  RenderVirtualItems? _list(Key? key) =>
      mounted && widget._viewportType == VirtualViewport ? VirtualViewport.findList(_viewportRenderObject, key) : null;

  // ── 生命周期 ──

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

  @override
  void didUpdateWidget(Scroll oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._viewportType != widget._viewportType) _resetViewport();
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

  // ── 位置恢复与保存 ──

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

  // ── 状态通知 ──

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

  // ── 轴向和视口切换 ──

  Axis get _axis => widget.scrollAxis ?? .vertical;
  AxisDirection get _direction => getAxisDirectionFromAxisReverseAndDirectionality(context, _axis, widget.reverse);
  AxisDirection? get _crossDirection {
    if (widget.scrollAxis != null && !(_axis == .vertical ? widget.overflowX : widget.overflowY)) return null;
    if (_axis == .horizontal) return .down;
    return Directionality.maybeOf(context) == .rtl ? .left : .right;
  }

  /// 切换主轴时双轴宿主保留 XY；单轴之间沿用逻辑偏移。旧轴退出时同时失效尺寸与活动。
  void _bindAxes(AxisDirection direction, AxisDirection? cross, double initial) {
    _main = _data(axisDirectionToAxis(direction))
      ..direction = direction
      ..pixels = initial;
    _cross = cross == null ? null : (_data(axisDirectionToAxis(cross))..direction = cross);
    _free = widget.scrollAxis == null;
  }

  /// 保留仍然可用的坐标，结束旧方向的动作，再按新方向绑定。
  void _updateAxes() {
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

  // ── 构建 ──

  @override
  Widget build(BuildContext context) {
    _updateAxes();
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
      child: Builder(builder: _buildViewport),
    );
  }

  ViewportConfig get _viewportConfig => (
    axisDirection: axisDirection,
    state: this,
    onUnmount: widget.builder == null ? null : _onViewportUnmount,
    crossAxis: _cross?.axis,
    clipBehavior: widget.clipBehavior,
    dragDevices: _behavior.dragDevices,
    hitTestBehavior: widget.hitTestBehavior,
  );

  Widget? get _indicator => _refresh == null ? null : _ScrollRefresh(motion: _refresh!);

  Widget _buildViewport(BuildContext context) {
    final components = ComponentProvider.of(context);
    final cross = _cross;
    final bar = widget.scrollbar ?? components.scrollbarBuilder(context);
    final effect = widget.overscrollBuilder ?? components.overscrollBuilder;

    // 请求、动画属于滚动状态。不同布局各挂载自己的指示器，不移接旧渲染节点。
    if (widget.onRefresh case final callback?) {
      final refresher = widget.refresher ?? components.refresherBuilder(context);
      final motion = _refresh ??= _RefreshMotion(this, refresher, callback);
      motion.update(refresher, callback);
    } else {
      _refresh?.dispose();
      _refresh = null;
    }

    var viewport = widget.viewportBuilder(context, this);
    if (widget._viewportType == CustomViewport) {
      viewport = CustomViewport(
        config: _viewportConfig,
        refresh: _indicator,
        onReplace: _resetViewport,
        child: viewport,
      );
    }

    // 两轴共用实际裁剪窗口；builder 的固定留白不参与显露距离，仍由外层宿主接收输入。
    Widget body = KeyedSubtree(key: _viewKey, child: viewport);
    if (cross != null) body = ScrollAxisPort(config: _viewportConfig, child: body);
    Widget content = widget.builder?.call(context, body) ?? body;
    if (cross != null) content = _decorateOverscroll(cross, effect, content);
    content = _decorateOverscroll(_main, effect, content);
    content = bar.build(context, content, this, axis);
    return cross == null ? content : bar.build(context, content, this, cross.axis);
  }
}
