part of 'index.dart';

extension on AndroidListTile {
  AndroidRowInk _m2Colors(StyleContext theme, Style? local, bool interactive) => AndroidRowInk(
    backdrop: theme.currentBgColor,
    fill: local?.bgColor,
    foreground: local?.color ?? theme.currentColor,
    accent: selected ? theme.primary : null,
    adjustForeground: local?.color == null,
    interactive: interactive,
  );
}
