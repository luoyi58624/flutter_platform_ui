part of 'index.dart';

/// 指示器依赖刷新状态，在渲染对象创建后直接挂载为唯一子节点。
final class _RefreshElement extends RenderObjectElement {
  _RefreshElement(ScrollRefresh super.widget);

  Element? _indicator;

  @override
  RenderBoxRefresh get renderObject => super.renderObject as RenderBoxRefresh;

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
  void update(ScrollRefresh newWidget) {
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

/// 视口可单独更新刷新间隙，避免拉动期间每帧遍历所有常驻项。
abstract interface class RefreshViewport {
  void markNeedsRefreshLayout();
}

/// 负责刷新状态和指示器绘制，间隙由父视口或 Sliver 计入滚动范围。
final class RenderBoxRefresh extends RenderProxyBox {
  RenderBoxRefresh._(this._motion, this._controller);

  final _RefreshMotion _motion;
  final _clip = LayerHandle<ClipRectLayer>();
  ElRefreshController? _controller;

  /// 让位式先画指示器再画正文，悬浮式最后画指示器。
  bool get movesContent => _motion.refresher.movesContent;

  double get gap => _motion.gap;
  bool get active => _motion.active;

  set refresher(ElRefresher value) {
    if (value.movesContent != movesContent) parent?.markNeedsLayout();
    _motion.refresher = value;
  }

  // 更换物理时 Scrollable 会重建位置，刷新请求和动画仍归同一个指示器。
  set position(ElScrollHostPosition value) {
    final old = _motion.position;
    if (identical(old, value)) return;
    if (attached) old.removeEdgeParticipant(_motion);
    if (old.context.vsync != value.context.vsync) _motion._settle.resync(value.context.vsync);
    _motion.position = value;
    if (attached) value.addEdgeParticipant(_motion);
  }

  set controller(ElRefreshController? value) {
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
