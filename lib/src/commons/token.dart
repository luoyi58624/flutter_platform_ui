class ElTokens {
  ElTokens._();

  /// 白色基准，默认纯白。
  static const white = #white;

  /// 黑色基准，默认纯黑。
  static const black = #black;

  /// 页面背景色。
  static const bgColor = #bgColor;

  /// 卡片等独立容器的背景色。
  static const cardColor = #cardColor;

  /// 全局文本颜色。
  static const textColor = #textColor;

  /// 全局图标颜色。
  static const iconColor = #iconColor;

  /// 当前容器的背景色，未指定时跟随 [bgColor]。
  static const currentBgColor = #currentBgColor;

  /// 当前容器的文本色，未指定时跟随 [textColor]。
  static const currentColor = #currentColor;

  /// 是否移除单选框、复选框、开关和图标按钮的额外点击留白（[bool]，默认 false）。
  /// `ElListTile` 在行内设为 true，后代可局部设为 false 恢复。显式的图标按钮边长优先。
  /// 不建议全局开启，以免缩小独立控件的点击范围。
  static const removeHitPadding = #removeHitPadding;
}
