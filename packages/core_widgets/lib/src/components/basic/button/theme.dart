part of 'button.dart';

/// [Button] 和按钮组可通过上层的 [Tokens.button] 指定预设。
@ElModelGenerator.copy()
@immutable
class ButtonThemeData with _$ButtonThemeData {
  const ButtonThemeData({
    this.minWidth,
    this.minHeight,
    this.blockMinHeight,
    this.rounded,
    this.fontSize,
    this.fontWeight,
    this.iconSize,
    this.bgColor,
    this.borderWidth,
    this.borderColor,
    this.padding,
  });

  /// 块级按钮和铺满的按钮组优先使用 [blockMinHeight]。
  double? minHeightFor({required bool block}) => block ? blockMinHeight ?? minHeight : minHeight;

  /// 按钮的最小宽度。
  final double? minWidth;

  /// 普通按钮的最小高度。
  final double? minHeight;

  /// 块级按钮的最小高度，省略时使用 [minHeight]。
  final double? blockMinHeight;

  /// 按钮圆角半径，0 表示直角。
  final double? rounded;

  /// 按钮文字大小。
  final double? fontSize;

  /// 按钮文字字重。
  final FontWeight? fontWeight;

  /// 按钮内容继承的图标尺寸。
  final double? iconSize;

  /// 预设背景色。预设中未指定时不填充背景。
  final Color? bgColor;

  /// 按钮边框宽度
  final double? borderWidth;

  /// 描边颜色。品牌的描边按钮可在未指定时跟随前景色。
  final Color? borderColor;

  /// 按钮内容的内边距。未指定时沿用平台默认值。
  final EdgeInsets? padding;
}
