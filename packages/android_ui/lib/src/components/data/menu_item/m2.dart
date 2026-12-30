part of 'index.dart';

typedef _MenuPalette = ({Color backdrop, Color surface, Style row});

/// 将一层菜单中共用的完整普通行样式放在面板作用域内，局部换底或选中的行才重新计算。
abstract final class AndroidMenuInk {
  /// 旧版顶栏菜单的浅色正文为黑色 87%，白底上合成为 #212121。保留宿主指定的正文色。
  static Color foreground(BuildContext context) {
    final theme = Div.of(context);
    final defaults = ComponentProvider.of(context).style.vars;
    return !theme.isDark && theme.textColor == defaults?[Tokens.textColor] ? const .new(0xde000000) : theme.textColor;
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
      color: disabled ? theme.currentColor : AndroidContrast.readableInk(color, theme.currentBgColor, minimum: 3),
    );
  }

  /// 暗色菜单叠在同色卡片上时，单靠黑色投影看不出边界。只抬亮默认的不透明暗色卡面。
  /// 卡片自身已有海拔，额外的白色层随菜单海拔渐进，在默认 8 级时为 10%。
  static Color? elevatedSurface(StyleContext theme) {
    final base = theme.cardColor;
    if (!theme.isDark || base.a < 1 || !base.isDark) return null;
    return Color.alphaBlend(theme.white.withValues(alpha: .1), base);
  }

  static Map<Object, Object> panel(Color backdrop, Color surface, Color ink) => {
    Tokens.currentColor: ink,
    Tokens.currentBgColor: surface,
    AndroidMenuInk: (backdrop: backdrop, surface: surface, row: command(surface, ink)),
  };

  /// 图标、提示和文本在同一条 48 高的操作区内居中，大字允许撑高。
  static Style command(Color surface, Color ink, {Color? fill, Color? accent}) =>
      AndroidRowInk(backdrop: surface, foreground: ink, fill: fill, accent: accent, menu: true).style.merge(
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
