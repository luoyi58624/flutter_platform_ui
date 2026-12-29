part of '../viewport.dart';

/// 一次构建的共享配置。位置可重绑方向，因此另留轴向快照供渲染层比较。
typedef ViewportConfig = ({
  AxisDirection axisDirection,
  ScrollHostPosition offset,
  ScrollHostPosition? crossOffset,
  Clip clipBehavior,
  Set<PointerDeviceKind> dragDevices,
  HitTestBehavior hitTestBehavior,
});

/// 视口的输入和通知边界。启用刷新时，最后一个节点是独立的指示器。
abstract class _BoxViewport extends MultiChildRenderObjectWidget {
  const _BoxViewport({super.key, required this.config, required super.children});

  final ViewportConfig config;
  AxisDirection get axisDirection => config.axisDirection;
  ScrollHostPosition get offset => config.offset;

  /// 有副轴时，正文宽高由对应布局测量；两个方向共用一个读屏节点。
  ScrollHostPosition? get crossOffset => config.crossOffset;
  Clip get clipBehavior => config.clipBehavior;

  @override
  MultiChildRenderObjectElement createElement() => _ViewportElement(this);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderBoxViewport<_BoxViewport>).update(this);
}

/// 三种布局各有且只有一处 SDK 深度边界；交叉轴、刷新器和装饰不计入。
class _ViewportElement extends MultiChildRenderObjectElement with NotifiableElementMixin, ViewportElementMixin {
  _ViewportElement(_BoxViewport super.widget);
}

class _ItemData extends ContainerBoxParentData<RenderBox> {}

/// 共用滚动范围、刷新间隙、裁剪和定位。具体视口只负责正文的测量和访问。
abstract class _RenderBoxViewport<T extends _BoxViewport> extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _ItemData>, _ScrollViewportMixin {
  _RenderBoxViewport(this._view);

  T _view;
  final _clip = LayerHandle<ClipRectLayer>();
  double _contentExtent = 0;
  double get _gap => offset.refreshGap;

  @override
  ViewportConfig get _config => _view.config;

  @override
  bool get isRepaintBoundary => true;

  @override
  ScrollHostPosition? get _secondary => _view.crossOffset;

  void update(T view) {
    final previous = _view;
    _view = view;
    _rebind(previous.offset, previous.crossOffset);
    if (previous.axisDirection != view.axisDirection) markNeedsLayout();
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
  double _cross(Size size) => _vertical ? size.width : size.height;
  double get _extent => _main(size);
  EdgeInsets get _padding => .zero;
  double get _mainPadding => _vertical ? _padding.vertical : _padding.horizontal;
  double get _crossPadding => _vertical ? _padding.horizontal : _padding.vertical;

  BoxConstraints _inner(BoxConstraints parent) => _padding == .zero ? parent : parent.deflate(_padding);

  /// 先扣留白。普通项继承交叉轴的松紧约束；允许溢出时两轴都按自然尺寸排版。
  BoxConstraints _ordinary(BoxConstraints parent) {
    if (_view.crossOffset != null) return const .new();
    final inner = _inner(parent);
    return _vertical ? inner.widthConstraints() : inner.heightConstraints();
  }

  double _intrinsic(Axis direction, double limit, double Function(RenderBox, double) measure) {
    final horizontal = direction == .horizontal;
    final inner = math.max(0.0, limit - (horizontal ? _padding.vertical : _padding.horizontal));
    return _intrinsicBody(direction, inner, measure) + (horizontal ? _padding.horizontal : _padding.vertical);
  }

  double _intrinsicBody(Axis direction, double inner, double Function(RenderBox, double) measure) =>
      measure(firstChild!, inner);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsic(.horizontal, height, (box, h) => box.getMinIntrinsicWidth(h));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsic(.horizontal, height, (box, h) => box.getMaxIntrinsicWidth(h));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsic(.vertical, width, (box, w) => box.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsic(.vertical, width, (box, w) => box.getMaxIntrinsicHeight(w));

  @override
  Size computeDryLayout(BoxConstraints constraints) => _measure(constraints, dry: true);

  Size _measure(BoxConstraints constraints, {required bool dry});

  bool get _needsClip => _view.clipBehavior != .none;

  @override
  Rect? describeApproximatePaintClip(RenderObject? child) => _needsClip ? Offset.zero & size : null;

  @override
  void paint(PaintingContext context, Offset offset) {
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      contentViewportRect,
      _paintContents,
      clipBehavior: _needsClip ? _view.clipBehavior : .none,
      oldLayer: _clip.layer,
    );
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
    final sign = p.reversed ? -1.0 : 1.0;
    final (before, after) = p.reversed ? (p.extentAfter, p.extentBefore) : (p.extentBefore, p.extentAfter);
    void step(double direction) => p.animateTo(
      p.pixels + direction * p.viewportDimension * .8,
      duration: const .new(milliseconds: 160),
      curve: Curves.easeOut,
    );
    if (p.axis == .vertical) {
      if (after > precisionErrorTolerance) config.onScrollUp = () => step(sign);
      if (before > precisionErrorTolerance) config.onScrollDown = () => step(-sign);
    } else {
      if (after > precisionErrorTolerance) config.onScrollLeft = () => step(sign);
      if (before > precisionErrorTolerance) config.onScrollRight = () => step(-sign);
    }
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

  /// 只在正文实际提交时更新两轴。刷新间隙单独变化时可复用上次主轴逻辑长度。
  void _submit(Size viewport, Size content, [Offset correction = .zero]) {
    _contentExtent = _main(content);
    final cross = _cross(viewport);
    _view.crossOffset?.applyDimensions(
      viewport: cross,
      max: math.max(0, _cross(content) - cross),
      correction: _vertical ? correction.dx : correction.dy,
    );
    _submitMain(_main(viewport), _vertical ? correction.dy : correction.dx);
  }

  void _submitMain(double viewport, [double correction = 0]) => offset.applyDimensions(
    viewport: viewport,
    max: math.max(0, _contentExtent + _gap - viewport),
    correction: correction,
  );

  @override
  void performLayout() {
    final refresh = _refresh;
    final gapChanged = _syncGap(refresh);
    do {
      size = _measure(constraints, dry: false);
      refresh?.layout(BoxConstraints.tight(size));
      _afterLayout(gapChanged);
    } while (_syncSelection());
  }

  void _afterLayout(bool gapChanged);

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
