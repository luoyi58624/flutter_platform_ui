part of 'icon_button.dart';

/// [Tokens.iconButton] 的独立预设。按钮热区和图标大小可以分别调整。
@ElModelGenerator.copy()
@immutable
class IconButtonThemeData with _$IconButtonThemeData {
  const IconButtonThemeData({this.size, this.iconSize, this.rounded, this.style});

  /// 正方形点击区域的边长。
  final double? size;

  /// 图标和加载指示器的大小。
  final double? iconSize;

  /// 按钮圆角半径，0 表示直角。
  final double? rounded;

  /// 局部外观和交互样式，例如顶栏可单独将高度设为 100%。
  @ElFieldGenerator(useMerge: true)
  final Style? style;
}
