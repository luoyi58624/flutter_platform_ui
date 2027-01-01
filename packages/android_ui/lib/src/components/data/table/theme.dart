part of 'index.dart';

/// 表格预设，使用 [Tokens.table] 共享。
class const AndroidTableThemeData({
  super.rowStyle,
  super.currentRowStyle,
  super.headerStyle,

  /// 在当前平台的完整皮肤上调整局部外观。
  final TableStyle Function(TableStyle)? styleBuilder,
}) extends TableThemeData {
  @override
  AndroidTableThemeData merge(TableThemeData? other) {
    if (other == null) return this;
    final base = super.merge(other);
    final local = other is AndroidTableThemeData ? other : null;
    return .new(
      rowStyle: base.rowStyle,
      currentRowStyle: base.currentRowStyle,
      headerStyle: base.headerStyle,
      styleBuilder: local?.styleBuilder ?? styleBuilder,
    );
  }
}
