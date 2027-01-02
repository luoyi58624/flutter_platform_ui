part of 'index.dart';

/// 时钟和计时器共用的读屏名称、固定单位与半日标识。
///
/// 12 小时制使用 [am] 与 [pm]，24 小时制不显示半日列。
@immutable
class const IosTimePickerLabels({
  /// 时、分、秒三列的本地化名称。
  final String hour = '时',
  final String minute = '分',
  final String second = '秒',

  /// 时段、上午和下午。
  final String period = '时段',
  final String am = '上午',
  final String pm = '下午',
});

/// 确认式时间字段的滚轮直接读取基础步长和草稿，不创建另一个模型。
class IosTimePickerState extends TimePickerState with IosPickerSheet<Duration> {
  @override
  Object get pickerConfiguration => (super.pickerConfiguration, themeData.use24hFormat);

  @override
  String get displayText {
    if (value == null) return widget.placeholder ?? '选择时间';
    final theme = themeData;
    if (theme.use24hFormat != false) return super.displayText;
    final hour = (resolved ?? value!).inHours;
    final labels = theme.labels ?? const IosTimePickerLabels();
    return '${hour % 12 == 0 ? 12 : hour % 12}${super.displayText.substring(2)} ${hour < 12 ? labels.am : labels.pm}';
  }

  @override
  Widget buildPanel(BuildContext context, PickerSession<Duration> session) {
    final theme = themeData;
    final clock = _Clock(
      source: () => (picker: widget, time: session.value),
      onChanged: session.select,
      disabled: false,
      autofocus: false,
      theme: theme,
    );
    return _WheelGroup(columns: clock.columns, theme: theme);
  }
}

/// 时刻和时长只在刻度范围与列组合上有区别，同一套状态负责表单和滚轮同步。
sealed class const _DurationPicker({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 分钟步长，须整除 60。
  final int minuteInterval = 1,
  final bool disabled = false,
  final bool autofocus = false,
  final Style? style,
}) extends ModelValue<Duration> {
  TimePicker get _picker;

  @override
  State<_DurationPicker> createState() => _DurationPickerState();
}

/// 一天之内的时间，使用距零点的 Duration 表达。时制与列名称使用 [IosPickerThemeData]。
/// 未提供初值时从第一个合法刻度开始，时间范围包含两端，不能跨越零点。
class IosTimePicker({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,
  final Duration? minimumTime,
  final Duration? maximumTime,
  super.minuteInterval,

  /// 省略时只显示时分。指定步长后显示秒列，步长须整除 60。
  final int? secondInterval,
  super.disabled,
  super.autofocus,
  super.style,
}) extends _DurationPicker {
  this {
    _Clock.validate(minuteInterval, secondInterval ?? 1);
    final first = minimumTime ?? Duration.zero;
    final last = maximumTime ?? const Duration(hours: 23, minutes: 59, seconds: 59);
    if (first < Duration.zero || last >= const Duration(days: 1) || first > last || _picker.resolve(null) == null) {
      throw ArgumentError('当天时间范围内必须存在可选的刻度。');
    }
  }

  @override
  TimePicker get _picker =>
      .new(min: minimumTime, max: maximumTime, minuteStep: minuteInterval, secondStep: secondInterval);
}

/// 计时器可见的单位。
enum IosTimerPickerMode {
  /// 小时、分钟。
  hm,

  /// 分钟、秒，最大 59 分 59 秒。
  ms,

  /// 小时、分钟、秒。
  hms,
}

/// 选择一段小于 24 小时的时长，不涉及日期、时区或倒计时任务。
///
/// 隐藏的单位归零。初值超界时只修正显示，用户操作后再提交。
class IosTimerPicker({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 可见的单位。
  final IosTimerPickerMode mode = .hms,

  /// 数字旁是否显示固定的单位。
  final bool showUnits = true,
  super.minuteInterval,

  /// 秒步长，须整除 60。时分模式下不显示秒列。
  final int secondInterval = 1,
  super.disabled,
  super.autofocus,
  super.style,
}) extends _DurationPicker {
  this {
    _Clock.validate(minuteInterval, secondInterval);
  }

  @override
  TimePicker get _picker => .new(
    max: mode == .ms ? const .new(minutes: 59, seconds: 59) : null,
    minuteStep: minuteInterval,
    secondStep: mode == .hm ? null : secondInterval,
  );
}

