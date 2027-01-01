part of 'index.dart';

extension on AndroidMenuBarState {
  AndroidRowInk _m2BarItem(StyleContext vars, Color surface, Color? fill, Color ink, bool expanded, bool adjust) =>
      AndroidRowInk(
        backdrop: surface,
        fill: fill,
        foreground: ink,
        menu: true,
        adjustForeground: adjust,
        accent: expanded ? vars.primary : null,
      );
}
