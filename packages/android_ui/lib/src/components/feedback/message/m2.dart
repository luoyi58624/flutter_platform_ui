part of 'index.dart';

extension on AndroidMessage {
  (Color, Color) _m2Colors(StyleContext vars, Style local) {
    final bg =
        local.bgColor ??
        (type != null
            ? vars.getThemeColor(type!)
            : vars.isDark
            ? Color(0xffe0e0e0)
            : Color(0xff323232));
    final background = Color.alphaBlend(bg, vars.currentBgColor);
    final ink = local.color ?? (AndroidContrast.prefersBlack(background.computeLuminance()) ? vars.black : vars.white);
    return (bg, ink);
  }
}
