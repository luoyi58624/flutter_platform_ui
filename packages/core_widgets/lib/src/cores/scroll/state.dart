part of 'scroll.dart';

/// 已测量的视口长度和可滚动范围（逻辑像素）；中心布局的 min 可以小于零。
typedef ScrollDimensions = ({double viewport, double min, double max});

/// 只下发稳定 State 身份，不把逐帧偏移变成 InheritedWidget 依赖。
class _ScrollStateScope extends InheritedWidget {
  const _ScrollStateScope(this.state, {required super.child});
  final ScrollState state;

  @override
  bool updateShouldNotify(_ScrollStateScope oldWidget) => !identical(state, oldWidget.state);
}

/// 用 `GlobalKey<ScrollState>` 从父级控制，或在正文后代通过 Scroll.of 获取。
/// 所有命令都写入同一主轴位置，不保存第二份待执行的滚动命令。
class ScrollState extends ScrollHostState<Scroll> {
  Refresher? _refresh;
  final _offset = ValueNotifier(0.0);
  final _motion = ValueNotifier(ScrollMotion.idle);
  final _dimensions = ValueNotifier<ScrollDimensions?>(null);
  bool _bound = false, _pending = false;

  @override
  ScrollHost configureHost() => widget._configure(context, this);

  /// 当前逻辑偏移，包含本帧布局校正。
  double get offset => position.pixels;

  /// 每秒逻辑像素，沿滚动方向递增为正。
  double get velocity => position.velocity;

  /// 实际滚动方向，包括 reverse 和文字方向。
  AxisDirection get axisDirection => position.axisDirection;

  /// 当前主轴。
  Axis get axis => position.axis;

  /// 是否已有可用的滚动范围。
  bool get hasDimensions => mounted && position.hasDimensions;

  /// 主轴视口长度。
  double get viewportDimension => position.viewportDimension;

  /// 起始偏移，可能为负。
  double get minScrollExtent => position.minScrollExtent;

  /// 末端偏移。
  double get maxScrollExtent => position.maxScrollExtent;

  /// 当前位置之前的内容长度。
  double get extentBefore => position.extentBefore;

  /// 当前位置之后的内容长度。
  double get extentAfter => position.extentAfter;

  /// 到达任一端点或越界。
  bool get atEdge => position.atEdge;

  /// 当前是否越过合法范围。
  bool get outOfRange => position.outOfRange;

  /// 位移监听。普通位移同步更新，布局导致的多次修正在帧尾合并。
  ValueListenable<double> get offsetListenable => _offset;

  /// 拖动接惯性期间持续为 true。
  ValueListenable<bool> get isScrolling => position.isScrollingNotifier;

  /// 当前运动阶段。仅阶段切换时通知。
  ValueListenable<ScrollMotion> get motion => _motion;

  /// 首次布局前为 null。相同的视口和范围不重复通知。
  ValueListenable<ScrollDimensions?> get dimensions => _dimensions;

  /// 立即定位，尚未测量或数值非有限时忽略。
  void jumpTo(double pixels) {
    if (hasDimensions && pixels.isFinite) position.jumpTo(pixels);
  }

  /// 按相对位移立即定位。
  void jumpBy(double delta) => jumpTo(offset + delta);

  /// 停止当前动作，同时完成尚未结束的动画 Future。
  void stop() {
    if (mounted) position.stop();
  }

  /// 在指定时长内定位，零时长等价于 jumpTo。
  Future<void> animateTo(double pixels, {required Duration duration, Curve curve = Curves.easeOut}) =>
      hasDimensions && pixels.isFinite ? position.animateTo(pixels, duration: duration, curve: curve) : .value();

  /// 按相对位移动画定位。
  Future<void> animateBy(double delta, {required Duration duration, Curve curve = Curves.easeOut}) =>
      animateTo(offset + delta, duration: duration, curve: curve);

  /// 定位到真实起点，默认立即执行。
  Future<void> scrollToStart({Duration duration = .zero, Curve curve = Curves.easeOut}) =>
      animateTo(minScrollExtent, duration: duration, curve: curve);

  /// 定位到真实末端，默认立即执行。
  Future<void> scrollToEnd({Duration duration = .zero, Curve curve = Curves.easeOut}) =>
      animateTo(maxScrollExtent, duration: duration, curve: curve);

  /// 仅沿当前主轴显露已挂载后代。alignment 为 null 时取最短位移。
  Future<void> ensureVisible(
    BuildContext target, {
    double? alignment,
    Duration duration = .zero,
    Curve curve = Curves.ease,
  }) {
    if (!hasDimensions || !target.mounted) return .value();
    final box = target.findRenderObject();
    if (box == null || !box.attached) return .value();
    return position.ensureVisible(box, alignment: alignment, duration: duration, curve: curve);
  }

  /// 触发当前刷新器；同一次请求共享 Future。
  Future<void> refresh() => _refresh?.show() ?? .value();

  /// 提前收起指示器，不取消业务请求。
  void closeRefresh() => _refresh?.close();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bound) return;
    _bound = true;
    _offset.value = offset;
    position
      ..addListener(_move)
      ..motionChanged = _phase
      ..corrected = _schedule;
    position.dimensions.addListener(_publish);
  }

  void _move() => _offset.value = offset;
  void _phase() {
    if (SchedulerBinding.instance.schedulerPhase == .persistentCallbacks) {
      _schedule();
    } else {
      _motion.value = position.motion;
    }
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

  void _publish() {
    _move();
    _phase();
    _dimensions.value = hasDimensions
        ? (viewport: viewportDimension, min: minScrollExtent, max: maxScrollExtent)
        : null;
  }

  @override
  Widget build(BuildContext context) => _ScrollStateScope(this, child: super.build(context));

  @override
  void dispose() {
    _refresh = null;
    position
      ..removeListener(_move)
      ..motionChanged = null
      ..corrected = null;
    position.dimensions.removeListener(_publish);
    _offset.dispose();
    _motion.dispose();
    _dimensions.dispose();
    super.dispose();
  }
}
