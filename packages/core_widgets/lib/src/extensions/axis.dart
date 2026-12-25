import 'package:flutter/painting.dart' show Alignment, Axis, AxisDirection, axisDirectionToAxis, flipAxisDirection;

/// 判断布局主轴。
extension AxisExt on Axis {
  /// 是否为水平轴。
  bool get isHorizontal => this == Axis.horizontal;

  /// 是否为垂直轴。
  bool get isVertical => this == Axis.vertical;
}

/// 物理方向对应的轴、对齐点与反方向，不随文字方向变化。
extension AxisDirectionExt on AxisDirection {
  /// 是否向左或向右。
  bool get isHorizontal => axisDirectionToAxis(this).isHorizontal;

  /// 是否向上或向下。
  bool get isVertical => axisDirectionToAxis(this).isVertical;

  /// 当前方向所指边的中点。
  Alignment get toAlignment => switch (this) {
    .up => .topCenter,
    .down => .bottomCenter,
    .left => .centerLeft,
    .right => .centerRight,
  };

  /// 同一轴上的相反方向。
  AxisDirection get flipped => flipAxisDirection(this);
}
