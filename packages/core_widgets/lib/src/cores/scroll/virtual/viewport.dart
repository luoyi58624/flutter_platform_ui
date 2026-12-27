part of '../viewport.dart';

/// 多区段重叠时，决定绘制顺序与相反的命中顺序。
enum VirtualPaintOrder {
  /// 重叠时靠前的区段盖在上面，先接收命中。
  firstIsTop,

  /// 重叠时靠后的区段盖在上面，先接收命中。
  lastIsTop,
}

/// 虚拟区段周围的留白。与普通 Padding 不同，留白会参与窗口位置计算。
class VirtualPadding extends SingleChildRenderObjectWidget {
  const VirtualPadding({super.key, required this.padding, required super.child}) : listenable = null;

  /// 从布局层读取留白，例如编辑器的首尾空隙，不必因此重新构建行。
  const VirtualPadding.listen({super.key, required ValueListenable<EdgeInsets> this.listenable, required super.child})
    : padding = .zero;

  /// 静态内边距，随正文一起移动。listen 构造使用监听值而不是此字段。
  final EdgeInsetsGeometry padding;

  /// 动态内边距来源。变更时只更新布局，未传入时使用 padding。
  final ValueListenable<EdgeInsets>? listenable;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderVirtualPadding(padding.resolve(Directionality.maybeOf(context)), listenable);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderVirtualPadding).update(padding.resolve(Directionality.maybeOf(context)), listenable);
}

class _RenderVirtualPadding extends RenderShiftedBox with VirtualSegment {
  _RenderVirtualPadding(this._padding, this._listen) : super(null);
  EdgeInsets _padding;
  ValueListenable<EdgeInsets>? _listen;

  void update(EdgeInsets padding, ValueListenable<EdgeInsets>? listen) {
    if (_padding == padding && _listen == listen) return;
    if (attached) _listen?.removeListener(markNeedsLayout);
    _listen = listen;
    if (attached) _listen?.addListener(markNeedsLayout);
    _padding = padding;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen?.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _listen?.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  bool canPan(double delta) => child is! VirtualSegment || (child! as VirtualSegment).canPan(delta);

  @override
  void performLayout() {
    final p = _listen?.value ?? _padding;
    final c = constraints;
    final before = switch (c.axisDirection) {
      .down => p.top,
      .up => p.bottom,
      .right => p.left,
      .left => p.right,
    };
    final vertical = c.axis == .vertical;
    final cross = math.max(0.0, c.crossAxisExtent - (vertical ? p.horizontal : p.vertical));
    final item = child!;
    final inner = VirtualConstraints(
      position: c.position,
      axisDirection: c.axisDirection,
      crossAxisDirection: c.crossAxisDirection,
      crossAxisExtent: cross,
      localPixels: c.localPixels - before,
      viewportMainAxisExtent: c.viewportMainAxisExtent,
      cache: c.cache,
      precedingScrollExtent: c.precedingScrollExtent + before,
    );
    item.layout(item is VirtualSegment ? inner : inner.asBoxConstraints(), parentUsesSize: true);
    correction = item is VirtualSegment ? item.correction : 0;
    (item.parentData! as BoxParentData).offset = Offset(p.left, p.top);
    size = vertical
        ? Size(c.crossAxisExtent, item.size.height + p.vertical)
        : Size(item.size.width + p.horizontal, c.crossAxisExtent);
  }
}

/// 普通盒与虚拟区段共用一份主轴位置。双轴时横向平移走绘制路径。
class VirtualViewport extends _BoxViewport {
  VirtualViewport({
    super.key,
    required super.axisDirection,
    required super.offset,
    required super.dragDevices,
    required List<Widget> segments,
    this.horizontal,
    this.contentWidth,
    this.widthListenable,
    super.clipBehavior = .hardEdge,
    super.hitTestBehavior = .opaque,
    Widget? refresh,
    this.scrollCacheExtent,
    this.shrinkWrap = false,
    Key? center,
    this.anchor = 0,
    this.paintOrder = .firstIsTop,
  }) : centerIndex = center == null ? 0 : segments.indexWhere((item) => item.key == center),
       assert(center == null || segments.where((item) => item.key == center).length == 1, 'center 必须是一个区段的 key'),
       super(children: refresh == null ? segments : [...segments, refresh]);

