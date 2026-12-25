part of 'host.dart';

/// 三种控件都只投影锚点。子树在屏幕坐标中按自身尺寸布局，绘制和命中使用同一次合成的位移。
typedef ChromeLocation = Offset? Function(Matrix4 transform, Size size, Rect? clip);

class const _Position(
  final LayerLink link,
  final ChromeLocation locate, {
  super.key,
  final ValueGetter<Offset>? hiddenPosition,
  final bool Function(Offset)? accepts,
  required super.child,
  final bool visible = true,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderPosition createRenderObject(BuildContext context) => _RenderPosition(this);
  @override
  void updateRenderObject(BuildContext context, _RenderPosition renderObject) => renderObject.update(this);
}

/// 合成时才知道反馈层是否可见及实际落点。所有命中必须经过本层的可见性和手柄热区判断。
class _RenderPosition extends RenderProxyBox implements OverflowHitTestBoundary {
  _RenderPosition(this.spec);
  _Position spec;
  void update(_Position value) {
    spec = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;
  @override
  void performLayout() {
    size = constraints.biggest;
    child!.layout(constraints.loosen(), parentUsesSize: true);
  }

  Offset? get _origin => (layer as SelectionChromeUnitLayer?)?.origin;
  @override
  bool paintsChild(RenderBox child) => spec.visible && _origin != null;
  @override
  void paint(PaintingContext context, Offset offset) {
    if (!spec.visible) return;
    final unit = (layer ??= SelectionChromeUnitLayer()) as SelectionChromeUnitLayer;
    unit
      ..link = spec.link
      ..locate = spec.locate
      ..size = child!.size
      ..offset = offset;
    context.pushLayer(unit, super.paint, Offset.zero);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final point = !spec.visible && spec.hiddenPosition != null && attached
        ? globalToLocal(spec.hiddenPosition!())
        : _origin ?? Offset.zero;
    transform.translateByDouble(point.dx, point.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!spec.visible || _origin == null) return false;
    return result.addWithPaintOffset(
      offset: _origin,
      position: position,
      hitTest: (result, point) => (spec.accepts?.call(point) ?? true) && child!.hitTest(result, position: point),
    );
  }
}

/// retained transform 可仅重合成而不重新 layout 或 paint，需在 addToScene 中更新位置。
class SelectionChromeUnitLayer extends ContainerLayer {
  late LayerLink link;
  late Size size;
  late ChromeLocation locate;
  late Offset offset;
  Offset? origin;
  @override
  bool get alwaysNeedsAddToScene => true;

  Offset? _project() {
    final leader = link.leader;
    if (leader == null) return null;
    final transform = _layerToLayerTransform(leader, this);
    if (transform == null) return null;
    leader.applyTransform(null, transform);
    final parents = <Layer>{};
    for (Layer? p = parent; p != null; p = p.parent) {
      parents.add(p);
    }
    Rect? clip;
    for (Layer? p = leader.parent; p != null && !parents.contains(p); p = p.parent) {
      final rect = switch (p) {
        ClipRectLayer(:final clipRect) => clipRect,
        ClipRRectLayer(:final clipRRect) => clipRRect?.outerRect,
        ClipPathLayer(:final clipPath) => clipPath?.getBounds(),
        _ => null,
      };
      if (rect == null || p.parent == null) continue;
      final matrix = _layerToLayerTransform(p.parent!, this);
      if (matrix == null) continue;
      final bounds = MatrixUtils.transformRect(matrix, rect);
      clip = clip?.intersect(bounds) ?? bounds;
    }
    return locate(transform, size, clip);
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final point = _project();
    if (point == null || !point.isFinite) {
      origin = null;
      engineLayer = null;
      return;
    }
    origin = point - offset;
    final old = engineLayer;
    engineLayer = builder.pushOffset(point.dx, point.dy, oldLayer: old is ui.OffsetEngineLayer ? old : null);
    addChildrenToScene(builder);
    builder.pop();
  }

  @override
  void applyTransform(Layer? child, Matrix4 transform) {
    if (origin case final point?) transform.translateByDouble(point.dx + offset.dx, point.dy + offset.dy, 0, 1);
  }

  @override
  bool findAnnotations<S extends Object>(AnnotationResult<S> result, Offset localPosition, {required bool onlyFirst}) =>
      origin != null && super.findAnnotations(result, localPosition - origin! - offset, onlyFirst: onlyFirst);
}

Matrix4? _layerToLayerTransform(ContainerLayer source, ContainerLayer target) {
  final forwardLayers = <ContainerLayer?>[source];
  final inverseLayers = <ContainerLayer?>[target];
  final ancestor = _pathsToCommonAncestor(source, target, forwardLayers, inverseLayers);
  if (ancestor == null) return null;
  final forward = _collectTransformForLayerChain(forwardLayers);
  final inverse = _collectTransformForLayerChain(inverseLayers);
  if (inverse.invert() == 0.0) return null;
  inverse.multiply(forward);
  return inverse;
}

Matrix4 _collectTransformForLayerChain(List<ContainerLayer?> layers) {
  final result = Matrix4.identity();
  for (var index = layers.length - 1; index > 0; index--) {
    layers[index]?.applyTransform(layers[index - 1], result);
  }
  return result;
}

Layer? _pathsToCommonAncestor(Layer? a, Layer? b, List<ContainerLayer?> ancestorsA, List<ContainerLayer?> ancestorsB) {
  if (a == null || b == null) return null;
  if (identical(a, b)) return a;
  if (a.depth < b.depth) {
    ancestorsB.add(b.parent);
    return _pathsToCommonAncestor(a, b.parent, ancestorsA, ancestorsB);
  }
  if (a.depth > b.depth) {
    ancestorsA.add(a.parent);
    return _pathsToCommonAncestor(a.parent, b, ancestorsA, ancestorsB);
  }
  ancestorsA.add(a.parent);
  ancestorsB.add(b.parent);
  return _pathsToCommonAncestor(a.parent, b.parent, ancestorsA, ancestorsB);
}
