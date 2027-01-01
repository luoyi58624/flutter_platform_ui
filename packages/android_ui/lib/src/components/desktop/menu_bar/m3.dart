part of 'index.dart';

extension on AndroidMenuBarState {
  AndroidRowInk _m3BarItem(StyleContext vars, Color surface, Color? fill, Color ink, bool expanded) =>
      .m3(vars, backdrop: surface, fill: fill, foreground: ink, menu: true, selected: expanded);
}
