part of 'index.dart';

extension on AndroidMenuBar {
  Style _itemStyle(BuildContext context, MenuBarItemState item) {
    final vars = Div.of(context);
    // 根项与栏面在同一次 build 中构造，此时 context 仍在栏面外侧。
    final bar = style?.resolveEnvironment(context);
    final backdrop = vars.currentBgColor;
    final surface = bar?.bgColor == null ? backdrop : Color.alphaBlend(bar!.bgColor!, backdrop);
    final shared = vars.getStyle(Tokens.menuBarItem);
    final fill =
        item.item.style?.resolveEnvironment(context).bgColor ??
        itemStyle?.resolveEnvironment(context).bgColor ??
        shared?.resolveEnvironment(context).bgColor;
    return AndroidRowInk(
      backdrop: surface,
      fill: fill,
      foreground: bar?.color ?? vars.currentColor,
      menu: true,
      adjustForeground: bar?.color == null,
      accent: item.expanded ? vars.primary : null,
    ).style.merge(
      const Style(
        minHeight: 48,
        padding: .symmetric(horizontal: 16),
        alignment: .center,
        userSelect: .none,
        fontSize: 14,
        lineHeight: 20 / 14,
        letterSpacing: .1,
        fontWeight: .w500,
      ),
    );
  }
}
