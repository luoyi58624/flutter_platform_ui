part of 'index.dart';

/// iOS 滚轮及确认面板的本地外观，值、范围和步长仍由字段负责。
class const IosPickerThemeData({
  super.labelStyle,
  super.itemStyle,

  /// 多列滚轮共用的选中带；不绘制时传空组件。
  final Widget? selectionOverlay,

  /// 日期字段打开内嵌月历而非滚轮。
  final bool? calendar,

  /// 月历每周的首日，0 表示星期日。
  final int? weekStart,

  /// 使用 24 小时制，关闭时增加半日列。
  final bool? use24hFormat,

  /// 时钟的列标题与半日文案。
  final IosTimePickerLabels? labels,

  /// 自定义日期字段的文字。
  final String Function(DateTime value)? formatDate,
}) extends PickerThemeData {
  this : assert(weekStart == null || weekStart >= 0 && weekStart <= 6);

  @override
  IosPickerThemeData merge(PickerThemeData? other) {
    if (other == null) return this;
    final base = super.merge(other);
    final local = other is IosPickerThemeData ? other : null;
    return .new(
      labelStyle: base.labelStyle,
      itemStyle: base.itemStyle,
      selectionOverlay: local?.selectionOverlay ?? selectionOverlay,
      calendar: local?.calendar ?? calendar,
      weekStart: local?.weekStart ?? weekStart,
      use24hFormat: local?.use24hFormat ?? use24hFormat,
      labels: local?.labels ?? labels,
      formatDate: local?.formatDate ?? formatDate,
    );
  }
}