  final ScrollHostPosition? horizontal;
  final double Function(double viewportWidth)? contentWidth;
  final Listenable? widthListenable;
  final ScrollCacheExtent? scrollCacheExtent;
  final bool shrinkWrap;
  final int centerIndex;
  final double anchor;
  final VirtualPaintOrder paintOrder;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderVirtualViewport(this, Directionality.maybeOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    final view = renderObject as _RenderVirtualViewport;
    view._textDirection = Directionality.maybeOf(context);
    view.update(this);
  }
}

class _RenderVirtualViewport extends _RenderBoxViewport<VirtualViewport> {
  _RenderVirtualViewport(super.view, this._textDirection);
  TextDirection? _textDirection;
  double _lastPixels = 0;
  double _cache = 0;

  void _watch(bool enable) {
    final h = _view.horizontal;
    final widths = _view.widthListenable;
    if (enable) {
      h?.addListener(_pan);
      widths?.addListener(_widthChanged);
    } else {
      h?.removeListener(_pan);
      widths?.removeListener(_widthChanged);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _watch(true);
  }

  @override
  void detach() {
    _watch(false);
    super.detach();
  }

  @override
  void update(VirtualViewport view) {
    if (attached) _watch(false);
    super.update(view);
    if (attached) _watch(true);
    markNeedsLayout();
  }

  @override
  void _onScroll() {
    // 普通盒只改绘制变换。混排的列表各自判断缓存是否覆盖新窗口；
    // center 前的区段按相反方向增长。选择拖动需要同步几何，仍经过布局。
    final delta = offset.pixels - _lastPixels;
    var before = _view.centerIndex;
    var needsLayout = _selectionObserver != null;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (child is VirtualSegment && !child.canPan(before > 0 ? -delta : delta)) needsLayout = true;
      before--;
    }
    if (needsLayout) markNeedsLayout();
    super._onScroll();
  }

  void _pan() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  Size _measure(BoxConstraints constraints, {required bool dry}) {
    if (!_view.shrinkWrap) return constraints.biggest;
    return constraints.constrain(
      _vertical
          ? .new(constraints.maxWidth, _contentExtent + _gap)
          : .new(_contentExtent + _gap, constraints.maxHeight),
    );
  }

  bool _inLayout = false, _pendingWidth = false;

