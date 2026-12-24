part of '../viewport.dart';

/// 单个正文的自适应视口。刷新指示器单独挂载，不参与正文的尺寸和语义索引计算。
final class SingleScrollViewport extends _BoxViewport {
  SingleScrollViewport({
    super.key,
    required super.axisDirection,
    required super.offset,
    required super.clipBehavior,
    required super.dragDevices,
    required super.hitTestBehavior,
    required Widget? refresh,
    required Widget? child,
  }) : super(children: [?child, ?refresh]);

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderSingleScrollViewport(this);

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) {
    (renderObject as _RenderSingleScrollViewport).update(this);
  }
}

final class _RenderSingleScrollViewport extends _RenderBoxViewport<SingleScrollViewport> {
  _RenderSingleScrollViewport(super.view);

  RenderBox? get _body => firstChild is RenderBoxRefresh ? null : firstChild;

  // 内容完全位于视口内时不创建裁剪层，允许阴影等装饰绘制到边界外。
  @override
  bool get _needsClip =>
      super._needsClip && (_refresh?.active == true || _start > 0 || _contentExtent - _start > _extent);

  @override
  double computeMinIntrinsicWidth(double height) => _body?.getMinIntrinsicWidth(height) ?? 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _body?.getMaxIntrinsicWidth(height) ?? 0;

  @override
  double computeMinIntrinsicHeight(double width) => _body?.getMinIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) => _body?.getMaxIntrinsicHeight(width) ?? 0;

  /// 仅解除主轴约束。交叉轴保留父级的最小值和最大值，不强制撑满。
  @override
  Size _measure(BoxConstraints constraints, {required bool dry}) {
    final body = _body;
    if (body == null) {
      if (!dry) _contentExtent = 0;
      return constraints.smallest;
    }
    final inner = _vertical ? constraints.widthConstraints() : constraints.heightConstraints();
    if (dry) return constraints.constrain(body.getDryLayout(inner));
    body.layout(inner, parentUsesSize: true);
    _contentExtent = _main(body.size);
    return constraints.constrain(body.size);
  }

  /// 反向滚动从正文末端对齐；绘制、命中和选区定位共用同一位移。
  Offset get _origin {
    final main = axisDirectionIsReversed(axisDirection) ? _extent - _contentExtent + _start : -_start;
    return _vertical ? Offset(0, main) : Offset(main, 0);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child is RenderBoxRefresh) return;
    final origin = _origin;
    transform.translateByDouble(origin.dx, origin.dy, 0, 1);
  }

  @override
  bool paintsChild(RenderBox child) => child is RenderBoxRefresh ? child.active : true;

  @override
  void _paintBody(PaintingContext context, Offset offset) {
    final body = _body;
    if (body != null) context.paintChild(body, offset + _origin);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final body = _body;
    if (body == null) return false;
    return result.addWithPaintOffset(
      offset: _origin,
      position: position,
      hitTest: (result, local) => body.hitTest(result, position: local),
    );
  }

  @override
  void _visitBody(RenderObjectVisitor visitor) {
    final body = _body;
    if (body != null) visitor(body);
  }
}
