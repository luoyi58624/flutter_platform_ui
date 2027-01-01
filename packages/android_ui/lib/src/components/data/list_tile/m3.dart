part of 'index.dart';

extension on AndroidListTileState {
  AndroidRowInk _m3Colors(StyleContext theme, Style? local, bool interactive) => AndroidRowInk.m3(
    theme,
    backdrop: theme.currentBgColor,
    foreground: local?.color ?? theme.currentColor,
    fill: local?.bgColor,
    selected: widget.selected,
    interactive: interactive,
  );
}
