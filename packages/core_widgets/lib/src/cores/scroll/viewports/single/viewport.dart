part of '../../viewport.dart';

/// 一个普通内容盒的视口。正文直接挂载在视口下，刷新指示器是可选的独立末项。
final class SingleViewport extends _BoxViewport {
  SingleViewport({
    super.key,
    required super.axisDirection,
    required super.offset,
    required super.dragDevices,
    super.clipBehavior = .hardEdge,
    super.hitTestBehavior = .opaque,
    required Widget child,
    required this.padding,
    this.crossOffset,
    Widget? refresh,
  }) : assert(padding.isNonNegative && padding.horizontal.isFinite && padding.vertical.isFinite),
       super(children: [child, ?refresh]);

  /// 已按阅读方向解析的内容留白，计入滚动范围，不缩小裁剪窗口。
  final EdgeInsets padding;

  /// 非空时解除正文交叉轴的尺寸上限，同时跟踪该轴的位移。
  final ScrollHostPosition? crossOffset;

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderSingleViewport(this);

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) {
    (renderObject as _RenderSingleViewport).update(this);
  }
}

final class _RenderSingleViewport extends _RenderBodyViewport<SingleViewport> {
  _RenderSingleViewport(super.view);

  EdgeInsets get _padding => _view.padding;
  double _cross(Size value) => _vertical ? value.width : value.height;
  double _crossExtent = 0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _view.crossOffset?.addListener(_onScroll);
  }

  @override
  void detach() {
    _view.crossOffset?.removeListener(_onScroll);
    super.detach();
  }

  @override
  void update(SingleViewport view) {
    final previous = _view.crossOffset;
    final replaced = previous != view.crossOffset;
    if (replaced && attached) previous?.removeListener(_onScroll);
    if (replaced || _padding != view.padding) markNeedsLayout();
    super.update(view);
    if (replaced && attached) view.crossOffset?.addListener(_onScroll);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      firstChild!.getMinIntrinsicWidth(math.max(0, height - _padding.vertical)) + _padding.horizontal;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      firstChild!.getMaxIntrinsicWidth(math.max(0, height - _padding.vertical)) + _padding.horizontal;

  @override
  double computeMinIntrinsicHeight(double width) =>
      firstChild!.getMinIntrinsicHeight(math.max(0, width - _padding.horizontal)) + _padding.vertical;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      firstChild!.getMaxIntrinsicHeight(math.max(0, width - _padding.horizontal)) + _padding.vertical;

  /// 先扣留白，再只保留受限交叉轴的原始松紧约束。干布局不改写正文尺寸和行程。
  @override
  Size _measure(BoxConstraints constraints, {required bool dry}) {
    final body = firstChild!;
    if (body is VirtualSegment) {
      throw FlutterError('Scroll.single 只接受普通盒子，虚拟段请放入 Scroll(children: […])。');
    }
    if (dry && constraints.isTight) return constraints.smallest;
    final inner = _padding == .zero ? constraints : constraints.deflate(_padding);
    final BoxConstraints budget = _view.crossOffset != null
        ? const .new()
        : _vertical
        ? inner.widthConstraints()
        : inner.heightConstraints();
    if (!dry) body.layout(budget, parentUsesSize: true);
    final content = _padding.inflateSize(dry ? body.getDryLayout(budget) : body.size);
    if (!dry) {
      _contentExtent = _main(content);
      _crossExtent = _cross(content);
    }
    return constraints.constrain(content);
  }

  @override
  void performLayout() {
    final refresh = _refresh;
    _syncGap(refresh);
    do {
      size = _measure(constraints, dry: false);
      refresh?.layout(BoxConstraints.tight(size));
      // 正文不按位置开窗。夹断后的实际偏移直接用于绘制和命中，不必为了夹断再量一次。
      final cross = _cross(size);
      _view.crossOffset?.applyDimensions(viewport: cross, max: math.max(0, _crossExtent - cross));
      offset.applyDimensions(viewport: _extent, max: math.max(0, _contentExtent + _gap - _extent));
    } while (_syncSelection());
  }

  // 完整容纳正文时不额外裁掉阴影；任一方向越界、发生位移或显示刷新器时再按配置裁剪。
  @override
  bool get _needsClip =>
      super._needsClip &&
      (_refresh?.active == true ||
          offset.pixels != 0 ||
          (_view.crossOffset?.pixels ?? 0) != 0 ||
          _contentExtent > _extent ||
          _crossExtent > _cross(size));

  /// 两个方向共用一次物理坐标投影。反向从末边对齐，刷新间隙只作用于主轴。
  @override
  Offset get _origin {
    final x = _vertical ? _view.crossOffset : offset;
    final y = _vertical ? offset : _view.crossOffset;
    final dx = (x?.pixels ?? 0) - (_vertical ? 0 : _gap);
    final dy = (y?.pixels ?? 0) - (_vertical ? _gap : 0);
    final body = firstChild!.size;
    return .new(
      x?.reversed == true ? size.width - body.width - _padding.right + dx : _padding.left - dx,
      y?.reversed == true ? size.height - body.height - _padding.bottom + dy : _padding.top - dy,
    );
  }
}
