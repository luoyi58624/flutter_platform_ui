import 'package:flutter/rendering.dart';

import '../../../flutter_widgets.dart';
import '../div/render/hit_bounds.dart';
import '../div/style/dimension.dart';
import '../selection/core/core.dart' show SelectionPaintOrderChildren;

/// 将子组件叠放在同一盒子中，支持百分比定位、独立层级和溢出命中。
///
/// 普通子项和 [Positioned.relative] 一起决定自然尺寸，再按 [alignment] 对齐。
/// [Positioned] 声明任一边或宽高时，按已确定的盒子尺寸定位，不参与定尺。
/// [Positioned.zIndex] 只改变当前 Stack 的绘制与命中顺序，不必重排 children。
///
/// ```dart
/// Stack(
///   clipBehavior: Clip.none,
///   children: [
///     Positioned.relative(offset: Offset(0, 4), child: Div(child: '正文')),
///     Positioned(top: '100%', right: 0, zIndex: 1, child: Div(child: '提示')),
///   ],
/// )
/// ```
///
/// 也可接收 Flutter 原生的 `Positioned` 和 `PositionedDirectional`（层级为 0）。
/// 反过来，在原生 Stack 或 Overlay 中请使用 Flutter 自己的定位组件。
class Stack extends MultiChildRenderObjectWidget {
  /// 创建层叠布局。
  const Stack({
    super.key,
    this.alignment = AlignmentDirectional.topStart,
    this.textDirection,
    this.fit = StackFit.loose,
    this.clipBehavior = Clip.hardEdge,
    super.children,
  });

  /// 非定位子项的对齐方式。定位子项在某个轴上未指定任何边时，也按此方式对齐。
  final AlignmentGeometry alignment;

  /// 文本方向；null 时取最近 `Directionality`。
  final TextDirection? textDirection;

  /// 非定位子的约束口径（loose / expand / passthrough），同官方 `StackFit`。
  final StackFit fit;

  /// 默认 [Clip.hardEdge]：直接子项越出布局边界时，裁剪绘制和命中范围。
  /// 要让越界的角标、提示等内容仍可见、可点击，请显式传入 [Clip.none]。
  final Clip clipBehavior;

  @override
  RenderBox createRenderObject(BuildContext context) {
    return _RenderStack(
      alignment: alignment,
      textDirection: textDirection ?? Directionality.maybeOf(context),
      fit: fit,
      clipBehavior: clipBehavior,
    );
  }

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) {
    (renderObject as _RenderStack)
      ..alignment = alignment
      ..textDirection = textDirection ?? Directionality.maybeOf(context)
      ..fit = fit
      ..clipBehavior = clipBehavior;
  }
}

/// 在 [Stack] 中设置子项的位置和层级。只设置 [zIndex] 时保留自然占位。
///
/// 位置和尺寸可传数字、百分比字符串或 [Dimension]。水平方向相对 Stack 的宽度，
/// 垂直方向相对高度；每个方向的两条边和尺寸最多指定其中两项。
class Positioned extends ParentDataWidget<_StackParentData> {
  /// 相对 Stack 的边缘定位；未指定边的轴按 [Stack.alignment] 对齐。
  const Positioned({
    super.key,
    this.left,
    this.top,
    this.right,
    this.bottom,
    this.width,
    this.height,
    this.zIndex = 0,
    required super.child,
  }) : offset = Offset.zero,
       assert(left == null || right == null || width == null),
       assert(top == null || bottom == null || height == null);

  /// 按 [rect] 相对于 Stack 左上角的位置和尺寸布局。
  Positioned.fromRect({Key? key, required Rect rect, int zIndex = 0, required Widget child})
    : this(
        key: key,
        left: rect.left,
        top: rect.top,
        width: rect.width,
        height: rect.height,
        zIndex: zIndex,
        child: child,
      );

  /// 默认贴住四边。可调整边距，或将某条边设为 null 以解除该边约束。
  const Positioned.fill({
    super.key,
    this.left = 0.0,
    this.top = 0.0,
    this.right = 0.0,
    this.bottom = 0.0,
    this.zIndex = 0,
    required super.child,
  }) : offset = Offset.zero,
       width = null,
       height = null;

