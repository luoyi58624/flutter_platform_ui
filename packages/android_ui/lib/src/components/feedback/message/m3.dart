part of 'index.dart';

extension on AndroidMessage {
  /// 常规消息使用反色表面；显式语义色和实例换底仍保证内容可读。
  (Color, Color) _m3Colors(StyleContext vars, Style local) {
    final bg = local.bgColor ?? (type == null ? vars.inverseSurface : vars.getThemeColor(type!));
    final ink =
        local.color ??
        (bg == vars.inverseSurface ? vars.onInverseSurface : vars.onFill(Color.alphaBlend(bg, vars.currentBgColor)));
    return (bg, ink);
  }
}
