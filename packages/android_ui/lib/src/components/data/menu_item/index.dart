import 'package:android_ui/src/core.dart';
import 'package:material_ui/material_ui.dart' show Icons;

import '../../../commons/contrast.dart';
import '../../../commons/row_ink.dart';

part 'm2.dart';
part 'm3.dart';

typedef _MenuPalette = ({Color backdrop, Color surface, Style row});

/// 将一层菜单中共用的完整普通行样式放在面板作用域内，局部换底或选中的行才重新计算。
abstract final class AndroidMenuInk {
  /// 选择框和菜单项复用同一套色阶。子层独立换底时，按当前面板重新计算对比度。
  static Style itemStyle(BuildContext context, MenuItem item, [MenuStyle? menu]) {
    final vars = Div.of(context);
    final local = item.style?.resolveEnvironment(context);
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

  /// 旧版顶栏菜单的浅色正文为黑色 87%，白底上合成为 #212121。保留宿主指定的正文色。
  static Color foreground(BuildContext context) {
    final theme = Div.of(context);
    final color = theme.textColor;
    if (context.useM3 || theme.isDark) return color;
    final text = Components.instance.style.vars?[Tokens.text] as Style?;
    return color == text?.color ? const .new(0xde000000) : color;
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