  /// 保留自然占位，在对齐后偏移绘制、命中和语义位置，不改变 Stack 的自然尺寸。
  const Positioned.relative({super.key, this.offset = Offset.zero, this.zIndex = 0, required super.child})
    : left = null,
      top = null,
      right = null,
      bottom = null,
      width = null,
      height = null;

  /// 相对自然对齐位置的偏移，单位为逻辑像素。
  final Offset offset;

  /// 左边距。承载 `num | '50%' | Dimension`。
  final Object? left;

  /// 上边距。承载 `num | '50%' | Dimension`。
  final Object? top;

  /// 右边距。承载 `num | '50%' | Dimension`。
  final Object? right;

  /// 下边距。承载 `num | '50%' | Dimension`。
  final Object? bottom;

  /// 宽度。承载 `num | '50%' | Dimension`。
  final Object? width;

  /// 高度。承载 `num | '50%' | Dimension`。
  final Object? height;

  /// 层级。大者后绘制（盖在上面），命中按绘制逆序优先；负值保留布局与
  /// Element/RenderObject identity，但不绘制、不命中、不进入语义。
  ///
  /// 同值子保持 [Stack.children] 的数组顺序（排序按 `(zIndex, 下标)`
  /// 二元组，全序，与 `List.sort` 是否稳定无关）。
  final int zIndex;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _StackParentData;
    final parent = renderObject.parent;
    if (data.updatePosition(this)) parent?.markNeedsLayout();

    final oldZIndex = data.zIndex;
    if (oldZIndex == zIndex) return;
    data.zIndex = zIndex;
    if (parent is _RenderStack) {
      parent._updateLayer(renderObject as RenderBox, oldZIndex);
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => Stack;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Object>('left', left, defaultValue: null));
    properties.add(DiagnosticsProperty<Object>('top', top, defaultValue: null));
    properties.add(DiagnosticsProperty<Object>('right', right, defaultValue: null));
    properties.add(DiagnosticsProperty<Object>('bottom', bottom, defaultValue: null));
    properties.add(DiagnosticsProperty<Object>('width', width, defaultValue: null));
    properties.add(DiagnosticsProperty<Object>('height', height, defaultValue: null));
    properties.add(DiagnosticsProperty<Offset>('offset', offset, defaultValue: Offset.zero));
    properties.add(IntProperty('zIndex', zIndex, defaultValue: 0));
  }
}

/// 原生 Positioned 直接写入 StackParentData 的像素字段；自定义声明保留到父盒定尺后再解析。
final class _StackParentData extends StackParentData {
  int zIndex = 0;
  int mountOrder = 0;
  Offset relativeOffset = Offset.zero;
  bool overflows = false;

  /// 仅绝对定位子持有声明。不能用上次布局留下的像素值判断本次是否参与定尺。
  ({Dimension? left, Dimension? top, Dimension? right, Dimension? bottom, Dimension? width, Dimension? height})?
  _dimensions;

  bool get isPositionedForLayout => _dimensions != null || isPositioned;

  /// 同一节点可在三种构造间切换；撤销绝对定位时也要清掉上一帧折算的边距和尺寸。
  bool updatePosition(Positioned widget) {
    final edges = (
      left: Dimension.parse(widget.left),
      top: Dimension.parse(widget.top),
      right: Dimension.parse(widget.right),
      bottom: Dimension.parse(widget.bottom),
      width: Dimension.parse(widget.width),
      height: Dimension.parse(widget.height),
    );
    final positioned =
        edges.left != null ||
        edges.top != null ||
        edges.right != null ||
        edges.bottom != null ||
        edges.width != null ||
        edges.height != null;
    final next = positioned ? edges : null;
    if (_dimensions == next && relativeOffset == widget.offset && (positioned || !isPositioned)) return false;
    _dimensions = next;
    relativeOffset = widget.offset;
    if (!positioned) left = top = right = bottom = width = height = null;
    return true;
  }

  /// 必须每次布局重新折算百分比；原生定位的像素值不做处理。
  void resolveDimensions(Size size) {
    final edges = _dimensions;
    if (edges == null) return;
    left = edges.left?.resolve(size.width);
    right = edges.right?.resolve(size.width);
    width = edges.width?.resolve(size.width);
    top = edges.top?.resolve(size.height);
    bottom = edges.bottom?.resolve(size.height);
    height = edges.height?.resolve(size.height);
  }

