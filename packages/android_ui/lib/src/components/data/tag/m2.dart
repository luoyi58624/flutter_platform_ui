part of 'index.dart';

extension on _TagBody {
  (Color?, Color, Color?) _m2Chip(StyleContext vars, Color accent, Style? local) {
    final tint = state.selectable && !state.selected ? vars.currentColor : accent;
    final backdrop = vars.currentBgColor;
    final fill =
        local?.bgColor ??
        switch (tag.variant) {
          .base => Color.alphaBlend(tint.withValues(alpha: state.selected ? .18 : .12), backdrop),
          .flat => tint,
          .outline || .text => null,
        };
    final background = fill == null ? backdrop : Color.alphaBlend(fill, backdrop);
    final ink =
        local?.color ??
        (tag.variant == .flat
            ? (AndroidContrast.prefersBlack(background.computeLuminance()) ? vars.black : vars.white)
            : AndroidContrast.readableInk(tint, background));
    final edge = tag.variant == .outline ? AndroidContrast.readableInk(tint, backdrop, minimum: 3) : null;
    return (fill, ink, edge);
  }
}
