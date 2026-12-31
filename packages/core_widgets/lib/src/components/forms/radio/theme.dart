part of 'radio.dart';

/// [Tokens.radio] 的单选框预设。圆点和整项的点击区域可以分别调整。
@ElModelGenerator.copy()
@immutable
class RadioThemeData with _$RadioThemeData {
  const RadioThemeData({this.size, this.style, this.spacing})
    : assert(size == null || size > 0 && size < double.infinity),
      assert(spacing == null || spacing >= 0 && spacing < double.infinity);

  /// 单选圆点的外径，不含波纹和焦点反馈。
  final double? size;

  /// 整项的热区和文字样式。[Radio.style] 可按字段覆盖。
  @ElFieldGenerator(useMerge: true)
  final Style? style;

  /// 圆点与标签之间的间距。没有标签时不占位。
  final double? spacing;
}