  @override
  String toString() => zIndex == 0 ? super.toString() : 'zIndex=$zIndex; ${super.toString()}';
}

/// 共享 Flutter 的绝对定位算法，并让绘制、选区、语义和命中使用相同的层序。
final class _RenderStack extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _StackParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _StackParentData>,
        OverflowHitBounds
    implements OverflowHitTestHost, SelectionPaintOrderChildren {
  _RenderStack({
    required this._alignment,
    required this._textDirection,
    required this._fit,
    required this._clipBehavior,
  });

  /// 非定位子对齐 + 定位子缺边轴的对齐基准。
  AlignmentGeometry get alignment => _alignment;
  AlignmentGeometry _alignment;
  set alignment(AlignmentGeometry value) {
    if (_alignment == value) return;
    _alignment = value;
    _resolvedAlignment = null;
    markNeedsLayout();
  }

  /// 文本方向。
  TextDirection? get textDirection => _textDirection;
  TextDirection? _textDirection;
  set textDirection(TextDirection? value) {
    if (_textDirection == value) return;
    _textDirection = value;
    _resolvedAlignment = null;
    markNeedsLayout();
  }

  /// 非定位子约束口径。
  StackFit get fit => _fit;
  StackFit _fit;
  set fit(StackFit value) {
    if (_fit == value) return;
    _fit = value;
    markNeedsLayout();
  }

  /// 裁剪行为。裁剪即封口——变化要重算命中边界。
  Clip get clipBehavior => _clipBehavior;
  Clip _clipBehavior;
  set clipBehavior(Clip value) {
    if (_clipBehavior == value) return;
    _clipBehavior = value;
    markNeedsPaint();
    markHitBoundsDirty();
    markNeedsSemanticsUpdate();
  }

  Alignment? _resolvedAlignment;
  Alignment get _alignmentValue => _resolvedAlignment ??= alignment.resolve(textDirection);

  final _order = _LayerOrderCache();
  late final _overflowHitProxies = OverflowHitProxyRegistry(this);
  bool _orderDirty = false;
  int _unorderedEdges = 0;
  int _hiddenCount = 0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _StackParentData) child.parentData = _StackParentData();
  }

  /// 结构变更可能改变同层的先后顺序，合并到下次实际读取层序时再统一编号。
  void _invalidateStructure() {
    _order.invalidate();
    _orderDirty = true;
  }

  @override
  void insert(RenderBox child, {RenderBox? after}) {
    super.insert(child, after: after);
    _invalidateStructure();
  }

  @override
  void remove(RenderBox child) {
    super.remove(child);
    _invalidateStructure();
  }

  @override
  void move(RenderBox child, {RenderBox? after}) {
    if (identical((child.parentData! as _StackParentData).previousSibling, after)) return;
    super.move(child, after: after);
    _invalidateStructure();
  }

  @override
  void removeAll() {
    super.removeAll();
    _invalidateStructure();
  }

  /// 只统计相邻逆序对。没有逆序时直接沿 sibling 链绘制，不分配排序列表。
  List<RenderBox>? get _explicitPaintOrder {
    if (_orderDirty) {
      _orderDirty = false;
      _unorderedEdges = _hiddenCount = 0;
      var index = 0;
      var child = firstChild;
      int? previous;
      while (child != null) {
        final data = child.parentData! as _StackParentData;
        data.mountOrder = index++;
        if (previous != null && previous > data.zIndex) _unorderedEdges++;
        if (data.zIndex < 0) _hiddenCount++;
        previous = data.zIndex;
        child = data.nextSibling;
      }
    }
    return _unorderedEdges == 0 ? null : _order.resolve(firstChild);
  }

  /// 只有相邻两条边可能变化。没有越过其他成员且可见性不变时，沿用快照且不请求重绘。
  void _updateLayer(RenderBox child, int oldZIndex) {
    final data = child.parentData! as _StackParentData;
    final visibilityChanged = (oldZIndex < 0) != (data.zIndex < 0);
    // 布局后可能尚未读取过层序，裁剪范围不能依赖排序缓存的初始化时机。
    if (visibilityChanged && data.overflows) _visibleOverflowCount += data.zIndex < 0 ? -1 : 1;
    if (_orderDirty) return;
    final previous = (data.previousSibling?.parentData as _StackParentData?)?.zIndex;
    final next = (data.nextSibling?.parentData as _StackParentData?)?.zIndex;
    int edges(int z) => (previous != null && previous > z ? 1 : 0) + (next != null && z > next ? 1 : 0);
    final wasOrdered = _unorderedEdges == 0;
    _unorderedEdges += edges(data.zIndex) - edges(oldZIndex);
    if (visibilityChanged) _hiddenCount += data.zIndex < 0 ? 1 : -1;

    final retained = wasOrdered ? _unorderedEdges == 0 : _unorderedEdges != 0 && _order.canRetainOrderFor(child);
    if (!retained) {
      if (_unorderedEdges == 0) {
        _order.invalidate();
      } else {
        _order.invalidateChild(child);
      }
    } else if (!visibilityChanged) {
      return;
    }
    markNeedsPaint();
    markHitBoundsDirty();
    markNeedsSemanticsUpdate();
  }

  @override
  void registerOverflowHitTestProxy(RenderBox candidate) {
    _overflowHitProxies.register(candidate);
    markHitBoundsDirty();
  }

  @override
  void unregisterOverflowHitTestProxy(RenderBox candidate) {
    _overflowHitProxies.unregister(candidate);
    markHitBoundsDirty();
  }

  @override
  void markOverflowHitTestProxyDirty(RenderBox candidate) {
    _overflowHitProxies.markDirty(candidate);
    markHitBoundsDirty();
  }

  @override
  void visitOverflowHitTestProxyBounds(void Function(Rect bounds) visitor) => _overflowHitProxies.visitBounds(visitor);

  /// 换层不触发布局。记录可见的越界子项数，避免隐藏子项重新出现时漏裁剪。
  int _visibleOverflowCount = 0;
  bool get _hasVisualOverflow => _visibleOverflowCount > 0;

  final LayerHandle<ClipRectLayer> _clipRectLayer = LayerHandle<ClipRectLayer>();

  @override
  void performLayout() {
    _visibleOverflowCount = 0;
    markHitBoundsDirty();

    final constraints = this.constraints;
    if (childCount == 0) {
      size = constraints.biggest.isFinite ? constraints.biggest : constraints.smallest;
      return;
    }

    var hasNonPositionedChildren = false;
    var width = constraints.minWidth;
    var height = constraints.minHeight;

    final nonPositionedConstraints = switch (fit) {
      StackFit.loose => constraints.loosen(),
      StackFit.expand => BoxConstraints.tight(constraints.biggest),
      StackFit.passthrough => constraints,
    };

    // 第一遍：非定位子决定本盒尺寸。定位判定走 isPositionedForLayout——百分比
    // 声明此刻还没折算成像素，不能看像素字段。
    var child = firstChild;
    while (child != null) {
      final pd = child.parentData! as _StackParentData;
      if (!pd.isPositionedForLayout) {
        hasNonPositionedChildren = true;
        child.layout(nonPositionedConstraints, parentUsesSize: true);
        final childSize = child.size;
        width = width < childSize.width ? childSize.width : width;
        height = height < childSize.height ? childSize.height : height;
      }
      child = pd.nextSibling;
    }

    size = hasNonPositionedChildren
        ? constraints.constrain(Size(width, height))
        : (constraints.biggest.isFinite ? constraints.biggest : constraints.smallest);

    // 第二遍：非定位子按 alignment 落位；定位子先把百分比按已定尺寸折算成像素，
    // 再交给官方算法（它只读像素字段）。
    child = firstChild;
    while (child != null) {
      final pd = child.parentData! as _StackParentData;
      if (!pd.isPositionedForLayout) {
        pd.offset = _alignmentValue.alongOffset(size - child.size as Offset) + pd.relativeOffset;
        final childRect = pd.offset & child.size;
        pd.overflows =
            childRect.left < 0 || childRect.top < 0 || childRect.right > size.width || childRect.bottom > size.height;
      } else {
        pd.resolveDimensions(size);
        pd.overflows = RenderStack.layoutPositionedChild(child, pd, size, _alignmentValue);
      }
      if (pd.zIndex >= 0 && pd.overflows) _visibleOverflowCount++;
      child = pd.nextSibling;
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    if (childCount == 0) {
      return constraints.biggest.isFinite ? constraints.biggest : constraints.smallest;
    }
    final nonPositionedConstraints = switch (fit) {
      StackFit.loose => constraints.loosen(),
      StackFit.expand => BoxConstraints.tight(constraints.biggest),
      StackFit.passthrough => constraints,
    };
    var hasNonPositionedChildren = false;
    var width = constraints.minWidth;
    var height = constraints.minHeight;
    var child = firstChild;
    while (child != null) {
      final pd = child.parentData! as _StackParentData;
      if (!pd.isPositionedForLayout) {
        hasNonPositionedChildren = true;
        final childSize = child.getDryLayout(nonPositionedConstraints);
        width = width < childSize.width ? childSize.width : width;
        height = height < childSize.height ? childSize.height : height;
      }
      child = pd.nextSibling;
    }
    if (!hasNonPositionedChildren) {
      return constraints.biggest.isFinite ? constraints.biggest : constraints.smallest;
    }
    return constraints.constrain(Size(width, height));
  }

  // --- 溢出命中边界协议（OverflowHitBounds） --------------------------------

  @override
  Rect get selfHitRect => Offset.zero & size;

  /// 裁剪即封口：与 [paint] 是否真裁剪同源，避免"画不出却点得到"。
  @override
  bool get clipsHitBounds => clipBehavior != Clip.none && _hasVisualOverflow;

  @override
  void visitHitBoundsChildren(void Function(RenderBox child, Offset offset) visitor) {
    var child = firstChild;
    while (child != null) {
      final pd = child.parentData! as _StackParentData;
      if (pd.zIndex >= 0) visitor(child, pd.offset);
      child = pd.nextSibling;
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!_containsForHitTest(position)) {
      // CSS overflow: visible —— 画得出即点得到。不在自身盒内但在子溢出聚合
      // 边界内时，只可能命中溢出的子（本节点自身不 hitTestSelf）。裁剪节点
      // 边界已封口，此分支恒 miss。
      if (!hitBoundsContains(position)) return false;
      return hitTestChildren(result, position: position);
    }
    final hitChild = hitTestChildren(result, position: position);
    if (hitChild || hitTestSelf(position)) {
      result.add(BoxHitTestEntry(this, position));
      return true;
    }
    return hitChild;
  }

  bool _containsForHitTest(Offset position) => (Offset.zero & size).contains(position);

  /// 命中顺序 = 绘制逆序（上层优先），与 zIndex 一致。
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final ordered = _explicitPaintOrder;
    if (ordered == null && _hiddenCount == 0 && !_overflowHitProxies.hasCandidates) {
      return defaultHitTestChildren(result, position: position);
    }

    var orderedIndex = ordered == null ? -1 : ordered.length - 1;
    var child = ordered == null ? lastChild : ordered[orderedIndex];
    while (child != null) {
      final currentChild = child;
      final pd = currentChild.parentData! as _StackParentData;
      if (pd.zIndex < 0) {
        if (ordered == null) {
          child = pd.previousSibling;
        } else if (orderedIndex == 0) {
          child = null;
        } else {
          child = ordered[--orderedIndex];
        }
        continue;
      }
      final hit = result.addWithPaintOffset(
        offset: pd.offset,
        position: position,
        hitTest: (BoxHitTestResult result, Offset transformed) {
          return currentChild.hitTest(result, position: transformed);
        },
      );
      if (hit) return true;
      if (_overflowHitProxies.hitTestForChild(result, position: position, directChild: currentChild)) return true;
      if (ordered == null) {
        child = pd.previousSibling;
      } else if (orderedIndex == 0) {
        child = null;
      } else {
        child = ordered[--orderedIndex];
      }
    }
    return false;
  }

  /// 按 Flutter 要求的绘制序提交语义子节点，保留平台遮挡与命中关系。
  /// 阅读遍历由语义 sortKey 和框架几何规则决定，不能把本遍历当作阅读序。
  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) => visitSelectionChildrenInPaintOrder(visitor);

  /// 空白选区命中与绘制共用层序，避免先挂载的高层导航被后挂载的正文覆盖。
  @override
  void visitSelectionChildrenInPaintOrder(RenderObjectVisitor visitor) {
    final ordered = _explicitPaintOrder;
    if (ordered == null) {
      var child = firstChild;
      while (child != null) {
        final pd = child.parentData! as _StackParentData;
        if (pd.zIndex >= 0) visitor(child);
        child = pd.nextSibling;
      }
    } else {
      for (final child in ordered) {
        if (paintsChild(child)) visitor(child);
      }
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_overflowHitProxies.syncForPaint()) markHitBoundsDirty();
    if (clipBehavior != Clip.none && _hasVisualOverflow) {
      _clipRectLayer.layer = context.pushClipRect(
        needsCompositing,
        offset,
        Offset.zero & size,
        _paintChildren,
        clipBehavior: clipBehavior,
        oldLayer: _clipRectLayer.layer,
      );
    } else {
      _clipRectLayer.layer = null;
      _paintChildren(context, offset);
    }
  }

  void _paintChildren(PaintingContext context, Offset offset) {
    final ordered = _explicitPaintOrder;
    if (ordered == null) {
      var child = firstChild;
      while (child != null) {
        final pd = child.parentData! as _StackParentData;
        if (pd.zIndex >= 0) context.paintChild(child, pd.offset + offset);
        child = pd.nextSibling;
      }
      return;
    }
    for (final child in ordered) {
      final pd = child.parentData! as _StackParentData;
      if (pd.zIndex < 0) continue;
      context.paintChild(child, pd.offset + offset);
    }
  }

  @override
  bool paintsChild(RenderBox child) {
    assert(identical(child.parent, this));
    return (child.parentData! as _StackParentData).zIndex >= 0;
  }

  @override
  void dispose() {
    _clipRectLayer.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final pd = child.parentData! as _StackParentData;
    transform.translateByDouble(pd.offset.dx, pd.offset.dy, 0.0, 1.0);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) {
    switch (clipBehavior) {
      case Clip.none:
        return null;
      case Clip.hardEdge:
      case Clip.antiAlias:
      case Clip.antiAliasWithSaveLayer:
        return _hasVisualOverflow ? Offset.zero & size : null;
    }
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    return defaultComputeDistanceToFirstActualBaseline(baseline);
  }

  @override
  double computeMinIntrinsicWidth(double height) => _computeIntrinsic((child) => child.getMinIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) => _computeIntrinsic((child) => child.getMaxIntrinsicWidth(height));

  @override
  double computeMinIntrinsicHeight(double width) => _computeIntrinsic((child) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) => _computeIntrinsic((child) => child.getMaxIntrinsicHeight(width));

  /// 内在尺寸只由非定位子决定（定位子相对本盒摆放，不参与定尺）。
  double _computeIntrinsic(double Function(RenderBox child) measure) {
    var extent = 0.0;
    var child = firstChild;
    while (child != null) {
      final pd = child.parentData! as _StackParentData;
      if (!pd.isPositionedForLayout) {
        final value = measure(child);
        extent = extent < value ? value : extent;
      }
      child = pd.nextSibling;
    }
    return extent;
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<AlignmentGeometry>('alignment', alignment));
    properties.add(EnumProperty<TextDirection>('textDirection', textDirection, defaultValue: null));
    properties.add(EnumProperty<StackFit>('fit', fit));
    properties.add(IntProperty('zIndexInversions', _unorderedEdges));
    properties.add(IntProperty('layerOrderRebuilds', _order.debugRebuildCount));
    properties.add(IntProperty('layerComparisons', _order.debugComparisons));
    properties.add(IntProperty('overflowHitProxies', _overflowHitProxies.candidateCount));
    properties.add(IntProperty('overflowHitGeometryVersion', _overflowHitProxies.geometryVersion));
    properties.add(EnumProperty<Clip>('clipBehavior', clipBehavior, defaultValue: Clip.hardEdge));
  }
}