class _DurationPickerState extends State<_DurationPicker>
    with ModelValueMixin<_DurationPicker, Duration>, FormModelValueMixin<_DurationPicker, Duration> {
  @override
  Duration get defaultValue => widget._picker.resolve(null)!;

  @override
  Widget build(BuildContext context) {
    final theme = IosPickerThemeData._of(context, widget.style);
    final picker = widget._picker;
    final clock = _Clock(
      source: () => (picker: picker, time: value),
      onChanged: setValue,
      disabled: widget.disabled,
      autofocus: widget.autofocus,
      theme: theme,
      timer: widget is IosTimerPicker ? widget as IosTimerPicker : null,
    );
    return _WheelGroup(columns: clock.columns, style: widget.style, theme: theme);
  }
}

typedef _ClockReading = ({TimePicker picker, Duration time});

/// 列范围统一交给基础 TimePicker 解析，切换半日和多列同时停稳时重新读取最新值。
class const _Clock({
  required final _ClockReading Function() source,
  required final ValueChanged<Duration> onChanged,
  required final bool disabled,
  required final bool autofocus,
  required final IosPickerThemeData theme,
  final IosTimerPicker? timer,
}) {
  IosTimePickerLabels get labels => theme.labels ?? const .new();

  /// 时长不受 12/24 小时制影响。
  bool get use24hFormat => timer != null || theme.use24hFormat != false;

  static void validate(int minutes, int seconds) {
    if (minutes <= 0 || 60 % minutes != 0) throw ArgumentError.value(minutes, 'minuteInterval');
    if (seconds <= 0 || 60 % seconds != 0) throw ArgumentError.value(seconds, 'secondInterval');
  }

  List<_Wheel> get columns {
    final current = source();
    final parts = current.picker.resolveParts(current.time)!;
    final selected = parts.selected;
    final half = selected.first ~/ 12;
    final fields = [labels.hour, labels.minute, labels.second];
    final output = <_Wheel>[];
    for (var i = timer?.mode == .ms ? 1 : 0; i < parts.columns.length; i++) {
      final values = !use24hFormat && i == 0
          ? parts.columns.first.where((hour) => hour ~/ 12 == half).toList()
          : parts.columns[i];
      output.add(
        .new(
          index: values.indexOf(selected[i]),
          count: values.length,
          disabled: disabled,
          autofocus: autofocus && output.isEmpty,
          semanticLabel: fields[i],
          unit: timer?.showUnits == true ? fields[i] : null,
          textAt: (index) {
            final number = values[index];
            if (!use24hFormat && i == 0) return (number % 12 == 0 ? 12 : number % 12).toString();
            return number.toString().padLeft(2, '0');
          },
          onSelected: (index) => _select(i, values[index]),
        ),
      );
    }
    if (!use24hFormat) {
      final periods = parts.columns.first.map((hour) => hour ~/ 12).toSet().toList();
      output.add(
        .new(
          index: periods.indexOf(half),
          count: periods.length,
          disabled: disabled,
          semanticLabel: labels.period,
          textAt: (i) => periods[i] == 0 ? labels.am : labels.pm,
          onSelected: (i) => _select(3, periods[i]),
        ),
      );
    }
    return output;
  }

  void _select(int index, int number) {
    final latest = source();
    final parts = latest.picker.resolveParts(latest.time)!;
    final values = [...parts.selected];
    if (index == 3) {
      values[0] = values[0] % 12 + number * 12;
    } else if (index == 0 && !use24hFormat) {
      values[0] = number % 12 + values[0] ~/ 12 * 12;
    } else {
      values[index] = number;
    }
    onChanged(latest.picker.resolve(TimePicker.duration(values))!);
  }
}
