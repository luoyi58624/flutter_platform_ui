part of 'index.dart';

extension on AndroidListTileState {
  AndroidRowInk _m2Colors(StyleContext theme, Style? local, bool interactive) => AndroidRowInk(
    backdrop: theme.currentBgColor,
    fill: local?.bgColor,
    foreground: local?.color ?? theme.currentColor,
    accent: widget.selected ? theme.primary : null,
    adjustForeground: local?.color == null,
    interactive: interactive,
  );
}