/// 显式层序的惰性缓存。相同 zIndex 按当前 children 顺序排列，与排序算法的稳定性无关。
final class _LayerOrderCache {
  int debugRebuildCount = 0;
  int debugComparisons = 0;

  int _compare(RenderBox a, RenderBox b) {
    assert(++debugComparisons > 0);
    final left = a.parentData! as _StackParentData;
    final right = b.parentData! as _StackParentData;
    final z = left.zIndex.compareTo(right.zIndex);
    return z != 0 ? z : left.mountOrder.compareTo(right.mountOrder);
  }

  List<RenderBox>? _orderedChildren;
  Map<RenderBox, int>? _orderedIndices;
  bool _resolved = false;
  RenderBox? _dirtyChild;
  bool _multipleDirtyChildren = false;
  RenderBox? _recentChild;
  int? _recentIndex;

  /// 标记结构或层级元数据已经变化。
  void invalidate() {
    _resolved = false;
    _orderedChildren = null;
    _orderedIndices = null;
    _dirtyChild = null;
    _multipleDirtyChildren = false;
    _recentChild = null;
    _recentIndex = null;
  }

  /// 仅一个成员的元数据变化时保留列表，首次读取再重插或合批排序。
  void invalidateChild(RenderBox child) {
    if (_orderedChildren == null) {
      invalidate();
      return;
    }
    if (_resolved) {
      _dirtyChild = child;
      _multipleDirtyChildren = false;
    } else if (!identical(_dirtyChild, child)) {
      _multipleDirtyChildren = true;
    }
    _resolved = false;
  }

