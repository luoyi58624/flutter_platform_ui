part of 'resolved.dart';

/// 非文本继承字段组（5 个字段）：direction / cursor / pointerEvents /
/// iconSize / iconColor。
@ElModelGenerator(generateEquality: true)
@immutable
class InheritedBox with _$InheritedBox {
  /// 创建实例。
  const InheritedBox({this.direction, this.cursor, this.pointerEvents, this.iconSize, this.iconColor});

  /// 全 null 初值（iconSize / iconColor 除外——图标 glyph 有独立默认，
  /// 不回落文本通道）。
  static const InheritedBox initial = InheritedBox(iconSize: 24, iconColor: Color(0xff909399));

  /// 文本方向（LTR / RTL）。CSS 继承。
  final TextDirection? direction;

  /// 鼠标光标。CSS 继承。
  final MouseCursor? cursor;

  /// 指针命中行为（CSS `pointer-events` 子集）。CSS 继承；hitTest 期实时读取，
  /// 无 layout / paint damage（变化所在帧结束后 MouseTracker 重命中即生效）。
  final PointerEvents? pointerEvents;

  /// 图标字号。CSS 继承。
  final double? iconSize;

  /// 图标颜色。CSS 继承。
  final Color? iconColor;
}
