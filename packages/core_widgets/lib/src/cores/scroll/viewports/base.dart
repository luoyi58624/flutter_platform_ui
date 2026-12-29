part of '../viewport.dart';

/// 视口的输入和通知边界。启用刷新时，最后一个节点是独立的指示器。
abstract class _BoxViewport extends MultiChildRenderObjectWidget {
  const _BoxViewport({
    super.key,
    required this.axisDirection,
    required this.offset,
    this.crossOffset,
    required this.clipBehavior,
    required this.dragDevices,
    required this.hitTestBehavior,
    required super.children,
  });

  final AxisDirection axisDirection;
  final ScrollHostPosition offset;

  /// 有副轴时，正文宽高由对应布局测量；两个方向共用一个读屏节点。
  final ScrollHostPosition? crossOffset;
  final Clip clipBehavior;
  final Set<PointerDeviceKind> dragDevices;
  final HitTestBehavior hitTestBehavior;

  @override
  MultiChildRenderObjectElement createElement() => _ViewportElement(this);
}

/// 三种布局各有且只有一处 SDK 深度边界；交叉轴、刷新器和装饰不计入。
class _ViewportElement extends MultiChildRenderObjectElement with NotifiableElementMixin, ViewportElementMixin {
  _ViewportElement(_BoxViewport super.widget);
}

class _ItemData extends ContainerBoxParentData<RenderBox> {}

