part of 'index.dart';

/// 资源管理器的目录行配置。
class const WinTreeThemeData({
  super.indent,
  super.rowStyle,

  /// 当前目录窗格是否处于活动状态。
  final bool? active,

  /// 目录行的最小高度；系统字号放大时让出足够文字空间。
  final double? rowHeight,
}) extends TreeThemeData {
  @override
  WinTreeThemeData merge(TreeThemeData? other) {
    if (other == null) return this;
    final base = super.merge(other);
    final local = other is WinTreeThemeData ? other : null;
    return .new(
      indent: base.indent,
      rowStyle: base.rowStyle,
      active: local?.active ?? active,
      rowHeight: local?.rowHeight ?? rowHeight,
    );
  }
}
