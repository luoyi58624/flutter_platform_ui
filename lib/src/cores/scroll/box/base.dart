part of '../viewport.dart';

/// 两类盒视口共用滚动输入和通知边界。启用刷新时，最后一个节点是独立的指示器。
abstract class _BoxViewport extends MultiChildRenderObjectWidget {
  const _BoxViewport({
    super.key,
    required this.axisDirection,
    required this.offset,
    required this.clipBehavior,
    required this.dragDevices,
    required this.hitTestBehavior,
    required super.children,
  });

  final AxisDirection axisDirection;
  final ViewportOffset offset;
  final Clip clipBehavior;
  final Set<PointerDeviceKind> dragDevices;
  final HitTestBehavior hitTestBehavior;

  @override
  MultiChildRenderObjectElement createElement() => _BoxViewportElement(this);
}

class _BoxViewportElement extends MultiChildRenderObjectElement with NotifiableElementMixin, ViewportElementMixin {
  _BoxViewportElement(_BoxViewport super.widget);
}

class _ItemData extends ContainerBoxParentData<RenderBox> {
  int index = 0;
}

/// 共用滚动范围、刷新间隙、裁剪和定位。具体视口只负责正文的测量和访问。
abstract class _RenderBoxViewport<T extends _BoxViewport> extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _ItemData>, _ScrollViewportMixin
    implements RenderAbstractViewport, RefreshViewport {
  _RenderBoxViewport(this._view) {
    update(_view);
  }

  T _view;
  final _clip = LayerHandle<ClipRectLayer>();
  double _contentExtent = 0;
  double _gap = 0;
  BoxConstraints? _measuredConstraints;

  @override
  ViewportOffset get offset => _view.offset;
  @override
  AxisDirection get axisDirection => _view.axisDirection;
  @override
  Axis get axis => axisDirectionToAxis(axisDirection);
  @override
  bool get isRepaintBoundary => true;

  void update(T view) {
    final previous = _view;
    _view = view;
    dragDevices = view.dragDevices;
    acceptsEmptyHit = view.hitTestBehavior == HitTestBehavior.opaque;
    if (!identical(previous.offset, offset)) _offsetChanged(previous.offset);
    if (!identical(previous.offset, offset) || previous.axisDirection != axisDirection) {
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
    super._onScroll();
  }

  RenderBoxRefresh? get _refresh => lastChild is RenderBoxRefresh ? lastChild as RenderBoxRefresh : null;
  bool get _vertical => axis == Axis.vertical;
  double _main(Size size) => _vertical ? size.height : size.width;
  double get _extent => _main(size);
  double get _start => offset.pixels - _gap;

  @override
  Size computeDryLayout(BoxConstraints constraints) => _measure(constraints, dry: true);

  @override
  void markNeedsLayout() {
    _measuredConstraints = null;
    super.markNeedsLayout();
  }

  // 指示器不参与正文尺寸计算，拉出和回位只改滚动范围与绘制偏移。
  @override
  void markNeedsRefreshLayout() => super.markNeedsLayout();

  /// 实际布局时还需将含内边距的正文长度写入 [_contentExtent]，不计刷新间隙。
  Size _measure(BoxConstraints constraints, {required bool dry});

  @override
  void performLayout() {
    do {
      if (_measuredConstraints != constraints) {
        size = _measure(constraints, dry: false);
        _measuredConstraints = constraints;
      }
      final refresh = _refresh;
      refresh?.layout(BoxConstraints.tight(size));
      final gap = refresh?.gap ?? 0;
      if (gap != _gap && offset.hasPixels && offset.pixels > precisionErrorTolerance) {
        // 在正文中途触发或结束刷新，抵消视口外间隙的变化。
        offset.correctBy(math.max(-offset.pixels, gap - _gap));
      }
      _gap = gap;
      offset.applyViewportDimension(_extent);
      final max = math.max(0.0, _contentExtent + gap - _extent);
      // 首次定位或正文缩短时，同帧把已失效的偏移收回，正常的越界回弹仍由物理处理。
      if (!position.hasContentDimensions || max < position.maxScrollExtent) {
        if (offset.pixels > max) offset.correctBy(max - offset.pixels);
      }
      // 位置被物理修正时再提交一次尺寸，不需要重新测量常驻子项。
      if (!offset.applyContentDimensions(0, max)) offset.applyContentDimensions(0, max);
      if (!_syncSelection()) break;
      _measuredConstraints = null;
    } while (true);
  }

  bool get _needsClip => _view.clipBehavior != Clip.none;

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

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.addTagForChildren(RenderViewport.useTwoPaneSemantics);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    _visitBody(visitor);
    if (_refresh case final refresh? when refresh.active) visitor(refresh);
  }

  void _visitBody(RenderObjectVisitor visitor);

  @override
  RevealedOffset getOffsetToReveal(RenderObject target, double alignment, {Rect? rect, Axis? axis}) {
    // 全部子项都保留真实变换，可直接从目标现在的视口坐标求出所需位移。
    final bounds = MatrixUtils.transformRect(target.getTransformTo(this), rect ?? target.paintBounds);
    final leading = switch (axisDirection) {
      AxisDirection.down => bounds.top,
      AxisDirection.up => size.height - bounds.bottom,
      AxisDirection.right => bounds.left,
      AxisDirection.left => size.width - bounds.right,
    };
    final delta = leading - (_extent - _main(bounds.size)) * alignment;
    final shift = axisDirectionIsReversed(axisDirection) ? delta : -delta;
    return RevealedOffset(
      offset: offset.pixels + delta,
      rect: bounds.shift(_vertical ? Offset(0, shift) : Offset(shift, 0)),
    );
  }

  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    if (!offset.allowImplicitScrolling) {
      super.showOnScreen(descendant: descendant, rect: rect, duration: duration, curve: curve);
      return;
    }
    final visible = RenderViewportBase.showInViewport(
      descendant: descendant,
      viewport: this,
      offset: offset,
      rect: rect,
      duration: duration,
      curve: curve,
    );
    super.showOnScreen(rect: visible, duration: duration, curve: curve);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
