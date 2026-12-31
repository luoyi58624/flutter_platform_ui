part of 'index.dart';

extension on StyleContext {
  Style _m2Selected() {
    final accent = primary;
    final pressed = accent.withValues(alpha: .20);
    final selected = AndroidContrast.readableInk(accent, Color.alphaBlend(pressed, currentBgColor));
    return Style(
      color: selected,
      iconColor: selected,
      fontWeight: .w500,
      bgColor: accent.withValues(alpha: .08),
    ).merge(AndroidRippleExt.feedback(accent, hoverOpacity: .12, pressOpacity: .20));
  }
}
