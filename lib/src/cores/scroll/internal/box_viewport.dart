part of 'viewport.dart';

/// 常驻内容直接使用盒布局，滚动只改变绘制、命中和语义窗口。
class BoxScrollViewport extends MultiChildRenderObjectWidget {
  BoxScrollViewport({
    super.key,
    required this.axisDirection,
    required this.offset,
    required this.padding,
    required this.spacing,
    required this.clipBehavior,
    required this.dragDevices,
    required this.hitTestBehavior,
    required ScrollRefresh? refresh,
    required List<Widget> children,
  }) : assert(padding.isNonNegative),
       super(
         children: [
           for (var i = 0; i < children.length; i++)
             IndexedSemantics(
               key: children[i].key == null ? null : ValueKey(children[i].key),
               index: i,
               child: RepaintBoundary(child: children[i]),
             ),
           // 放在末尾，切换刷新能力不改变普通子项的插槽。
           ?refresh,
         ],
       );

  final AxisDirection axisDirection;
  final ViewportOffset offset;
  final EdgeInsets padding;
  final double spacing;
  final Clip clipBehavior;
  final Set<PointerDeviceKind> dragDevices;
  final HitTestBehavior hitTestBehavior;

  @override
  MultiChildRenderObjectElement createElement() => _BoxViewportElement(this);

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderBoxScrollViewport(this);

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) {
    (renderObject as _RenderBoxScrollViewport).update(this);
  }
}

class _BoxViewportElement extends MultiChildRenderObjectElement with NotifiableElementMixin, ViewportElementMixin {
  _BoxViewportElement(BoxScrollViewport super.widget);
}

class _ItemData extends ContainerBoxParentData<RenderBox> {
  int index = 0;
}

