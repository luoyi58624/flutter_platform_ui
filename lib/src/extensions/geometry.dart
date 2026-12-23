import 'package:flutter/painting.dart' show Axis, AxisDirection, Offset, Rect, Size;

/// 将尺寸的宽高映射为坐标。
extension SizeExt on Size {
  /// 以宽为横坐标、高为纵坐标。
  Offset get toOffset => Offset(width, height);
}

/// 坐标与尺寸转换、边界限制和轴向判断。
extension OffsetExt on Offset {
  /// 以横坐标为宽、纵坐标为高，保留分量的正负号。
  Size get toSize => Size(dx, dy);

  /// 将坐标限制在原点与 [size] 构成的矩形内，包含右边和下边。
  Offset clampToSize(Size size) => clampToRect(Offset.zero & size);

  /// 分别将横纵坐标限制在 [rect] 的左右、上下边界之间，包含边界。
  Offset clampToRect(Rect rect) => Offset(dx.clamp(rect.left, rect.right), dy.clamp(rect.top, rect.bottom));

  /// 取 [axis] 上的位移方向。分量为零时取正向，即向右或向下。
  AxisDirection directionOf(Axis axis) => switch (axis) {
    .horizontal => dx < 0 ? .left : .right,
    .vertical => dy < 0 ? .up : .down,
  };
}
