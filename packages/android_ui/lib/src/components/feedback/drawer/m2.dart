part of 'index.dart';

abstract final class _DrawerSkin {
  static Style styleFor(
    BuildContext context,
    AxisDirection placement, {
    Style? style,
    Color modalColor = const .new(0x99000000),
  }) {
    final vars = Div.of(context);
    final local = vars.getStyle(Tokens.drawer, style)?.resolveEnvironment(context);
    final bg = local?.bgColor ?? vars.cardColor;
    final background = Color.alphaBlend(bg, Color.alphaBlend(modalColor, vars.currentBgColor));
    final ink = local?.color ?? (AndroidContrast.prefersBlack(background.computeLuminance()) ? vars.black : vars.white);
    final side = placement == .left || placement == .right;
    final media = MediaQuery.of(context);
    final width = (media.size.width - media.viewInsets.horizontal - 56).clamp(0.0, 340.0);
    return Style(
      width: side ? width : '100%',
      height: side ? '100%' : '90%',
      maxWidth: side ? null : 640,
      bgColor: bg,
      color: ink,
      iconColor: ink,
      clipBehavior: .antiAlias,
      boxShadow: AndroidShadow.drawer,
      vars: {Tokens.currentColor: ink, Tokens.currentBgColor: background},
    ).merge(local);
  }
}
