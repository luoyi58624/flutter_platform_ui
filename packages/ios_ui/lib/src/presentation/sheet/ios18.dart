part of 'index.dart';

extension<T> on CupertinoSheetRoute<T> {
  /// 经典面板贴住底部，只在顶部裁出圆角。
  _SheetFrame _ios18(Color color, double radius) => (
    gap: 0,
    surface: .new(
      bgColor: color,
      clipBehavior: .antiAlias,
      borderRadius: .vertical(top: .circular(radius)),
    ),
  );
}
