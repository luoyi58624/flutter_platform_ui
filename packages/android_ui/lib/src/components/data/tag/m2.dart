part of 'index.dart';

extension on AndroidTagState {
  (Color?, Color, Color?) _m2Chip(StyleContext vars, Color accent, Style? local) {
    final tint = selectable && !selected ? vars.currentColor : accent;
    final backdrop = vars.currentBgColor;
    final fill =
        local?.bgColor ??
        switch (_variant) {
          .base => Color.alphaBlend(tint.withValues(alpha: selected ? .18 : .12), backdrop),
          .flat => tint,
          .outline || .text => null,
        };
    final background = fill == null ? backdrop : Color.alphaBlend(fill, backdrop);
    final ink =
        local?.color ??
        (_variant == .flat
            ? (AndroidContrast.prefersBlack(background.computeLuminance()) ? black : white)
            : AndroidContrast.readableInk(tint, background));
    final edge = _variant == .outline ? AndroidContrast.readableInk(tint, backdrop, minimum: 3) : null;
    return (fill, ink, edge);
  }
}