/// 共用滚动范围、刷新间隙、裁剪和定位。具体视口只负责正文的测量和访问。
abstract class _RenderBoxViewport<T extends _BoxViewport> extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _ItemData>, _ScrollViewportMixin
    implements RefreshViewport {
  _RenderBoxViewport(this._view) {
    update(_view);
  }

  T _view;
  final _clip = LayerHandle<ClipRectLayer>();
  double _contentExtent = 0;
  double get _gap => offset.refreshGap;

  @override
  ScrollHostPosition get offset => _view.offset;
  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _view.crossOffset?.addListener(_onCross);
  }

  @override
  void detach() {
    _view.crossOffset?.removeListener(_onCross);
    super.detach();
  }

  /// 自定义正文自行投影，宿主仍需随副轴位移增减端点上的读屏动作。
  void _onCross() => markNeedsSemanticsUpdate();

  void update(T view) {
    final previous = _view;
    _view = view;
    dragDevices = view.dragDevices;
    acceptsEmptyHit = view.hitTestBehavior == .opaque;
    if (!identical(previous.offset, offset)) _offsetChanged(previous.offset);
    final crossChanged = previous.crossOffset != view.crossOffset;
    if (crossChanged && attached) {
      previous.crossOffset?.removeListener(_onCross);
      view.crossOffset?.addListener(_onCross);
    }
    if (crossChanged || !identical(previous.offset, offset) || previous.axisDirection != axisDirection) {
      markNeedsLayout();
    }
    if (previous.clipBehavior != view.clipBehavior) {
      markNeedsPaint();
      markNeedsSemanticsUpdate();
    }
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ItemData) child.parentData = _ItemData();
  }

  @override
  void _onScroll() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
    // 视口本身可能是尺寸边界。其几何不变时也要刷新窗口内子节点的相对坐标。
    if (owner?.semanticsOwner != null && hasSize) _visitBody((child) => child.markNeedsSemanticsUpdate());
    super._onScroll();
  }

  RenderBoxRefresh? get _refresh => lastChild is RenderBoxRefresh ? lastChild as RenderBoxRefresh : null;

  /// 让位式刷新只挤开主轴一次；已滚离起点时维持原先的可见内容。
  bool _syncGap(RenderBoxRefresh? refresh) {
    final gap = refresh?.gap ?? 0;
    if (gap == _gap) return false;
    if (offset.pixels > 0) offset.correctBy(math.max(-offset.pixels, gap - _gap));
    offset.refreshGap = gap;
    return true;
  }

  bool get _vertical => axis == .vertical;
  double _main(Size size) => _vertical ? size.height : size.width;
  double get _extent => _main(size);

  @override
  Size computeDryLayout(BoxConstraints constraints) => _measure(constraints, dry: true);

  @override
  void markNeedsRefreshLayout() => markNeedsLayout();

  Size _measure(BoxConstraints constraints, {required bool dry});

  bool get _needsClip => _view.clipBehavior != .none;

  @override
  Rect? describeApproximatePaintClip(RenderObject? child) => _needsClip ? Offset.zero & size : null;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_needsClip) {
      _clip.layer = null;
      _paintContents(context, offset);
    } else {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        _paintContents,
        clipBehavior: _view.clipBehavior,
        oldLayer: _clip.layer,
      );
    }
  }

  void _paintContents(PaintingContext context, Offset offset) {
    final refresh = _refresh;
    if (refresh != null && refresh.active && refresh.movesContent) context.paintChild(refresh, offset);
    _paintBody(context, offset);
    if (refresh != null && refresh.active && !refresh.movesContent) context.paintChild(refresh, offset);
  }

  void _paintBody(PaintingContext context, Offset offset);

  int? get _businessCount => position.semanticChildCount;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    final p = position;
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true
      ..hasImplicitScrolling = p.allowImplicitScrolling
      ..scrollPosition = p.pixels
      ..scrollExtentMin = p.minScrollExtent
      ..scrollExtentMax = p.maxScrollExtent
      ..scrollChildCount = _businessCount;
    _describeActions(config, p);
    if (_view.crossOffset case final cross?) _describeActions(config, cross);
  }

  /// 读屏的标量范围、当前位置和行号只描述主轴，方向动作分别服从各轴的行程和实际朝向。
  void _describeActions(SemanticsConfiguration config, ScrollHostPosition p) {
    if (!p.acceptsInput) return;
    void bind(AxisDirection direction, double delta) {
      void step() => p.animateTo(
        p.pixels + delta * p.viewportDimension * .8,
        duration: const .new(milliseconds: 160),
        curve: Curves.easeOut,
      );
      switch (direction) {
        case .down:
          config.onScrollUp = step;
        case .up:
          config.onScrollDown = step;
        case .right:
          config.onScrollLeft = step;
        case .left:
          config.onScrollRight = step;
      }
    }

    if (p.extentAfter > precisionErrorTolerance) bind(p.axisDirection, 1);
    if (p.extentBefore > precisionErrorTolerance) bind(flipAxisDirection(p.axisDirection), -1);
  }

  /// 取实际可见的最小业务序号，不把屏幕上方的预取项和分隔符报给读屏。
  @override
  void assembleSemanticsNode(SemanticsNode node, SemanticsConfiguration config, Iterable<SemanticsNode> children) {
    if (config.scrollChildCount != null) {
      int? first;
      for (final child in children) {
        final index = child.indexInParent;
        if (index != null && !child.flagsCollection.isHidden && (first == null || index < first)) first = index;
      }
      config.scrollIndex = first;
    }
    super.assembleSemanticsNode(node, config, children);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    _visitBody(visitor);
    if (_refresh case final refresh? when refresh.active) visitor(refresh);
  }

  void _visitBody(RenderObjectVisitor visitor);

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// 只有一个正文根时，绘制、命中、语义与显露都使用同一个投影。
abstract class _RenderBodyViewport<T extends _BoxViewport> extends _RenderBoxViewport<T> {
  _RenderBodyViewport(super.view);

  Offset get _origin;

  @override
  void _paintBody(PaintingContext context, Offset offset) => context.paintChild(firstChild!, offset + _origin);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => result.addWithPaintOffset(
    offset: _origin,
    position: position,
    hitTest: (result, local) => firstChild!.hitTest(result, position: local),
  );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child != firstChild) return;
    final origin = _origin;
    transform.translateByDouble(origin.dx, origin.dy, 0, 1);
  }

  @override
  bool paintsChild(RenderBox child) => child is RenderBoxRefresh ? child.active : true;

  @override
  void _visitBody(RenderObjectVisitor visitor) => visitor(firstChild!);
}
