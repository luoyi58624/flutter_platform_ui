part of 'button.dart';

/// [Button] 和按钮组可通过上层的 [Tokens.button] 指定预设。
@ElModelGenerator.copy()
@immutable
class ButtonThemeData with _$ButtonThemeData {
  const ButtonThemeData({
    this.height,
    this.blockHeight,
    this.rounded,
    this.fontSize,
    this.iconSize,
    this.bgColor,
    this.borderWidth,
    this.borderColor,
  });

  /// 块级按钮和铺满的按钮组优先使用 [blockHeight]。
  double? heightFor({required bool block}) => block ? blockHeight ?? height : height;

  /// 普通按钮的最小高度。基础按钮显式指定实例样式时不读取此预设。
  final double? height;

  /// 块级按钮的最小高度，省略时使用 [height]。
  final double? blockHeight;

  /// 按钮圆角半径，0 表示直角。
  final double? rounded;

  /// 按钮文字大小。
  final double? fontSize;

  /// 按钮内容继承的图标尺寸。
  final double? iconSize;

  /// 预设背景色。预设中未指定时不填充背景。
  final Color? bgColor;

  /// 描边宽度。只指定颜色时默认为 1，设为 0 关闭描边。
  final double? borderWidth;

  /// 描边颜色。品牌的描边按钮可在未指定时跟随前景色。
  final Color? borderColor;

  /// 基础按钮的统一描边。没有配置边框时不创建装饰。
  Border? get border {
    final width = borderWidth ?? (borderColor == null ? 0.0 : 1.0);
    return width > 0 ? .all(borderWidth: width, borderColor: borderColor) : null;
  }
}
