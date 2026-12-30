part of 'index.dart';

extension on AndroidDialog {
  Widget _buildM2(BuildContext context) {
    final vars = Div.of(context);
    final local = vars.getStyle(Tokens.dialog, style)!.resolveEnvironment(context);
    final bg = local.bgColor ?? vars.cardColor;
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    final explicit = local.color;
    final luminance = background.computeLuminance();
    final ink = explicit ?? (AndroidContrast.prefersBlack(luminance) ? vars.black : vars.white);
    final bodyInk =
        explicit ??
        AndroidContrast.readableInk(ink.withValues(alpha: .60), background, luminance: luminance, contrast: ink);
    return Dialog(
      title: title,
      footer: footer,
      dismissible: dismissible,
      footerInset: footer is DialogActionBar ? (footer as DialogActionBar).inset : null,
      style: Style(
        bgColor: bg,
        color: ink,
        iconColor: ink,
        vars: {Tokens.currentColor: ink, Tokens.currentBgColor: background},
        borderRadius: local.clipPath == null ? .circular(4) : null,
      ).merge(local),
      titleStyle: .new(padding: .fromLTRB(24, 18, 24, 0), fontSize: 20, fontWeight: .w500, lineHeight: 1.4, color: ink),
      bodyStyle: .new(minHeight: 48, fontSize: 14, lineHeight: 20 / 14, color: bodyInk),
      padding: .fromLTRB(24, title == null ? 18 : 8, 24, footer == null ? 18 : 0),
      child: child,
    );
  }
}
