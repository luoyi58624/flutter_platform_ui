import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';

import '../../app/index.dart' show Components;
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

  // 每个合法的小时包含相同数量的分钟刻度，每个合法的分钟包含相同数量的秒刻度。
  // 因此全天的候选按「时 → 分 → 秒」连续编号，min/max 只截去编号区间的两端。
  int get _perMinute => showSeconds ? 59 ~/ secondStep + 1 : 1;
  int get _perHour => (59 ~/ minuteStep + 1) * _perMinute;
  int get _count => (23 ~/ hourStep + 1) * _perHour;
  late final int _first = min == null ? 0 : _lowerBound(min!.inMicroseconds);
  late final int _last = max == null ? _count - 1 : _lowerBound(max!.inMicroseconds + 1) - 1;

  int _micros(int index) {
    final hour = index ~/ _perHour * hourStep;
    final minute = index % _perHour ~/ _perMinute * minuteStep;
    final second = index % _perMinute * secondStep;
    return (hour * 3600 + minute * 60 + second) * Duration.microsecondsPerSecond;
  }

  /// 第一个不早于目标时间的全天刻度。最多查 17 次，步长不整除 60 时也能正确跨分钟。
  int _lowerBound(int micros) {
    var low = 0;
    var high = _count;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_micros(middle) < micros) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  int? _nearest(Duration? requested) {
    if (_first > _last) return null;
    if (requested == null) return _first;
    final micros = requested.inMicroseconds;
    final after = _lowerBound(micros);
    if (after <= _first) return _first;
    if (after > _last) return _last;
    return micros - _micros(after - 1) <= _micros(after) - micros ? after - 1 : after;
  }

  /// 返回当前前缀下每列的合法值与选中值；空范围不制造无效的默认时间。
  TimePickerResolution? resolveParts(Duration? requested) {
    final index = _nearest(requested);
    if (index == null) return null;

    // 只枚举实际可选的时、分、秒列，不为其他 23 个小时重复建立分钟列表。
    List<int> column(int start, int length, int stride, int step) {
      final first = (math.max(_first, start) - start) ~/ stride;
      final last = (math.min(_last, start + length - 1) - start) ~/ stride;
      return [for (var i = first; i <= last; i++) i * step];
    }

    final time = Duration(microseconds: _micros(index));
    return TimePickerResolution(
      columns: [
        column(0, _count, _perHour, hourStep),
        column(index - index % _perHour, _perHour, _perMinute, minuteStep),
        if (showSeconds) column(index - index % _perMinute, _perMinute, 1, secondStep),
      ],
      selected: [time.inHours, time.inMinutes % 60, if (showSeconds) time.inSeconds % 60],
    );
  }

  /// 组合二列/三列数据，缺少的分钟或秒按 0 处理。
  static Duration duration(List<int> parts) => Duration(
    hours: parts.firstOrNull ?? 0,
    minutes: parts.length > 1 ? parts[1] : 0,
    seconds: parts.length > 2 ? parts[2] : 0,
  );

  @override
  Duration? resolve(Duration? requested) {
    // 字段显示、禁用判断和拖动只需要时间，不构建任何选项列表。
    final index = _nearest(requested);
    return index == null ? null : Duration(microseconds: _micros(index));
  }

  @override
  Object get pickerConfiguration => (min, max, hourStep, minuteStep, secondStep, showSeconds);

  @override
  String format(Duration value) => [
    value.inHours,
    value.inMinutes % 60,
    if (showSeconds) value.inSeconds % 60,
  ].map((part) => part.toString().padLeft(2, '0')).join(':');

  @override
  // ignore: no_logic_in_create_state
  TimePickerState createState() => Components.instance.createTimePickerState();
}

/// 时间字段只在用户确认后提交。各端复用同一份范围解析。
class TimePickerState extends PickerFieldState<Duration> {
  @override
  TimePicker get widget => super.widget as TimePicker;

  @override
  Widget buildPanel(BuildContext context, PickerSession<Duration> session) {
    final resolution = widget.resolveParts(session.value)!;
    return Picker<int>(
      value: resolution.selected,
      columns: resolution.columns
          .map((c) => c.map((n) => PickerOption(value: n, label: n.toString().padLeft(2, '0'))).toList())
          .toList(),
      onChanged: (parts) => session.select(TimePicker.duration(parts)),
    );
  }
}
