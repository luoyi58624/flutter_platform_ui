part of '../viewport.dart';

/// 多子节点视口：对所有子项进行布局，只绘制与可视窗口相交的子项。
/// 仅滚动偏移变化时，复用已有布局结果，无需重新布局子项。
class MultiScrollViewport extends _BoxViewport {
  MultiScrollViewport({
    super.key,
    required super.axisDirection,
    required super.offset,
    required this.padding,
    required this.spacing,
    required super.clipBehavior,
    required super.dragDevices,
    required super.hitTestBehavior,
    required Widget? refresh,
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

  final EdgeInsets padding;
  final double spacing;

  @override
  RenderBox createRenderObject(BuildContext context) => _RenderMultiScrollViewport(this);

  @override
  void updateRenderObject(BuildContext context, RenderBox renderObject) {
    (renderObject as _RenderMultiScrollViewport).update(this);
  }
}

class _RenderMultiScrollViewport extends _RenderBoxViewport<MultiScrollViewport> {
  _RenderMultiScrollViewport(super.view);

  final _items = <RenderBox>[];
  // 每项一对主轴起止坐标，按滚动方向递增，间距不计入子项范围。
  var _bounds = Float64List(0);
  double _stride = 0;

  @override
  void update(MultiScrollViewport view) {
    if (_view.padding != view.padding || _view.spacing != view.spacing) markNeedsLayout();
    super.update(view);
  }

  double _cross(Size size) => _vertical ? size.width : size.height;

  @override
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
  void _paintBody(PaintingContext context, Offset offset) {
    _updateWindow();
    for (var i = _first; i < _end; i++) {
      if (!_items[i].size.isEmpty) context.paintChild(_items[i], offset + _origin(i));
    }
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
  void _visitBody(RenderObjectVisitor visitor) {
    _updateWindow();
    for (var i = _first; i < _end; i++) {
      if (!_items[i].size.isEmpty) visitor(_items[i]);
    }
  }
}
