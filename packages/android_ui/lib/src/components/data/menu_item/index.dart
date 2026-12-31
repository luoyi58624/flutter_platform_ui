import 'package:android_ui/src/core.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/contrast.dart';
import '../../../commons/row_ink.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 菜单项数据，与基础 MenuItem 完全互通；选择与激活逻辑仍由 Menu 负责。
class AndroidMenuItem extends MenuItem {
  const AndroidMenuItem({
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
  const AndroidMenuItem.group({required super.title, super.style}) : super.group();

  /// 分隔线不参与交互，其样式仍可逐项覆盖。
  const AndroidMenuItem.divider({super.style}) : super.divider();

  /// 供 AndroidMenu 及其他需要相同外观的菜单显式注入。
  /// 菜单共享样式及 MenuItem.style 由基础菜单最后合并。
  static Style styleFor(BuildContext context, MenuItem item) {
    final vars = Div.of(context);
    final local = item.style?.resolveEnvironment(context);
    // 子菜单直接继承父 MenuStyle，再合并 submenuStyle，不会重新进入 AndroidMenu.build。
    // 从当前面板取最终样式，否则独立换底色的子层会沿用父级文字色。
    final menu = context.findAncestorWidgetOfExactType<Menu>()?.style;
    final panel = menu?.style?.resolveEnvironment(context);
    final palette = vars.getVar<_MenuPalette>(AndroidMenuInk);
    final surface = palette != null && panel?.bgColor != null
        ? Color.alphaBlend(panel!.bgColor!, palette.backdrop)
        : vars.currentBgColor;
    final inherited = vars.currentColor;
    final ink = surface == vars.currentBgColor || panel?.color != inherited
        ? panel?.color ?? inherited
        : AndroidContrast.readableInk(inherited, surface);
    if (item.isDivider) {
      return Style(
        height: 1,
        margin: .symmetric(vertical: 8),
        bgColor: context.useM3 ? vars.dividerColor : ink.withValues(alpha: .12),
      );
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
        color: AndroidContrast.readableInk(ink.withValues(alpha: .68), surface),
      );
    }
    final fill = local?.bgColor ?? menu?.itemStyle?.resolveEnvironment(context).bgColor;
    final checked = item.selected && menu != null && item.showsCheck(menu);
    final highlighted = item.selected && !checked;
    final colors = !highlighted && fill == null && palette?.surface == surface && palette?.row.color == ink
        ? palette!.row
        : AndroidMenuInk.command(context, surface, ink, fill: fill, accent: highlighted ? vars.primary : null);
    // 选中由框内的勾表达，不让表示「子菜单已展开」的状态层把该行染色。
    return checked ? colors.copyWith(onSelected: null) : colors;
  }

  /// 在原行上附加波纹，不创建第二个激活动作或读屏边界。
  static Widget decorate(BuildContext context, MenuItem item, Div row) => AndroidRowInk.ripple(row);
}

typedef _MenuPalette = ({Color backdrop, Color surface, Style row});

/// 将一层菜单中共用的完整普通行样式放在面板作用域内，局部换底或选中的行才重新计算。
abstract final class AndroidMenuInk {
  /// 旧版顶栏菜单的浅色正文为黑色 87%，白底上合成为 #212121。保留宿主指定的正文色。
  static Color foreground(BuildContext context) {
    final theme = Div.of(context);
    if (context.useM3) return theme.textColor;
    final defaults = ComponentProvider.of(context).style.vars;
    return !theme.isDark && theme.textColor == defaults?[Tokens.textColor] ? const .new(0xde000000) : theme.textColor;
  }

  /// 48 宽槽位里的 24 图标实际画出 18 的方框；不创建第二个可点击、可聚焦控件。
  static MenuCheckIndicator check({required bool compact}) =>
      compact ? const (width: 24.0, build: _indicator) : const (width: 48.0, build: _indicator);

  static Widget _indicator(BuildContext context, bool checked, bool disabled) {
    final theme = Div.of(context);
    final color = context.useM3
        ? (checked ? theme.primary : theme.iconColor)
        : (checked ? theme.secondary : theme.textColor.withValues(alpha: .54));
    return Icon(
      checked ? Icons.check_box : Icons.check_box_outline_blank,
      size: 24,
      color: disabled ? theme.currentColor : AndroidContrast.readableInk(color, theme.currentBgColor, minimum: 3),
    );
  }

  static Map<Object, Object> panel(BuildContext context, Color backdrop, Color surface, Color ink) => {
    Tokens.currentColor: ink,
    Tokens.currentBgColor: surface,
    AndroidMenuInk: (backdrop: backdrop, surface: surface, row: command(context, surface, ink)),
  };

  /// 图标、提示和文本在同一条 48 高的操作区内居中，大字允许撑高。
  static Style command(BuildContext context, Color surface, Color ink, {Color? fill, Color? accent}) {
    final colors = context.useM3
        ? Div.of(context)._m3Command(surface, ink, fill, accent != null)
        : AndroidRowInk(backdrop: surface, foreground: ink, fill: fill, accent: accent, menu: true);
    return colors.style.merge(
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
}
