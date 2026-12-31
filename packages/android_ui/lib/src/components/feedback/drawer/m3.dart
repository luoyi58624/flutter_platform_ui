part of 'index.dart';

abstract final class _M3Drawer {
  /// 只给远离屏幕边缘的一侧加圆角；上下抽屉使用底部面板的 28 圆角。
  static Style styleFor(BuildContext context, AxisDirection edge, Style? style, Color scrim) {
    final vars = Div.of(context);
    final custom = vars.getStyle(Tokens.drawer, style)?.resolveEnvironment(context);
    final side = edge == .left || edge == .right;
    final bg = custom?.bgColor ?? (side ? vars.cardColor : vars.surfaceContainer);
    final surface = Color.alphaBlend(bg, Color.alphaBlend(scrim, vars.currentBgColor));
    final ink = custom?.color ?? AndroidContrast.readableInk(vars.textColor, surface);
    final screen = MediaQuery.of(context);
    final width = (screen.size.width - screen.viewInsets.horizontal - 56).clamp(0.0, 360.0);
    const corner = Radius.circular(16);
    const sheet = Radius.circular(28);
    return Style(
      width: side ? width : '100%',
      height: side ? '100%' : '90%',
      maxWidth: side ? null : 640,
      borderRadius: switch (edge) {
        .left => const .only(topRight: corner, bottomRight: corner),
        .right => const .only(topLeft: corner, bottomLeft: corner),
        .up => const .vertical(bottom: sheet),
        .down => const .vertical(top: sheet),
      },
      clipBehavior: .antiAlias,
      bgColor: bg,
      color: ink,
      iconColor: custom?.color ?? vars.iconColor,
      vars: {Tokens.currentColor: ink, Tokens.currentBgColor: surface},
    ).merge(custom);
  }
}
