part of '../../index.dart';

/// Android 选区端点的圆形方向句柄。
class _AndroidSelectionHandle extends LeafRenderObjectWidget {
  /// 创建方向句柄，尺寸由平台样板统一返回。
  const _AndroidSelectionHandle({super.key, required this.color, required this.type, required this.size});

  final Color color;

  /// 决定形状和尖端位置的端点类型。
  final TextSelectionHandleType type;
  final Size size;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderAndroidSelectionHandle(color, type, size);
  }

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) {
    final visual = renderObject as _RenderAndroidSelectionHandle;
    visual
      ..color = color
      ..type = type
      ..visualSize = size;
  }
}

class _RenderAndroidSelectionHandle extends RenderBox {
  _RenderAndroidSelectionHandle(this._color, this._type, this._visualSize);

  Color _color;
  TextSelectionHandleType _type;
  Size _visualSize;

  set color(Color value) {
    if (_color == value) return;
    _color = value;
    markNeedsPaint();
  }

  set type(TextSelectionHandleType value) {
    if (_type == value) return;
    _type = value;
    markNeedsPaint();
  }

  set visualSize(Size value) {
    if (_visualSize == value) return;
    _visualSize = value;
    markNeedsLayout();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(_visualSize);

  @override
  void performLayout() {
    size = constraints.constrain(_visualSize);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final canvas = context.canvas;
    final paint = Paint()
      ..color = _color
      ..isAntiAlias = true;
    final radius = size.shortestSide / 2;
    final center = offset + size.center(Offset.zero);
    final left = _type == TextSelectionHandleType.left;
    canvas
      ..drawCircle(center, radius, paint)
      ..drawRect(Rect.fromLTWH(left ? center.dx : offset.dx, offset.dy, radius, radius), paint);
  }
}
