part of '../stack.dart';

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
