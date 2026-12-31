import 'dart:ui';

import 'package:core_widgets/cores.dart';
import 'package:el_annotation/el_annotation.dart';

/// 组件外观变体，留空时由品牌预设选择。
enum ComponentVariant {
  /// 基础外观。
  base,

  /// 实心填充。
  flat,

  /// 描边。
  outline,

  /// 文本。
  text,
}

enum ThemeType implements ElSerialize<ThemeType> {
  primary,
  success,
  info,
  warning,
  error,

  /// 辅助强调色，独立于主色，不表示业务状态。
  secondary;

  static const List<ThemeType> statusTypes = [success, info, warning, error];

  static const List<ThemeType> types = [primary, secondary, ...statusTypes];

  @override
  ThemeType? deserialize(String? str) => str == null ? null : values.asNameMap()[str];

  @override
  String? serialize(ThemeType? obj) => obj?.name;
}

enum LevelType implements ElSerialize<LevelType> {
  xs,
  sm,
  md,
  lg,
  xl;

  static const List<LevelType> types = [xs, sm, md, lg, xl];

  @override
  LevelType? deserialize(String? str) => str == null ? null : values.asNameMap()[str];

  @override
  String? serialize(LevelType? obj) => obj?.name;
}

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

  /// 菜单行的快捷键提示色。可随行状态变化，优先级低于显式的快捷键颜色和透明度。
  static const menuShortcutColor = #menuShortcutColor;

  /// 当前容器的背景色，未指定时跟随 [bgColor]。
  static const currentBgColor = #currentBgColor;

  /// 当前容器的文本色，未指定时跟随 [textColor]。
  static const currentColor = #currentColor;

  /// 平台按钮和按钮组共用的尺寸、排版、背景与描边（Style）。
  static const button = #button;

  /// 块级按钮和按钮组的最小高度，未指定时沿用普通按钮。
  static const buttonBlockHeight = #buttonBlockHeight;

  /// 图标按钮的热区和图标样式（Style）。
  static const iconButton = #iconButton;

  /// 卡片样式（Style）。
  static const card = #card;

  /// 分隔线的样式（Style），用 bgColor 指定线色。
  static const divider = #divider;

  /// 分组标题和内容（GroupBoxThemeData）。
  static const groupBox = #groupBox;

  /// 标签和关闭按钮（TagThemeData）。
  static const tag = #tag;

  /// 列表行样式（Style），组和单行的属性优先。
  static const listTile = #listTile;

  /// 条形和环形进度的样式（Style）。
  static const progress = #progress;

  /// 页签容器样式（Style）。
  static const tabs = #tabs;

  /// 顶栏样式和标题布局（AppBarThemeData）。
  static const appBar = #appBar;

  /// 底栏样式（Style）。
  static const bottomTabBar = #bottomTabBar;

  /// 浮动工具栏样式（Style）。
  static const floatingToolbar = #floatingToolbar;

  /// 复选框的交互区样式（Style）。
  static const checkbox = #checkbox;

  /// 单选框的交互区样式（Style）。
  static const radio = #radio;

  /// 开关的交互区、轨道和滑块（SwitchThemeData）。
  static const switchControl = #switchControl;

  /// 单值与区间滑块共用的尺寸、颜色和动效（SliderThemeData）。
  static const slider = #slider;

  /// 输入框、数字框、选择器共用的外观（InputThemeData）。
  static const input = #input;

  /// 数字输入框专属样式（Style）。
  static const inputNumber = #inputNumber;

  /// 选择器触发区样式（Style）。
  static const select = #select;

  /// 滚轮的标题和选项（PickerThemeData）。
  static const picker = #picker;

  /// 表单项外观（FormItemThemeData）。
  static const formItem = #formItem;

  /// 表头和数据行（TableThemeData）。
  static const table = #table;

  /// 树的缩进和行样式（TreeThemeData）。
  static const tree = #tree;

  /// 菜单面板及各类行样式（MenuStyle）。
  static const menu = #menu;

  /// 菜单栏根项样式（Style）。
  static const menuBarItem = #menuBarItem;

  /// 对话框面板样式（Style）。
  static const dialog = #dialog;

  /// 抽屉面板样式（Style）。
  static const drawer = #drawer;

  /// 消息面板样式（Style）。
  static const message = #message;

  /// 轻提示面板样式（Style）。
  static const toast = #toast;

  /// 轻提示在浮层中的位置（AlignmentGeometry），不改变正文对齐。
  static const toastAlignment = #toastAlignment;

  /// 气泡提示的样式和箭头（TooltipThemeData）。
  static const tooltip = #tooltip;

  /// 是否移除单选框、复选框和开关的额外点击留白（[bool]，默认 false）。
  /// 列表项可在行内设为 true，后代可局部设为 false 恢复。
  /// 不建议全局开启，以免缩小独立控件的点击范围。
  static const removeHitPadding = #removeHitPadding;
}

/// 通过 `Div.of(context)` 读取最近的主题变量，仅订阅实际用到的键。
extension TokenExt on StyleContext {
  /// 根样式和未声明颜色变量时的回退逻辑共用的默认亮色表。
  static const lightColors = <Object, Color>{
    Tokens.white: Color(0xffffffff),
    Tokens.black: Color(0xff000000),
    Tokens.bgColor: Color(0xffeeeeee),
    Tokens.cardColor: Color(0xffffffff),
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
  static const darkColors = <Object, Color>{
    Tokens.bgColor: Color(0xff303438),
    Tokens.cardColor: Color(0xff3a3e42),
    Tokens.textColor: Color(0xfff1f2f3),
    Tokens.iconColor: Color(0xfff1f2f3),
    Tokens.dividerColor: Color(0x24ffffff),
  };

  /// 祖先未声明该颜色时才查中性预设，且仅明暗值不同的键需要订阅主题模式。
  Color _color(Object key) {
    final color = getVar<Color>(key);
    if (color != null) return color;
    final dark = darkColors[key];
    return dark != null && isDark ? dark : lightColors[key]!;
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
