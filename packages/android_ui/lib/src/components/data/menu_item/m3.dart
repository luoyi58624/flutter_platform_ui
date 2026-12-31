part of 'index.dart';

extension on StyleContext {
  AndroidRowInk _m3Command(Color surface, Color ink, Color? fill, bool selected) =>
      AndroidRowInk.m3(this, backdrop: surface, foreground: ink, fill: fill, selected: selected, menu: true);
}
