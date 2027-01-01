part of 'index.dart';

extension on StyleContext {
  Style _m2Panel(Style? local) => .new(
    bgColor: local?.boxShadow?.isEmpty == true ? cardColor : elevatedMenuSurface ?? cardColor,
    fontWeight: .w500,
    boxShadow: AndroidShadow.menu,
  );
}
