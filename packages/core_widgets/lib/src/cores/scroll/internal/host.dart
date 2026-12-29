part of '../scroll.dart';

/// 只供包内渲染、分页和输入管线绑定轴。公共入口不导出此扩展。
@internal
extension ScrollInternals on ScrollState {
  ScrollHostPosition get position => _main;
  ScrollHostPosition? get secondaryPosition => _cross;
  ScrollHostPosition? positionOf(Axis axis) => _positionOf(axis);
}
