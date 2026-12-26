import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';

import 'picker.dart';
import 'picker_field.dart';

/// 合法时间列的不可变快照，各列已按上游选择和上下界过滤。
@immutable
class TimePickerResolution {
  TimePickerResolution({required List<List<int>> columns, required List<int> selected})
    : columns = List.unmodifiable(columns.map((c) => List<int>.unmodifiable(c))),
      selected = List.unmodifiable(selected);

  /// 小时/分钟，以及可选的秒。
  final List<List<int>> columns;
  final List<int> selected;

  /// 组合后的当天时间，不含日期。
  Duration get duration => TimePicker.duration(selected);
}

/// 当天时间的确认式字段。默认提供小时/分钟列，品牌可替换为表盘。
/// 步长按各单位的零点对齐；选择距离请求时间最近的合法刻度，同距取较早者。
class TimePicker extends PickerField<Duration> {
  TimePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    this.min,
    this.max,
    this.hourStep = 1,
    this.minuteStep = 1,
    this.secondStep = 1,
    this.showSeconds = false,
    super.disabled,
    super.readOnly,
    super.autofocus,
    super.focusNode,
    super.placeholder,
    super.semanticLabel,
    super.confirmText,
    super.cancelText,
    super.style,
  }) : assert(min == null || min >= Duration.zero && min < Duration(days: 1)),
       assert(max == null || max >= Duration.zero && max < Duration(days: 1)),
       assert(min == null || max == null || min <= max) {
    // 这些步长直接用作循环增量与除数，发布模式也不能接受零或负数。
    RangeError.checkValueInInterval(hourStep, 1, 24, 'hourStep');
    RangeError.checkValueInInterval(minuteStep, 1, 60, 'minuteStep');
    RangeError.checkValueInInterval(secondStep, 1, 60, 'secondStep');
  }

  /// 含端点的当天时间范围。没有合法步长刻度时 resolve 返回 null，不能打开。
  final Duration? min, max;

  /// 小时/分钟/秒分别从 0 按此间隔取刻度。
  final int hourStep, minuteStep, secondStep;
  final bool showSeconds;

  int get _lower => ((min?.inMicroseconds ?? 0) + Duration.microsecondsPerSecond - 1) ~/ Duration.microsecondsPerSecond;
  int get _upper => (max?.inMicroseconds ?? (Duration.microsecondsPerDay - 1)) ~/ Duration.microsecondsPerSecond;

  /// 直接计算某小时/分钟下可用秒刻度的首尾，不枚举全天 86400 个候选。
  ({int first, int last})? _seconds(int hour, int minute) {
    final prefix = hour * 3600 + minute * 60;
    final lower = math.max(0, _lower - prefix);
    final upper = math.min(59, _upper - prefix);
    if (!showSeconds) return lower <= 0 && upper >= 0 ? (first: 0, last: 0) : null;
    final first = (lower + secondStep - 1) ~/ secondStep * secondStep;
    return first <= upper ? (first: first, last: upper ~/ secondStep * secondStep) : null;
  }

  List<int> _minutes(int hour) => [
    for (var n = 0; n < 60; n += minuteStep)
      if (_seconds(hour, n) != null) n,
  ];

  /// 返回当前前缀下每列的合法值与选中值；空范围不制造无效的默认时间。
  TimePickerResolution? resolveParts(Duration? requested) {
    final minuteColumns = <int, List<int>>{};
    for (var hour = 0; hour < 24; hour += hourStep) {
      final minutes = _minutes(hour);
      if (minutes.isNotEmpty) minuteColumns[hour] = minutes;
    }
    if (minuteColumns.isEmpty) return null;
    // 候选为整秒，但不能先截掉请求的亚秒部分，否则刚越过中点的请求会被舍向较早一侧。
    const unit = Duration.microsecondsPerSecond;
    final micros = (requested?.inMicroseconds ?? _lower * unit).clamp(_lower * unit, _upper * unit);
    final step = secondStep * unit;
    var best = 0;
    var distance = Duration.microsecondsPerDay;
    // 对每个合法的时分前缀，先算出最近的秒刻度；严格越过中点才进到下一格。
    for (final entry in minuteColumns.entries) {
      for (final minute in entry.value) {
        final range = _seconds(entry.key, minute)!;
        final prefix = entry.key * 3600 + minute * 60;
        final offset = micros - prefix * unit;
        final nearest = (offset + step ~/ 2 - 1) ~/ step * secondStep;
        final candidate = prefix + nearest.clamp(range.first, range.last);
        final gap = (candidate * unit - micros).abs();
        if (gap < distance) {
          best = candidate;
          distance = gap;
        }
      }
    }
    final hour = best ~/ 3600;
    final minute = best ~/ 60 % 60;
    final second = best % 60;
    final range = _seconds(hour, minute)!;
    final candidates = [for (var n = range.first; n <= range.last; n += secondStep) n];
    return TimePickerResolution(
      columns: [minuteColumns.keys.toList(), minuteColumns[hour]!, if (showSeconds) candidates],
      selected: [hour, minute, if (showSeconds) second],
    );
  }

  /// 组合二列/三列数据，缺少的分钟或秒按 0 处理。
  static Duration duration(List<int> parts) => Duration(
    hours: parts.firstOrNull ?? 0,
    minutes: parts.length > 1 ? parts[1] : 0,
    seconds: parts.length > 2 ? parts[2] : 0,
  );

  @override
  Duration? resolve(Duration? requested) => resolveParts(requested)?.duration;

  @override
  Object get pickerConfiguration => (min, max, hourStep, minuteStep, secondStep, showSeconds);

  @override
  String format(Duration value) => [
    value.inHours,
    value.inMinutes % 60,
    if (showSeconds) value.inSeconds % 60,
  ].map((part) => part.toString().padLeft(2, '0')).join(':');

  @override
  Widget buildPanel(BuildContext context, PickerSession<Duration> session) {
    final resolution = resolveParts(session.value)!;
    return Picker<int>(
      value: resolution.selected,
      columns: resolution.columns
          .map((c) => c.map((n) => PickerOption(value: n, label: n.toString().padLeft(2, '0'))).toList())
          .toList(),
      onChanged: (parts) => session.select(duration(parts)),
    );
  }

  @override
  TimePickerState createState() => TimePickerState();
}

/// 时间字段的值、表单与确认式会话入口。
class TimePickerState extends PickerFieldState<Duration> {}
