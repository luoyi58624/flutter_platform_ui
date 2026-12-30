part of 'index.dart';

extension on AndroidMoreButton {
  Style _m3Panel(StyleContext vars, Style style) => style.copyWith(
    bgColor: vars.surfaceContainer,
    borderRadius: BorderRadius.circular(4),
    clipBehavior: Clip.antiAlias,
    boxShadow: AndroidShadow.button,
    fontWeight: FontWeight.w400,
  );
}
