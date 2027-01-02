import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';

import '../../app/index.dart' show Components;
import 'picker.dart';
import 'picker_field.dart';

/// 合法时间列的不可变快照，各列已按上游选择和上下界过滤。
typedef TimePickerResolution = ({List<List<int>> columns, List<int> selected, Duration duration});

/// 当天时间的确认式字段。默认提供小时/分钟列，品牌可替换为表盘。
/// 步长按各单位的零点对齐；选择距离请求时间最近的合法刻度，同距取较早者。
class TimePicker({
  super.key,
  super.value,
  super.modelValue,
  super.onChanged,

  /// 含端点的当天时间范围。没有合法步长刻度时 resolve 返回 null，不能打开。
  final Duration? min,
  final Duration? max,

  /// 小时和分钟分别从 0 按此间隔取刻度。
  final int hourStep = 1,
  final int minuteStep = 1,

  /// 省略时只显示时分。指定 1–60 显示秒列，从 0 开始按步长取值。
  final int? secondStep,
  super.disabled,
  super.readOnly,
  super.autofocus,
  super.focusNode,
  super.placeholder,
  super.semanticLabel,
  super.confirmText,
  super.cancelText,
  super.style,
}) extends PickerField<Duration> {
  this
    : assert(min == null || min >= Duration.zero && min < Duration(days: 1)),
      assert(max == null || max >= Duration.zero && max < Duration(days: 1)),
      assert(min == null || max == null || min <= max) {
    // 这些步长直接用作循环增量与除数，发布模式也不能接受零或负数。
    RangeError.checkValueInInterval(hourStep, 1, 24, 'hourStep');
    RangeError.checkValueInInterval(minuteStep, 1, 60, 'minuteStep');
    RangeError.checkValueInInterval(_secondStride, 1, 60, 'secondStep');
  }

  // 每个合法的小时包含相同数量的分钟刻度，每个合法的分钟包含相同数量的秒刻度。
  // 因此全天的候选按「时 → 分 → 秒」连续编号，min/max 只截去编号区间的两端。
  // 无秒列时每分钟只取整分；显式传 60 同样只有一个刻度，但仍显示 00 秒。
  int get _secondStride => secondStep ?? 60;
  int get _perMinute => 59 ~/ _secondStride + 1;
  int get _perHour => (59 ~/ minuteStep + 1) * _perMinute;
  int get _count => (23 ~/ hourStep + 1) * _perHour;
  late final int _first = min == null ? 0 : _lowerBound(min!.inMicroseconds);
  late final int _last = max == null ? _count - 1 : _lowerBound(max!.inMicroseconds + 1) - 1;

  int _micros(int index) {
    final hour = index ~/ _perHour * hourStep;
    final minute = index % _perHour ~/ _perMinute * minuteStep;
    final second = index % _perMinute * _secondStride;
    return (hour * 3600 + minute * 60 + second) * Duration.microsecondsPerSecond;
  }

  /// 统计严格早于目标的刻度。减一微秒后按时、分、秒取商；落在跳过的小时或分钟内时，
  /// 整块都已在目标之前。无需枚举、二分，也不要求步长整除 24 或 60。
  int _lowerBound(int micros) {
    if (micros <= 0) return 0;
    if (micros >= Duration.microsecondsPerDay) return _count;
    final seconds = (micros - 1) ~/ Duration.microsecondsPerSecond;
    final hour = seconds ~/ 3600;
    final hourStart = hour ~/ hourStep * _perHour;
    if (hour % hourStep != 0) return hourStart + _perHour;
    final minute = seconds ~/ 60 % 60;
    final minuteStart = hourStart + minute ~/ minuteStep * _perMinute;
    if (minute % minuteStep != 0) return minuteStart + _perMinute;
    return minuteStart + seconds % 60 ~/ _secondStride + 1;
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
    List<int> column(int length, int stride, int step) {
      final start = index - index % length;
      final first = (math.max(_first, start) - start) ~/ stride;
      final last = (math.min(_last, start + length - 1) - start) ~/ stride;
      return .unmodifiable([for (var i = first; i <= last; i++) i * step]);
    }

    final time = Duration(microseconds: _micros(index));
    return (
      duration: time,
      columns: .unmodifiable([
        column(_count, _perHour, hourStep),
        column(_perHour, _perMinute, minuteStep),
        if (secondStep case final step?) column(_perMinute, 1, step),
      ]),
      selected: .unmodifiable([time.inHours, time.inMinutes % 60, if (secondStep != null) time.inSeconds % 60]),
    );
  }

  /// 组合二列/三列数据，缺少的分钟或秒按 0 处理。
  static Duration duration(List<int> parts) => .new(
    hours: parts.firstOrNull ?? 0,
    minutes: parts.length > 1 ? parts[1] : 0,
    seconds: parts.length > 2 ? parts[2] : 0,
  );

  @override
  Duration? resolve(Duration? requested) {
    // 字段显示、禁用判断和拖动只需要时间，不构建任何选项列表。
    final index = _nearest(requested);
    return index == null ? null : .new(microseconds: _micros(index));
  }

  @override
  Object get pickerConfiguration => (min, max, hourStep, minuteStep, secondStep);

  @override
  String format(Duration value) => [
    value.inHours,
    value.inMinutes % 60,
    if (secondStep != null) value.inSeconds % 60,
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
      columns: [
        for (final c in resolution.columns) [for (final n in c) .new(value: n, label: n.toString().padLeft(2, '0'))],
      ],
      onChanged: (parts) => session.select(TimePicker.duration(parts)),
    );
  }
}
