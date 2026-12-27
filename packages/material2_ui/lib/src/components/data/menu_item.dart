import 'package:material2_ui/src/core.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../commons/contrast.dart';
import '../../commons/row_ink.dart';
import '../../theme.dart';

/// 菜单普通行、分组标题和分隔线的局部样式。
@immutable
class M2MenuItemThemeData {
  const M2MenuItemThemeData({this.itemStyle, this.groupStyle, this.dividerStyle});

  /// 普通行样式，在 M2 默认状态色之后合并。
  final Style? itemStyle;

  /// 分组标题样式，默认 40 高、14 字号、500 字重。
  final Style? groupStyle;

  /// 分隔线样式，默认 1 高、上下外边距 8。
  final Style? dividerStyle;

  /// 各槽位逐字段合并，不因只覆盖颜色而丢失祖先尺寸。
  M2MenuItemThemeData merge(M2MenuItemThemeData? other) => other == null
      ? this
      : M2MenuItemThemeData(
          itemStyle: itemStyle?.merge(other.itemStyle) ?? other.itemStyle,
          groupStyle: groupStyle?.merge(other.groupStyle) ?? other.groupStyle,
          dividerStyle: dividerStyle?.merge(other.dividerStyle) ?? other.dividerStyle,
        );
}

/// Material 2 菜单项数据，与基础 MenuItem 完全互通；选择与激活逻辑仍由 Menu 负责。
class M2MenuItem extends MenuItem {
  const M2MenuItem({
    super.title,
    super.leading,
    super.trailing,
    super.shortcut,
    super.disabled,

    /// 省略为普通命令。显式传 true / false 在叶子行尾显示已选 / 未选框，
    /// 整行共用一个操作。显式后缀和子菜单箭头优先。
    super.selected,
    super.autofocus,
    super.style,
    super.onPressed,
    super.children,
    super.submenuStyle,
  });

  /// 分组标题不是命令，不参与焦点、滑选和波纹。
  const M2MenuItem.group({required super.title, super.style}) : super.group();

  /// 分隔线不参与交互，其样式仍可逐项覆盖。
  const M2MenuItem.divider({super.style}) : super.divider();

  /// 供 M2Menu 及其他需要相同外观的菜单显式注入。
  /// 菜单共享样式及 MenuItem.style 由基础菜单最后合并。
  static Style styleFor(BuildContext context, MenuItem item) {
    final vars = Div.of(context);
    final local = item.style?.resolveEnvironment(context);
    final shared = vars.getVar<M2MenuItemThemeData>(M2MenuItemThemeData) ?? const M2MenuItemThemeData();
    final theme = shared.merge(local?.vars?[M2MenuItemThemeData] as M2MenuItemThemeData?);
    // 子菜单直接继承父 MenuStyle，再合并 submenuStyle，不会重新进入 M2Menu.build。
    // 从当前面板取最终样式，否则独立换底色的子层会沿用父级文字色。
    final menu = context.findAncestorWidgetOfExactType<Menu>()?.style;
    final panel = menu?.style?.resolveEnvironment(context);
    final palette = vars.getVar<_MenuPalette>(M2MenuInk);
    final surface = palette != null && panel?.bgColor != null
        ? Color.alphaBlend(panel!.bgColor!, palette.backdrop)
        : vars.currentBgColor;
    final inherited = vars.currentColor;
    final ink = surface == vars.currentBgColor || panel?.color != inherited
        ? panel?.color ?? inherited
        : M2Contrast.readableInk(inherited, surface);
    if (item.isDivider) {
      return Style(
        height: 1,
        margin: .symmetric(vertical: 8),
        bgColor: ink.withValues(alpha: .12),
      ).merge(theme.dividerStyle);
    }
    if (item.isGroup) {
      return Style(
        minHeight: 40,
        padding: .symmetric(horizontal: 16, vertical: 8),
        alignment: AlignmentDirectional.centerStart,
        fontSize: 14,
        lineHeight: 20 / 14,
        letterSpacing: .1,
        fontWeight: .w500,
        color: M2Contrast.readableInk(ink.withValues(alpha: .68), surface),
      ).merge(theme.groupStyle);
    }
    final fill =
        local?.bgColor ??
        menu?.itemStyle?.resolveEnvironment(context).bgColor ??
        theme.itemStyle?.resolveEnvironment(context).bgColor;
    final checked = item.selected && menu != null && item.showsCheck(menu);
    final highlighted = item.selected && !checked;
    final colors = !highlighted && fill == null && palette?.surface == surface && palette?.row.color == ink
        ? palette!.row
        : M2MenuInk.command(surface, ink, fill: fill, accent: highlighted ? vars.primary : null);
    // 选中由框内的勾表达，不让表示「子菜单已展开」的状态层把该行染色。
    return (checked ? colors.copyWith(onSelected: null) : colors).merge(theme.itemStyle);
  }