  void _repairChild(List<RenderBox> ordered, RenderBox child) {
    final index = _indexOf(ordered, child);
    assert(index != null, '单成员修复不能与结构增删混用');
    ordered.removeAt(index!);
    var low = 0;
    var high = ordered.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (_compare(ordered[middle], child) <= 0) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    ordered.insert(low, child);
    _orderedIndices = null;
    _recentChild = child;
    _recentIndex = low;
  }

  int? _indexOf(List<RenderBox> ordered, RenderBox child) {
    if (identical(_recentChild, child)) return _recentIndex;
    // 连续调整同一成员不必每次分配整张索引表；切换目标后再按需建立。
    if (_recentChild == null && _orderedIndices == null) {
      final index = ordered.indexWhere((candidate) => identical(candidate, child));
      if (index < 0) return null;
      _recentChild = child;
      return _recentIndex = index;
    }
    final indices = _orderedIndices ??= Map<RenderBox, int>.identity();
    if (indices.isEmpty) {
      for (var index = 0; index < ordered.length; index++) {
        indices[ordered[index]] = index;
      }
    }
    _recentChild = child;
    return _recentIndex = indices[child];
  }

  /// 单项元数据更新后，其相邻排序关系是否仍满足当前显式快照。
  ///
  /// 连续更新同一成员复用最近位置，切换目标才惰性建立 identity → index 表；
  /// 普通有序宿主不调用此方法，不分配索引表。
  bool canRetainOrderFor(RenderBox child) {
    final ordered = _orderedChildren;
    if (!_resolved || ordered == null) return false;
    final index = _indexOf(ordered, child);
    if (index == null) return false;
    return (index == 0 || _compare(ordered[index - 1], child) <= 0) &&
        (index + 1 == ordered.length || _compare(child, ordered[index + 1]) <= 0);
  }

  /// 同一帧只有一个脏成员时做二分重插；多个变更合并为一次排序。
  List<RenderBox> resolve(RenderBox? firstChild) {
    if (_resolved) return _orderedChildren!;
    _resolved = true;
    assert(++debugRebuildCount > 0);

    final retained = _orderedChildren;
    if (retained != null) {
      final dirtyChild = _dirtyChild;
      if (!_multipleDirtyChildren && dirtyChild != null) {
        _repairChild(retained, dirtyChild);
      } else {
        retained.sort(_compare);
        _orderedIndices = null;
        _recentChild = null;
        _recentIndex = null;
      }
      _dirtyChild = null;
      _multipleDirtyChildren = false;
      return retained;
    }

    final ordered = <RenderBox>[];
    var child = firstChild;
    while (child != null) {
      ordered.add(child);
      child = (child.parentData! as _StackParentData).nextSibling;
    }
    ordered.sort(_compare);
    return _orderedChildren = ordered;
  }
}
