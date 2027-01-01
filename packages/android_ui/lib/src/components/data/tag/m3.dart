part of 'index.dart';

extension on AndroidTagState {
  /// 默认 chip 的勾选态使用次级容器色，带语义类型时保留开发者选择的色相。
  (Color?, Color, Color?) _m3Chip(StyleContext vars, Color accent, Style? local) {
    final neutral = _type == .info;
    final filled = _variant == .flat;
    final fill =
        local?.bgColor ??
        switch (_variant) {
          .flat => neutral ? vars.secondaryContainer : accent,
          .base when selected =>
            neutral ? vars.secondaryContainer : Color.alphaBlend(accent.withValues(alpha: .16), vars.currentBgColor),
          _ => null,
        };
    final base = fill == null ? vars.currentBgColor : Color.alphaBlend(fill, vars.currentBgColor);
    final label = fill == vars.secondaryContainer
        ? vars.onSecondaryContainer
        : filled
        ? vars.onFill(base)
        : neutral
        ? vars.iconColor
        : accent;
    final edge = _variant == .outline || (_variant == .base && !selected);
    return (fill, local?.color ?? AndroidContrast.readableInk(label, base), edge ? vars.outline : null);
  }
}