  /// 在原行上附加波纹，不创建第二个激活动作或读屏边界。
  static Widget decorate(BuildContext context, MenuItem item, Div row) => M2RowInk.ripple(row);
}

typedef _MenuPalette = ({Color backdrop, Color surface, Style row});

/// 将一层菜单中共用的完整普通行样式放在面板作用域内，局部换底或选中的行才重新计算。
abstract final class M2MenuInk {
  /// 旧版顶栏菜单的浅色正文为黑色 87%，白底上合成为 #212121。保留宿主指定的正文色。
  static Color foreground(StyleContext theme) =>
      !theme.isDark && theme.textColor == M2Theme.style.vars?[Tokens.textColor]
      ? const .new(0xde000000)
      : theme.textColor;

  /// Roboto 自身不含中文，保留宿主的中文字体及 Web 离线字体回退。
  static List<String>? fallback(StyleContext theme) {
    final text = theme.textStyle;
    final family = text.fontFamily;
    if (family == null || family == 'Roboto') return text.fontFamilyFallback;
    return [family, ...?text.fontFamilyFallback];
  }

  /// 48 宽槽位里的 24 图标实际画出 18 的方框；不创建第二个可点击、可聚焦控件。
  static MenuCheckIndicator check({required bool compact}) =>
      compact ? const (width: 24.0, build: _indicator) : const (width: 48.0, build: _indicator);

  static Widget _indicator(BuildContext context, bool checked, bool disabled) {
    final theme = Div.of(context);
    final color = checked ? theme.secondary : theme.textColor.withValues(alpha: .54);
    return Icon(
      checked ? Icons.check_box : Icons.check_box_outline_blank,
      size: 24,
      color: disabled ? theme.currentColor : M2Contrast.readableInk(color, theme.currentBgColor, minimum: 3),
    );
  }

  /// 暗色菜单叠在同色卡片上时，单靠黑色投影看不出边界。只抬亮默认的不透明暗色卡面。
  /// 卡片自身已有海拔，额外的白色层随菜单海拔渐进，在默认 8 级时为 10%。
  static Color? elevatedSurface(StyleContext theme, {double elevation = 8}) {
    if (!theme.isDark || elevation <= 0) return null;
    final base = theme.cardColor;
    if (base.a < 1 || !base.isDark) return null;
    final level = elevation.clamp(0.0, 24.0);
    return Color.alphaBlend(theme.white.withValues(alpha: .15 * level / (level + 4)), base);
  }

  static Map<Object, Object> panel(Color backdrop, Color surface, Color ink) => {
    Tokens.currentColor: ink,
    Tokens.currentBgColor: surface,
    M2MenuInk: (backdrop: backdrop, surface: surface, row: command(surface, ink)),
  };

  /// 图标、提示和文本在同一条 48 高的操作区内居中，大字允许撑高。
  static Style command(Color surface, Color ink, {Color? fill, Color? accent}) =>
      M2RowInk(backdrop: surface, foreground: ink, fill: fill, accent: accent, menu: true).style.merge(
        const .new(
          minHeight: 48,
          padding: .symmetric(horizontal: 16, vertical: 8),
          alignment: AlignmentDirectional.centerStart,
          fontSize: 16,
          lineHeight: 1.5,
          letterSpacing: .15,
          iconSize: 24,
          cursor: SystemMouseCursors.click,
          userSelect: .none,
          onDisabled: .new(cursor: SystemMouseCursors.forbidden),
        ),
      );
}
