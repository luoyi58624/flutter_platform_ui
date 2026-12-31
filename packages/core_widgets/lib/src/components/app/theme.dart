import 'dart:ui';

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart' show ColorExt;
import 'package:core_widgets/flutter_widgets.dart' show BuildContext;
import 'package:core_widgets/style.dart' show Style;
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

  /// 分割线颜色。
  static const dividerColor = #dividerColor;

  /// 菜单行的快捷键提示色。可随行状态变化，优先级低于显式的快捷键颜色和透明度。
  static const menuShortcutColor = #menuShortcutColor;

  /// 当前容器的背景色，未指定时跟随 [bgColor]。
  static const currentBgColor = #currentBgColor;

  /// 当前容器的文本色，未指定时跟随 [TokenExt.textColor]。
  static const currentColor = #currentColor;

  /// 全局文本、图标样式（Style），此样式会直接作为全局默认样式注入到后代。
  static const text = #text;

  /// 一级标题样式（Style）。
  static const h1 = #h1;

  /// 二级标题样式（Style）。
  static const h2 = #h2;

  /// 三级标题样式（Style）。
  static const h3 = #h3;

  /// 四级标题样式（Style）。
  static const h4 = #h4;

  /// 五级标题样式（Style）。
  static const h5 = #h5;

  /// 六级标题样式（Style）。
  static const h6 = #h6;

  /// 段落样式（Style）。
  static const p = #p;

  /// 高亮文字样式（Style）。
  static const mark = #mark;

  /// 小号文字样式（Style）。
  static const small = #small;

  /// 行内代码样式（Style）。
  static const code = #code;

  /// 键盘按键样式（Style）。
  static const kbd = #kbd;

  /// 按钮和按钮组共用的尺寸、排版、背景与描边（ButtonThemeData）。
  static const button = #button;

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
  /// 颜色由 App 或祖先 Div 提供，缺失时指出未配置的变量。
  Color getColor(Object key) => _readColor(key);

  Color _readColor(Object key, {Brightness? brightness}) {
    final color = getVar<Color>(key, brightness: brightness);
    assert(color != null, '缺少颜色变量 $key，请在 App 或祖先 Div 的 style.vars 中配置。');
    return color!;
  }

  /// 品牌主色。
  Color get primary => getColor(ThemeType.primary);

  /// 辅助强调色。
  Color get secondary => getColor(ThemeType.secondary);

  /// 成功色。
  Color get success => getColor(ThemeType.success);

  /// 信息色。
  Color get info => getColor(ThemeType.info);

  /// 警告色。
  Color get warning => getColor(ThemeType.warning);

  /// 错误色。
  Color get error => getColor(ThemeType.error);

  /// 白色基准。
  Color get white => getColor(Tokens.white);

  /// 黑色基准。
  Color get black => getColor(Tokens.black);

  /// 主题页面底色，不随当前元素的背景变化。
  Color get bgColor => getColor(Tokens.bgColor);

  /// 卡片、对话框等独立容器的底色。
  Color get cardColor => getColor(Tokens.cardColor);

  /// [Tokens.text] 中配置的默认文字色。
  Color get textColor => _readTextColor();

  Color _readTextColor({Brightness? brightness}) {
    final color = getVar<Style>(Tokens.text, brightness: brightness)?.color;
    assert(color != null, '请在 Tokens.text 的 Style 中设置 color。');
    return color!;
  }

  _TextPalette get _containerPalette => .new(currentColor, currentBgColor);

  /// 一级文本，跟随当前容器的前景和背景色。
  Color get primaryTextColor => _containerPalette.primary;

  /// 二级文本，用于副标题和辅助说明。
  Color get secondaryTextColor => _containerPalette.secondary;

  /// 三级文本，用于时间等次要信息。
  Color get tertiaryTextColor => _containerPalette.tertiary;

  /// 四级文本，用于弱化程度最高的附加信息。
  Color get quaternaryTextColor => _containerPalette.quaternary;

  /// [Tokens.text] 中配置的默认图标色。
  Color get iconColor {
    final color = getStyle(Tokens.text)?.iconColor;
    assert(color != null, '请在 Tokens.text 的 Style 中设置 iconColor。');
    return color!;
  }

  /// 菜单、工具条等组件的分割线颜色。
  Color get dividerColor => getColor(Tokens.dividerColor);

  /// 最近容器提供的前景色，未指定时跟随 [textColor]。
  Color get currentColor => getVar<Color>(Tokens.currentColor) ?? textColor;

  /// 最近容器提供的背景色，未指定时跟随 [bgColor]。
  Color get currentBgColor => getVar<Color>(Tokens.currentBgColor) ?? bgColor;

  /// 当前区域是否移除控件的额外点击留白。
  bool get removeHitPadding => getVar<bool>(Tokens.removeHitPadding) ?? false;
}

/// 容器配色与指定主题配色共用同一套文本层级。
final class _TextPalette {
  const _TextPalette(this.text, this.background);

  final Color text;
  final Color background;

  Color get primary => text.mix(background, 20);
  Color get secondary => text.mix(background, 40);
  Color get tertiary => text.mix(background, 60);
  Color get quaternary => text.mix(background, 80);
}

/// 背景色只决定使用亮色或暗色主题，不参与混色，也不读取容器的局部前景和背景。
extension ColorTokenExt on Color {
  Brightness get _brightness => isDark ? .dark : .light;

  /// 只读取所选主题的 [Tokens.text]，不依赖主题底色。
  Color resolveTextColor(BuildContext context) => Div.of(context)._readTextColor(brightness: _brightness);

  /// 两个变量固定从同一张表读取，页面切换明暗不会改变选表。
  _TextPalette _palette(BuildContext context) {
    final div = Div.of(context);
    final mode = _brightness;
    return .new(div._readTextColor(brightness: mode), div._readColor(Tokens.bgColor, brightness: mode));
  }

  /// 一级文本色。
  Color resolvePrimaryTextColor(BuildContext context) => _palette(context).primary;

  /// 二级文本色。
  Color resolveSecondaryTextColor(BuildContext context) => _palette(context).secondary;

  /// 三级文本色。
  Color resolveTertiaryTextColor(BuildContext context) => _palette(context).tertiary;

  /// 四级文本色。
  Color resolveQuaternaryTextColor(BuildContext context) => _palette(context).quaternary;
}
