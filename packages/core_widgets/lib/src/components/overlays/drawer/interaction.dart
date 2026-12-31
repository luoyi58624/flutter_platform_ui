part of 'drawer.dart';

/// 面板直接拖动和正文边界交接共用同一份进度、速度和取消逻辑。
mixin _DrawerInteraction<T> on PopupRoute<T> implements NestedScrollParent {
  AxisDirection get placement;
  DrawerScrollMode get nestedScrollMode;

  // 监听整个页面，位移和松手速度始终按面板本身的尺寸换算。
  late final _edge = placement.toAlignment;
  final _key = GlobalKey();
  bool _active = false;
  double _direction = 1;

  @override
  Axis get nestedScrollAxis => _edge.x == 0 ? .vertical : .horizontal;

  double get _extent {
    // Android 拉伸回弹可能在高刷拖动采样前标记面板待布局。拖动按屏幕上
    // 最近一次布局的尺寸换算，不能在此时通过 BuildContext.size 读取。
    final panel = _key.currentContext?.findRenderObject();
    if (panel is! RenderBox || !panel.attached || !panel.hasSize) return 0;
    return _edge.x == 0 ? panel.size.height * _edge.y : panel.size.width * _edge.x;
  }

  /// 只返回面板实际消耗的像素，超过全开位置的余量仍能交还给列表。
  double _move(double delta) {
    if (!isCurrent) return 0;
    final extent = _extent;
    if (extent == 0) return 0;
    final start = controller!.value;
    final end = (start - delta / extent).clamp(0.0, 1.0);
    if (start == end) return 0;
    _active = true;
    controller!.value = end;
    return (start - end) * extent;
  }

  /// 正常松手根据进度和速度决定关闭或回弹；取消没有速度，始终回弹。
  void _release([double? speed]) {
    if (!_active || !isCurrent) return;
    _active = false;
    final extent = _extent;
    if (speed != null && extent != 0 && controller!.value - speed / extent < .5) {
      navigator!.pop();
    } else {
      controller!.fling(springDescription: _DrawerRoute._spring);
    }
  }

  // 轻点和拖动可能有重叠的容差。同一次松手不能既让面板回弹，又点击遮罩。
  bool _dragged = false;
  void _tapBarrier() {
    if (!_dragged && isCurrent) navigator!.maybePop();
  }

  // 全页监听拖动，面板外的轻点穿透到路由遮罩。
  Widget _wrap(Widget child) {
    final side = placement.isHorizontal;
    // 起拖前的位移只用于识别手势，避免首帧补偿这段距离造成跳动。
    void update(DragEventDetails e) {
      final moved = _move(e.remainingPrimaryDelta(nestedScrollAxis));
      // 内层可以先消费位移。面板真正移动时才认领指针，取消跟手移动的行内点击。
      if (moved != 0 && !_dragged) {
        _dragged = true;
        e.eagerGesture();
      }
    }

    void end(DragEventDetails e) {
      _dragged = true;
      _release(e.primaryVelocity);
    }

    void cancel(PointerEvent _) => _release();
    return Div(
      event: Event(
        behavior: .translucent,
        config: .touchDrag,
        onPointerDown: (_) => _dragged = false,
        onHorizontalDragUpdate: side ? update : null,
        onHorizontalDragEnd: side ? end : null,
        onHorizontalDragCancel: side ? cancel : null,
        onVerticalDragUpdate: side ? null : update,
        onVerticalDragEnd: side ? null : end,
        onVerticalDragCancel: side ? null : cancel,
      ),
      child: NestedScroll(parent: this, child: child),
    );
  }

  @override
  void onNestedScrollStart(Axis axis, ScrollDeltaSource source) {}
  @override
  bool canConsumeNestedPreScroll(double delta, ScrollDeltaSource source) => false;

  // 只要正文离开过关闭边界，本次拖动就不能再从正文切回抽屉（双向连续除外）。
  ScrollState? _edgeScroll;

  bool _atClosingEdge(ScrollState state) {
    final axis = nestedScrollAxis;
    final bounds = state.dimensionsOf(axis);
    if (bounds == null) return false;
    final offset = axis == .vertical ? state.offset2D.dy : state.offset2D.dx;
    final distance = state.axisDirectionOf(axis) == placement ? offset - bounds.min : bounds.max - offset;
    return offset >= bounds.min && offset <= bounds.max && distance < 1 / View.of(state.context).devicePixelRatio;
  }

  @override
  void onNestedScrollStartFrom(ScrollState state, Axis axis, ScrollDeltaSource source) {
    _direction = axisDirectionIsReversed(state.axisDirectionOf(axis)!) ? -1 : 1;
    _edgeScroll = _atClosingEdge(state) ? state : null;
  }

  @override
  double onNestedPreScroll(double delta, ScrollDeltaSource source) {
    if (source != .touchDrag) return 0;
    // post 在列表写入像素前调用，在这里能看到上一帧正文是否真的滚动了。
    final state = _edgeScroll;
    if (state != null && !_atClosingEdge(state)) _edgeScroll = null;
    if (!_active && controller!.value == 1) return 0;

    final consumed = _direction * _move(_direction * delta);
    if (nestedScrollMode == .locked) return delta;
    // 恰好推到全开时仍可反拖，只有多出的位移交给正文后才让出松手速度。
    if (controller!.value == 1 && (delta - consumed).abs() > precisionErrorTolerance) {
      _active = false;
    }
    return consumed;
  }

  @override
  double onNestedPostScroll(double delta, ScrollDeltaSource source) {
    if (source != .touchDrag) return 0;
    if (_edgeScroll == null && nestedScrollMode != .continuous) return 0;
    return _direction * _move(_direction * delta);
  }

  @override
  double onNestedPreFling(double velocity) {
    if (!_active) return velocity;
    _release(_direction * velocity);
    return 0;
  }

  @override
  void onNestedScrollCancel() => _release();

  @override
  void onNestedScrollEnd() {
    _edgeScroll = null;
    // 正常松手已经结算，滚动被其他活动打断时也要让抽屉归位。
    _release();
  }
}
