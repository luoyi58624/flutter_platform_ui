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

  /// 星期名称固定从周日开始排列，按 [weekStart] 旋转。
  final List<String>? weekdayLabels,

  /// 翻月的读屏标签和月份标题。
  final String? previousLabel,
  final String? nextLabel,
  final String Function(DateTime month)? monthLabelBuilder,

  /// 使用 24 小时制，关闭时增加半日列。
  final bool? use24hFormat,

  /// 时钟的列标题与半日文案。
  final IosTimePickerLabels? labels,

  /// 自定义日期字段和日期时间滚轮中日期列的文字。
  final String Function(DateTime value)? formatDate,
}) extends PickerThemeData {
  this
    : assert(weekStart == null || weekStart >= 0 && weekStart <= 6),
      assert(weekdayLabels == null || weekdayLabels.length == 7);

  /// 在当前滚轮构建时读取，以便局部覆盖和祖先变更同时生效。
  static IosPickerThemeData _of(BuildContext context, Style? style) => const IosPickerThemeData()
      .merge(StyleContext(context).getVar<PickerThemeData>(Tokens.picker))
      .merge(style?.vars?[Tokens.picker] as PickerThemeData?);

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
      weekdayLabels: local?.weekdayLabels ?? weekdayLabels,
      previousLabel: local?.previousLabel ?? previousLabel,
      nextLabel: local?.nextLabel ?? nextLabel,
      monthLabelBuilder: local?.monthLabelBuilder ?? monthLabelBuilder,
      use24hFormat: local?.use24hFormat ?? use24hFormat,
      labels: local?.labels ?? labels,
      formatDate: local?.formatDate ?? formatDate,
    );
  }
}
