part of 'index.dart';

extension on AndroidTooltip {
  Widget _buildM2(BuildContext context) {
    final theme = Div.of(context);
    final config = theme.getVar<TooltipThemeData>(Tokens.tooltip);
    final showArrow = arrow ?? config?.arrow ?? false;
    final local = (config?.style?.merge(style) ?? style)?.resolveEnvironment(context);
    final bg = local?.bgColor ?? (theme.isDark ? const Color(0xff616161) : const Color(0xe6616161));
    // 默认深灰即使叠在白色上仍可用白字，不必让每个图标按钮都重复合成和计算亮度。
    final ink =
        local?.color ??
        (local?.bgColor != null &&
                AndroidContrast.prefersBlack(Color.alphaBlend(bg, theme.currentBgColor).computeLuminance())
            ? theme.black
            : theme.white);
    return Tooltip(
      message: message,
      arrow: showArrow,
      placement: placement,
      spacing: spacing,
      popupKey: popupKey,
      triggers: triggers,
      transition: transition,
      style: Style(
        maxWidth: 280,
        minHeight: 32,
        widthFactor: 1,
        heightFactor: 1,
        alignment: .center,
        padding: .symmetric(horizontal: showArrow ? 8 : 16, vertical: 6),
        borderRadius: .circular(4),
        bgColor: bg,
        color: ink,
        iconColor: ink,
        fontSize: 14,
        lineHeight: 20 / 14,
      ).merge(local),
      child: child,
    );
  }
}
