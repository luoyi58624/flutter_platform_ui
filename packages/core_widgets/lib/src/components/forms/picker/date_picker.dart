import 'package:core_widgets/flutter_widgets.dart';

import '../../app/index.dart' show Components;
import 'picker.dart';
import 'picker_field.dart';

/// 仅包含日期的确认式字段。默认提供年月日三列；品牌可以只替换草稿面板为月历。
class DatePicker extends PickerField<DateTime> {
  DatePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.min,
    this.max,
    super.disabled,
    super.readOnly,
    super.autofocus,
    super.focusNode,
    super.placeholder,
    super.semanticLabel,
    super.confirmText,
    super.cancelText,
    super.style,
  }) : assert(min == null || max == null || !day(min).isAfter(day(max)), '日期上下界不能倒置');

  /// 包含端点的日期范围；时间分量忽略。不传时以打开日期为中心前后各 100 年。
  final DateTime? min, max;

  /// 去除时间部分，日期按日历而不是 UTC 时差比较。
  static DateTime day(DateTime value) => DateTime(value.year, value.month, value.day);

  /// 供月历和默认列共用的实际显示范围。
  ({DateTime first, DateTime last}) bounds(DateTime seed) => (
    first: min == null ? DateTime(seed.year - 100, 1) : day(min!),
    last: max == null ? DateTime(seed.year + 100, 12, 31) : day(max!),
  );

  @override
  DateTime resolve(DateTime? requested) {
    var result = day(requested ?? DateTime.now());
    if (min != null && result.isBefore(day(min!))) result = day(min!);
    if (max != null && result.isAfter(day(max!))) result = day(max!);
    return result;
  }

  @override
  Object get pickerConfiguration => (min == null ? null : day(min!), max == null ? null : day(max!));

  @override
  String format(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

  @override
  // ignore: no_logic_in_create_state
  DatePickerState createState() => Components.instance.createDatePickerState();
}

/// 日期字段只在用户确认后提交。各端复用同一份范围解析。
class DatePickerState extends PickerFieldState<DateTime> {
  @override
  DatePicker get widget => super.widget as DatePicker;

  @override
  Widget buildPanel(BuildContext context, PickerSession<DateTime> session) {
    final current = session.value;
    final (:first, :last) = widget.bounds(session.initial);
    final monthStart = current.year == first.year ? first.month : 1;
    final monthEnd = current.year == last.year ? last.month : 12;
    final dayStart = current.year == first.year && current.month == first.month ? first.day : 1;
    final dayEnd = current.year == last.year && current.month == last.month
        ? last.day
        : DateTime(current.year, current.month + 1, 0).day;
    return Picker<int>(
      value: [current.year, current.month, current.day],
      columns: [
        [for (var n = first.year; n <= last.year; n++) PickerOption(value: n)],
        [for (var n = monthStart; n <= monthEnd; n++) PickerOption(value: n)],
        [for (var n = dayStart; n <= dayEnd; n++) PickerOption(value: n)],
      ],
      onChanged: (values) {
        // 改年月时按月末钳制，避免 DateTime 将 2 月 31 日溢出到 3 月。
        final lastDay = DateTime(values[0], values[1] + 1, 0).day;
        session.select(DateTime(values[0], values[1], values[2].clamp(1, lastDay)));
      },
    );
  }
}
