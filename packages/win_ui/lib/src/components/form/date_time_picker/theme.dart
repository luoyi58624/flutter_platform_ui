part of 'index.dart';

/// Windows 月历字段的本地配置，不影响外部日期的上下界。
class const WinPickerThemeData({
  super.labelStyle,
  super.itemStyle,

  /// 标记今天并提供空日期字段的初始值，默认使用本地时钟。
  final DateTime? today,

  /// 月历每周的首日，使用 DateTime.monday 到 DateTime.sunday。
  final int? firstWeekday,
}) extends PickerThemeData {
  this : assert(firstWeekday == null || firstWeekday >= 1 && firstWeekday <= 7);

  @override
  WinPickerThemeData merge(PickerThemeData? other) {
    if (other == null) return this;
    final base = super.merge(other);
    final local = other is WinPickerThemeData ? other : null;
    return .new(
      labelStyle: base.labelStyle,
      itemStyle: base.itemStyle,
      today: local?.today ?? today,
      firstWeekday: local?.firstWeekday ?? firstWeekday,
    );
  }
}
