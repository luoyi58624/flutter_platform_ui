part of 'resolved.dart';

/// 非文本继承字段：文字方向、鼠标光标、图标字号与颜色。
@ElModelGenerator(generateEquality: true)
@immutable
class InheritedBox with _$InheritedBox {
  /// 创建实例。
  const InheritedBox({this.direction, this.cursor, this.iconSize, this.iconColor});

  /// 全 null 初值（iconSize / iconColor 除外——图标 glyph 有独立默认，
  /// 不回落文本通道）。
  static const InheritedBox initial = InheritedBox(iconSize: 24, iconColor: Color(0xff909399));

  /// 文本方向（LTR / RTL）。CSS 继承。
  final TextDirection? direction;

  /// 鼠标光标。CSS 继承。
  final MouseCursor? cursor;

  /// 图标字号。CSS 继承。
  final double? iconSize;

  /// 图标颜色。CSS 继承。
  final Color? iconColor;
}
