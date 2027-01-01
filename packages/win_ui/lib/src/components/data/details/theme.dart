part of 'index.dart';

/// 表格预设，使用 [Tokens.table] 共享。
class const WinTableThemeData({
  super.rowStyle,
  super.currentRowStyle,
  super.headerStyle,

  /// 详细信息窗格是否处于活动状态。
  final bool? active,

  /// 在当前平台的完整皮肤上调整局部外观。
  final core.TableStyle Function(core.TableStyle)? styleBuilder,
}) extends TableThemeData {
  @override
  WinTableThemeData merge(TableThemeData? other) {
    if (other == null) return this;
    final base = super.merge(other);
    final local = other is WinTableThemeData ? other : null;
    return .new(
      rowStyle: base.rowStyle,
      currentRowStyle: base.currentRowStyle,
      headerStyle: base.headerStyle,
      active: local?.active ?? active,
      styleBuilder: local?.styleBuilder ?? styleBuilder,
    );
  }
}
