import 'package:android_ui/src/core.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/contrast.dart';
import '../../../commons/row_ink.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 菜单项数据，与基础 MenuItem 完全互通；选择与激活逻辑仍由 Menu 负责。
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
      return Style(height: 1, margin: .symmetric(vertical: 8), bgColor: ink.withValues(alpha: .12));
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
        : AndroidMenuInk.command(surface, ink, fill: fill, accent: highlighted ? vars.primary : null);
    // 选中由框内的勾表达，不让表示「子菜单已展开」的状态层把该行染色。
    return checked ? colors.copyWith(onSelected: null) : colors;
  }

  /// 在原行上附加波纹，不创建第二个激活动作或读屏边界。
  static Widget decorate(BuildContext context, MenuItem item, Div row) => AndroidRowInk.ripple(row);
}