  /// 行测量会同步改变内容宽度，不允许子节点直接污染正在布局的祖先。
  void _widthChanged() {
    if (_inLayout || _pendingWidth) return;
    if (SchedulerBinding.instance.schedulerPhase != .persistentCallbacks) {
      markNeedsLayout();
      return;
    }
    _pendingWidth = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pendingWidth = false;
      if (attached) markNeedsLayout();
    });
  }

  @override
  void performLayout() {
    _inLayout = true;
    try {
      _layoutSegments();
    } finally {
      _inLayout = false;
    }
  }

  void _layoutSegments() {
    final limit = _vertical ? constraints.maxHeight : constraints.maxWidth;
    final width = _vertical ? constraints.maxWidth : constraints.maxHeight;
    assert(width.isFinite && (limit.isFinite || _view.shrinkWrap), '虚拟滚动需要有界的交叉轴；主轴无界时请开启 shrinkWrap');
    final h = _view.horizontal;
    double resolveWidth() => h == null ? width : math.max(width, _view.contentWidth!(width));
    var cross = resolveWidth();
    final refresh = _refresh;
    final gap = refresh?.gap ?? 0;
    if (gap != _gap && offset.pixels > 0) offset.correctBy(math.max(-offset.pixels, gap - _gap));
    _gap = gap;
    final settings = _view.scrollCacheExtent;
    _cache = settings == null
        ? 250
        : settings.style == .pixel
        ? settings.value
        : limit.isFinite
        ? limit * settings.value
        : 0;
    final crossDirection = !_vertical
        ? AxisDirection.down
        : _textDirection == .rtl
        ? AxisDirection.left
        : AxisDirection.right;
    final centerIndex = _view.centerIndex;
    RenderBox? center = firstChild;
    for (var i = 0; i < centerIndex; i++) {
      center = childAfter(center!);
    }
    var extent = limit;
    // 区段实测纠偏、尾部收缩与选区变化在同一帧收敛，不发送额外滚动事件。
    var pass = 0;
    while (true) {
      if (++pass > 32) throw StateError('虚拟滚动尺寸无法稳定，检查条目尺寸和定位回调');
      final anchor = _view.anchor == 0 ? 0.0 : extent * _view.anchor;
      double before = 0, after = gap;
      double adjust = 0;
      for (var side = centerIndex > 0 ? 0 : 1; side < 2; side++) {
        final back = side == 0;
        final direction = back ? flipAxisDirection(axisDirection) : axisDirection;
        final reverse = axisDirectionIsReversed(direction);
        var child = back ? childBefore(center!) : center;
        while (child != null && child != refresh) {
          final start = back ? before : after;
          final local = back ? anchor - extent - offset.pixels - start : offset.pixels - anchor - start;
          if (child is VirtualSegment) {
            child.layout(
              VirtualConstraints(
                position: position,
                axisDirection: direction,
                crossAxisDirection: crossDirection,
                crossAxisExtent: cross,
                localPixels: local,
                viewportMainAxisExtent: extent,
                cache: _cache,
                precedingScrollExtent: start,
              ),
              parentUsesSize: true,
            );
            if (child.correction.abs() > precisionErrorTolerance) {
              adjust = back ? -child.correction : child.correction;
              break;
            }
          } else {
            child.layout(
              _vertical ? BoxConstraints.tightFor(width: cross) : BoxConstraints.tightFor(height: cross),
              parentUsesSize: true,
            );
          }
          final length = _main(child.size);
          final leading = reverse ? extent + local - length : -local;
          (child.parentData! as _ItemData).offset = _vertical ? Offset(0, leading) : Offset(leading, 0);
          if (back) {
            before += length;
          } else {
            after += length;
          }
          child = back ? childBefore(child) : childAfter(child);
        }
        if (adjust != 0) break;
      }
      if (adjust != 0) {
        offset.correctBy(adjust);
        continue;
      }
      if (h != null) {
        final next = resolveWidth();
        if ((next - cross).abs() > precisionErrorTolerance && pass < 4) {
          cross = next;
          continue;
        }
        h.applyDimensions(viewport: width, max: cross - width);
      }
      _contentExtent = before + after - gap;
      size = _measure(constraints, dry: false);
      if (extent != _extent) {
        extent = _extent;
        continue;
      }
      refresh?.layout(BoxConstraints.tight(size));
      if (!offset.applyDimensions(
        viewport: extent,
        min: math.min(0.0, anchor - before),
        max: math.max(0.0, after + anchor - extent),
      )) {
        continue;
      }
      _lastPixels = offset.pixels;
      if (!_syncSelection()) break;
    }
  }

  Offset _origin(RenderBox child) {
    final base = (child.parentData! as _ItemData).offset;
    final h = _view.horizontal;
    final dx = h == null
        ? 0.0
        : h.reversed
        ? h.pixels - h.maxScrollExtent
        : -h.pixels;
    final shift = (_lastPixels - offset.pixels) * (position.reversed ? -1 : 1);
    if (dx == 0 && shift == 0) return base;
    return base + (_vertical ? Offset(dx, shift) : Offset(shift, 0));
  }

  bool get _firstOnTop => _view.paintOrder == .firstIsTop;

  @override
  void _paintBody(PaintingContext context, Offset offset) {
    final rect = Offset.zero & size;
    for (
      var child = _firstOnTop ? lastChild : firstChild;
      child != null;
      child = _firstOnTop ? childBefore(child) : childAfter(child)
    ) {
      if (child == _refresh) continue;
      final origin = _origin(child);
      if (rect.overlaps(origin & child.size)) context.paintChild(child, offset + origin);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (
      var child = _firstOnTop ? firstChild : lastChild;
      child != null;
      child = _firstOnTop ? childAfter(child) : childBefore(child)
    ) {
      final item = child;
      if (item != _refresh &&
          result.addWithPaintOffset(
            offset: _origin(item),
            position: position,
            hitTest: (result, local) => item.hitTest(result, position: local),
          )) {
        return true;
      }
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child == _refresh) return;
    final origin = _origin(child);
    transform.translateByDouble(origin.dx, origin.dy, 0, 1);
  }

  @override
  Rect describeSemanticsClip(RenderObject? child) => (Offset.zero & size).inflate(_cache);

  @override
  void _visitBody(RenderObjectVisitor visitor) {
    final rect = describeSemanticsClip(null);
    for (var child = firstChild; child != null && child != _refresh; child = childAfter(child)) {
      if (rect.overlaps(_origin(child) & child.size)) visitor(child);
    }
  }
}
