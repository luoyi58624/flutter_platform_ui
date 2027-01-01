part of 'index.dart';

/// 时钟和计时器共用的读屏名称、固定单位与半日标识。
@immutable
class IosTimePickerLabels {
  /// 12 小时制使用 [am] 与 [pm]，24 小时制不显示半日列。
  const IosTimePickerLabels({
    this.hour = '时',
    this.minute = '分',
    this.second = '秒',
    this.period = '时段',
    this.am = '上午',
    this.pm = '下午',
  });

  /// 时、分、秒三列的本地化名称。
  final String hour, minute, second;

  /// 时段、上午和下午。
  final String period, am, pm;
}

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
      use24hFormat: theme.use24hFormat ?? true,
      labels: theme.labels ?? const .new(),
    );
    return _WheelGroup(columns: clock.columns, itemExtent: 36, visibleItemCount: 5, itemStyle: theme.itemStyle);
  }
}

/// 一天之内的时间，使用距零点的 Duration 表达。支持时段、秒列和有效范围。
class IosTimePicker extends ModelValue<Duration> {
  /// 未提供初值时从第一个合法刻度开始，分钟与秒间隔需整除 60。
  IosTimePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.minimumTime,
    this.maximumTime,
    this.use24hFormat = true,
    this.showSeconds = false,
    this.minuteInterval = 1,
    this.secondInterval = 1,
    this.disabled = false,
    this.autofocus = false,
    this.itemExtent = 36,
    this.visibleItemCount = 5,
    this.labels = const .new(),
    this.style,
  }) : assert(itemExtent > 0 && itemExtent < double.infinity),
       assert(visibleItemCount > 0 && visibleItemCount.isOdd) {
    _Clock.validate(minuteInterval, secondInterval);
    const day = Duration(days: 1);
    final first = minimumTime ?? Duration.zero;
    final last = maximumTime ?? const Duration(hours: 23, minutes: 59, seconds: 59);
    if (first < Duration.zero || last >= day || first > last || _picker.resolve(null) == null) {
      throw ArgumentError('当天时间范围内必须存在可选的刻度。');
    }
  }

  /// 包含两端的可选时间，不能跨越零点。
  final Duration? minimumTime, maximumTime;

  /// 使用 24 小时制，或增加秒列。
  final bool use24hFormat, showSeconds;

  /// 从零开始的分钟和秒步长。
  final int minuteInterval, secondInterval;

  /// 禁止修改，或首次挂载时聚焦首列。
  final bool disabled, autofocus;

  /// 每行最小高度与可见的奇数行数。
  final double itemExtent;
  final int visibleItemCount;

  /// 本地化列名称与整体样式。
  final IosTimePickerLabels labels;
  final Style? style;

  TimePicker get _picker => .new(
    min: minimumTime,
    max: maximumTime,
    minuteStep: minuteInterval,
    secondStep: secondInterval,
    showSeconds: showSeconds,
  );

  @override
  State<IosTimePicker> createState() => _TimePickerState();
}

class _TimePickerState extends State<IosTimePicker>
    with ModelValueMixin<IosTimePicker, Duration>, FormModelValueMixin<IosTimePicker, Duration> {
  @override
  Duration get defaultValue => widget._picker.resolve(null)!;

  @override
  Widget build(BuildContext context) {
    final clock = _Clock(
      source: () => (picker: widget._picker, time: value),
      onChanged: setValue,
      disabled: widget.disabled,
      autofocus: widget.autofocus,
      use24hFormat: widget.use24hFormat,
      labels: widget.labels,
    );
    return _WheelGroup(
      columns: clock.columns,
      itemExtent: widget.itemExtent,
      visibleItemCount: widget.visibleItemCount,
      style: widget.style,
    );
  }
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
class IosTimerPicker extends ModelValue<Duration> {
  /// 隐藏的单位归零。初值超界时只修正显示，用户操作后再提交。
  IosTimerPicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.mode = .hms,
    this.minuteInterval = 1,
    this.secondInterval = 1,
    this.disabled = false,
    this.autofocus = false,
    this.showUnits = true,
    this.labels = const .new(),
    this.itemExtent = 36,
    this.visibleItemCount = 5,
    this.style,
  }) : assert(itemExtent > 0 && itemExtent < double.infinity),
       assert(visibleItemCount > 0 && visibleItemCount.isOdd) {
    _Clock.validate(minuteInterval, secondInterval);
  }

  /// 可见的单位。
  final IosTimerPickerMode mode;

  /// 分钟与秒步长，须整除 60。
  final int minuteInterval, secondInterval;

  /// 禁用、自动聚焦与是否在滚轮旁显示固定单位。
  final bool disabled, autofocus, showUnits;

  /// 单位名称、行高、可见行数和样式。
  final IosTimePickerLabels labels;
  final double itemExtent;
  final int visibleItemCount;
  final Style? style;

  @override
  State<IosTimerPicker> createState() => _TimerPickerState();
}

class _TimerPickerState extends State<IosTimerPicker>
    with ModelValueMixin<IosTimerPicker, Duration>, FormModelValueMixin<IosTimerPicker, Duration> {
  @override
  Duration get defaultValue => .zero;

  @override
  Widget build(BuildContext context) {
    final hideHours = widget.mode == .ms;
    final picker = TimePicker(
      max: hideHours ? const .new(minutes: 59, seconds: 59) : null,
      minuteStep: widget.minuteInterval,
      secondStep: widget.secondInterval,
      showSeconds: widget.mode != .hm,
    );
    final clock = _Clock(
      source: () => (picker: picker, time: value),
      onChanged: setValue,
      disabled: widget.disabled,
      autofocus: widget.autofocus,
      labels: widget.labels,
      hideHours: hideHours,
      units: widget.showUnits,
    );
    return _WheelGroup(
      columns: clock.columns,
      itemExtent: widget.itemExtent,
      visibleItemCount: widget.visibleItemCount,
      style: widget.style,
    );
  }
}

typedef _ClockReading = ({TimePicker picker, Duration time});

/// 列范围统一交给基础 TimePicker 解析，切换半日和多列同时停稳时重新读取最新值。
class _Clock {
  const _Clock({
    required this.source,
    required this.onChanged,
    required this.disabled,
    required this.autofocus,
    required this.labels,
    this.hideHours = false,
    this.units = false,
    this.use24hFormat = true,
  });

  final _ClockReading Function() source;
  final ValueChanged<Duration> onChanged;
  final bool disabled, autofocus, hideHours, units, use24hFormat;
  final IosTimePickerLabels labels;

  static void validate(int minutes, int seconds) {
    if (minutes <= 0 || 60 % minutes != 0) throw ArgumentError.value(minutes, 'minuteInterval');
    if (seconds <= 0 || 60 % seconds != 0) throw ArgumentError.value(seconds, 'secondInterval');
  }

  List<_Wheel> get columns {
    final current = source();
    final parts = current.picker.resolveParts(current.time)!;
    final selected = parts.selected;
    final periods = parts.columns.first.map((hour) => hour ~/ 12).toSet().toList();
    final half = selected.first ~/ 12;
    final fields = [labels.hour, labels.minute, labels.second];
    final output = <_Wheel>[];
    for (var i = hideHours ? 1 : 0; i < parts.columns.length; i++) {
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
          unit: units ? fields[i] : null,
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
