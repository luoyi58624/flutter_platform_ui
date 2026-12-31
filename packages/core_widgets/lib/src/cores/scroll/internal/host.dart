part of '../scroll.dart';

/// 观察下一层滚动宿主。不跨内嵌滚动区，不转发系统的滚动通知。
class ScrollObserver extends InheritedWidget {
  const ScrollObserver({super.key, this.onDimensions, this.onScroll, required super.child});

  /// 布局完成后读取实际尺寸。双轴视口各报告一次。
  final void Function(ScrollState state, Axis axis)? onDimensions;

  /// 用户或程序实际改变偏移时调用，不在布局期间发送。
  final void Function(ScrollState state, Axis axis)? onScroll;

  @override
  bool updateShouldNotify(ScrollObserver oldWidget) =>
      onScroll != oldWidget.onScroll || onDimensions != oldWidget.onDimensions;
}

/// 只供包内渲染、分页和输入管线绑定轴。公共入口不导出此扩展。
@internal
extension ScrollInternals on ScrollState {
  ScrollHostPosition get position => _main;
  ScrollHostPosition? get secondaryPosition => _cross;
  ScrollHostPosition? positionOf(Axis axis) => _positionOf(axis);
}
