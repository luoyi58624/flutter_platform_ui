import '../cores/div/index.dart' show StyleContext;
import '../official_widgets.dart' show Color;
import 'theme.dart' show ThemeType;

/// 组件预设和局部 Style.vars 共用的变量键。语义色直接以 [ThemeType] 为键。
class Tokens {
  Tokens._();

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

  /// 分割线颜色。
  static const dividerColor = #dividerColor;

  /// 当前容器的背景色，未指定时跟随 [bgColor]。
  static const currentBgColor = #currentBgColor;

  /// 当前容器的文本色，未指定时跟随 [textColor]。
  static const currentColor = #currentColor;

  /// 是否移除单选框、复选框和开关的额外点击留白（[bool]，默认 false）。
  /// 列表项可在行内设为 true，后代可局部设为 false 恢复。
  /// 不建议全局开启，以免缩小独立控件的点击范围。
  static const removeHitPadding = #removeHitPadding;
}

/// 根样式与未安装组件预设时的读取共用一份中性配色，不从包入口导出。
abstract final class DefaultTokens {
  static const light = <Object, Color>{
    Tokens.white: Color(0xffffffff),
    Tokens.black: Color(0xff000000),
    Tokens.bgColor: Color(0xffffffff),
    Tokens.cardColor: Color(0xffeeeeee),
    Tokens.textColor: Color(0xff242424),
    Tokens.iconColor: Color(0xff242424),
    Tokens.dividerColor: Color(0x18000000),
    ThemeType.primary: Color(0xff409eff),
    ThemeType.secondary: Color(0xff409eff),
    ThemeType.success: Color(0xff67c23a),
    ThemeType.info: Color(0xff909399),
    ThemeType.warning: Color(0xffe6a23c),
    ThemeType.error: Color(0xfff56c6c),
  };

  /// 中性暗色变量，只覆盖需要变化的键。
  static const dark = <Object, Color>{
    Tokens.bgColor: Color(0xff303438),
    Tokens.cardColor: Color(0xff3a3e42),
    Tokens.textColor: Color(0xfff1f2f3),
    Tokens.iconColor: Color(0xfff1f2f3),
    Tokens.dividerColor: Color(0x24ffffff),
  };
}

/// 通过 `Div.of(context)` 读取最近的主题变量，仅订阅实际用到的键。
extension TokenExt on StyleContext {
  /// 祖先未声明该颜色时才查中性预设，且仅明暗值不同的键需要订阅主题模式。
  Color _color(Object key) {
    final color = getVar<Color>(key);
    if (color != null) return color;
    final dark = DefaultTokens.dark[key];
    return dark != null && isDark ? dark : DefaultTokens.light[key]!;
  }

  /// 白色基准。
  Color get white => _color(Tokens.white);

  /// 黑色基准。
  Color get black => _color(Tokens.black);

  /// 主题页面底色，不随当前元素的背景变化。
  Color get bgColor => _color(Tokens.bgColor);

  /// 卡片、对话框等独立容器的底色。
  Color get cardColor => _color(Tokens.cardColor);

  /// 主题默认文字色。
  Color get textColor => _color(Tokens.textColor);

  /// 主题默认图标色。
  Color get iconColor => _color(Tokens.iconColor);

  /// 菜单、工具条等组件的分割线颜色。
  Color get dividerColor => _color(Tokens.dividerColor);

  /// 最近容器提供的前景色，未指定时跟随 [textColor]。
  Color get currentColor => getVar<Color>(Tokens.currentColor) ?? textColor;

  /// 最近容器提供的背景色，未指定时跟随 [bgColor]。
  Color get currentBgColor => getVar<Color>(Tokens.currentBgColor) ?? bgColor;

  /// 当前区域是否移除控件的额外点击留白。
  bool get removeHitPadding => getVar<bool>(Tokens.removeHitPadding) ?? false;

  /// 按语义类型读取颜色，适用于由组件参数决定的动态类型。
  Color getThemeColor(ThemeType type) => _color(type);

  /// 品牌主色。
  Color get primary => getThemeColor(.primary);

  /// 辅助强调色。
  Color get secondary => getThemeColor(.secondary);

  /// 成功色。
  Color get success => getThemeColor(.success);

  /// 信息色。
  Color get info => getThemeColor(.info);

  /// 警告色。
  Color get warning => getThemeColor(.warning);

  /// 错误色。
  Color get error => getThemeColor(.error);
}
