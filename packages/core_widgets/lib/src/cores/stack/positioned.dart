part of 'stack.dart';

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