class _RenderBoxScrollViewport extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _ItemData>, _ScrollViewportMixin
    implements RenderAbstractViewport, RefreshViewport {
  _RenderBoxScrollViewport(this._view) {
    update(_view);
  }

  BoxScrollViewport _view;
  final _clip = LayerHandle<ClipRectLayer>();
  final _items = <RenderBox>[];
  // 每项一对主轴起止坐标，按滚动方向递增，间距不计入子项范围。
  var _bounds = Float64List(0);
  double _contentExtent = 0;
  double _gap = 0;
  double _stride = 0;
  BoxConstraints? _measuredConstraints;

  @override
  ViewportOffset get offset => _view.offset;
  @override
  AxisDirection get axisDirection => _view.axisDirection;
  @override
  Axis get axis => axisDirectionToAxis(axisDirection);
  @override
  bool get isRepaintBoundary => true;

  void update(BoxScrollViewport view) {
    final previous = _view;
    _view = view;
    dragDevices = view.dragDevices;
    acceptsEmptyHit = view.hitTestBehavior == HitTestBehavior.opaque;
    if (!identical(previous.offset, offset)) _offsetChanged(previous.offset);
    if (!identical(previous.offset, offset) ||
        previous.axisDirection != axisDirection ||
        previous.padding != view.padding ||
        previous.spacing != view.spacing) {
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
  double _cross(Size size) => _vertical ? size.width : size.height;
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

  Size _measure(BoxConstraints constraints, {required bool dry}) {
    final padding = _view.padding;
    final limit = constraints.deflate(padding);
    final cross = _cross(limit.biggest);
    final inner = _vertical
        ? BoxConstraints.tightForFinite(width: cross)
        : BoxConstraints.tightForFinite(height: cross);
    final refresh = _refresh;
    final count = childCount - (refresh == null ? 0 : 1);
    final leading = switch (axisDirection) {
      AxisDirection.down => padding.top,
      AxisDirection.up => padding.bottom,
      AxisDirection.right => padding.left,
      AxisDirection.left => padding.right,
    };
    if (!dry) {
      _items.clear();
      if (_bounds.length != count * 2) _bounds = Float64List(count * 2);
    }
    var cursor = leading;
    var widest = 0.0;
    var stride = 0.0;
    var i = 0;
    for (var child = firstChild; child != null && child != refresh; child = childAfter(child)) {
      if (i > 0) cursor += _view.spacing;
      final Size measured;
      if (dry) {
        measured = child.getDryLayout(inner);
      } else {
        child.layout(inner, parentUsesSize: true);
        measured = child.size;
        (child.parentData! as _ItemData).index = i;
        _items.add(child);
        _bounds[2 * i] = cursor;
        _bounds[2 * i + 1] = cursor + _main(measured);
        if (i == 0) {
          stride = _main(measured) + _view.spacing;
        } else if (_main(measured) != _mainFirst || cursor != leading + stride * i) {
          stride = 0;
        }
      }
      cursor += _main(measured);
      widest = math.max(widest, _cross(measured));
      i++;
    }
    final main = cursor - leading + (_vertical ? padding.vertical : padding.horizontal);
    if (!dry) {
      _contentExtent = main;
      _stride = stride;
      _windowStart = double.nan;
    }
    final width = _vertical ? widest + padding.horizontal : main;
    final height = _vertical ? main : widest + padding.vertical;
    return constraints.constrain(
      Size(
        constraints.hasBoundedWidth ? constraints.maxWidth : width,
        constraints.hasBoundedHeight ? constraints.maxHeight : height,
      ),
    );
  }

  double get _mainFirst => _bounds[1] - _bounds[0];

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

  double _windowStart = double.nan;
  int _first = 0;
  int _end = 0;

  // 取与 [start, end) 相交的子项。等距时直接定位，其他情况分别二分首尾。
  // 布局或偏移发生变化才更新，绘制、命中和无障碍读取同一个窗口。
  void _updateWindow() {
    final start = _start;
    if (start == _windowStart) return;
    _windowStart = start;
    final count = _items.length;
    if (count == 0 || _extent == 0) {
      _first = _end = 0;
      return;
    }
    final end = start + _extent;
    if (_stride > 0) {
      _first = (((start - _bounds[1]) / _stride).floor() + 1).clamp(0, count);
      _end = ((end - _bounds[0]) / _stride).ceil().clamp(_first, count);
      // 小数间距或偏移恰好靠近边界时，以实际落位为准。
      while (_first > 0 && _bounds[2 * _first - 1] > start) {
        _first--;
      }
      while (_first < count && _bounds[2 * _first + 1] <= start) {
        _first++;
      }
      while (_end > _first && _bounds[2 * _end - 2] >= end) {
        _end--;
      }
      while (_end < count && _bounds[2 * _end] < end) {
        _end++;
      }
      return;
    }
    var low = 0;
    var high = count;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_bounds[2 * mid + 1] <= start) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    _first = low;
    high = count;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (_bounds[2 * mid] < end) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    _end = low;
  }

  Offset _origin(int index) {
    final padding = _view.padding;
    final main = axisDirectionIsReversed(axisDirection)
        ? _extent + _start - _bounds[index * 2 + 1]
        : _bounds[index * 2] - _start;
    return _vertical ? Offset(padding.left, main) : Offset(main, padding.top);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child is RenderBoxRefresh) return;
    final origin = _origin((child.parentData! as _ItemData).index);
    transform.translateByDouble(origin.dx, origin.dy, 0, 1);
  }

  @override
  bool paintsChild(RenderBox child) {
    if (child is RenderBoxRefresh) return child.active;
    if (size.isEmpty) return false;
    final i = (child.parentData! as _ItemData).index;
    return _bounds[2 * i + 1] > _start && _bounds[2 * i] < _start + _extent && !child.size.isEmpty;
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject? child) =>
      _view.clipBehavior == Clip.none ? null : Offset.zero & size;

  @override
  void paint(PaintingContext context, Offset offset) {
    _updateWindow();
    if (_view.clipBehavior == Clip.none) {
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
    for (var i = _first; i < _end; i++) {
      if (!_items[i].size.isEmpty) context.paintChild(_items[i], offset + _origin(i));
    }
    if (refresh != null && refresh.active && !refresh.movesContent) context.paintChild(refresh, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    _updateWindow();
    for (var i = _end - 1; i >= _first; i--) {
      final child = _items[i];
      if (result.addWithPaintOffset(
        offset: _origin(i),
        position: position,
        hitTest: (result, local) => child.hitTest(result, position: local),
      )) {
        return true;
      }
    }
    return false;
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.addTagForChildren(RenderViewport.useTwoPaneSemantics);
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    _updateWindow();
    for (var i = _first; i < _end; i++) {
      if (!_items[i].size.isEmpty) visitor(_items[i]);
    }
    if (_refresh case final refresh? when refresh.active) visitor(refresh);
  }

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
