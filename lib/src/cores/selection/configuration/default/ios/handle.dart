part of '../../index.dart';

/// iOS 棒棒糖句柄视觉（圆头 + 细杆；left 圆头在上、right 圆头在下）。
class _IosSelectionHandle extends LeafRenderObjectWidget {
  /// 创建圆头与细杆组成的选区句柄。
  const _IosSelectionHandle({
    super.key,
    required this.color,
    required this.type,
    required this.size,
    required this.lineHeight,
  });

  final Color color;

  /// 决定圆头方向和细杆位置的端点类型。
  final TextSelectionHandleType type;
  final Size size;

  /// 细杆对齐的文字行高度。
  final double lineHeight;

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderIosSelectionHandle(color, type, size, lineHeight);
  }

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) {
    final visual = renderObject as _RenderIosSelectionHandle;
    visual
      ..color = color
      ..type = type
      ..visualSize = size
      ..lineHeight = lineHeight;
  }
}

class _RenderIosSelectionHandle extends RenderBox {
  _RenderIosSelectionHandle(this._color, this._type, this._visualSize, this._lineHeight);

  Color _color;
  TextSelectionHandleType _type;
  Size _visualSize;
  double _lineHeight;

  set lineHeight(double value) {
    if (_lineHeight == value) return;
    _lineHeight = value;
    markNeedsPaint();
  }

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

  static const _radius = 6.0;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_type == TextSelectionHandleType.collapsed) return;
    final canvas = context.canvas;
    final paint = Paint()
      ..color = _color
      ..isAntiAlias = true;
    final x = offset.dx + size.width / 2;
    final left = _type == TextSelectionHandleType.left;
    final lineBottom = offset.dy + (left ? size.height : _lineHeight);
    final lineTop = lineBottom - _lineHeight;
    final headY = offset.dy + (left ? _radius : size.height - _radius);
    canvas
      ..drawRect(Rect.fromLTRB(x - 1, lineTop, x + 1, lineBottom), paint)
      ..drawCircle(Offset(x, headY), _radius, paint);
  }
}
