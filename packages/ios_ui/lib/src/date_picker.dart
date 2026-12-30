part of 'picker.dart';

/// 日期滚轮的布局和提交粒度。
enum CupertinoDatePickerMode {
  /// 年、月、日，提交本地零点。
  date,

  /// 在当前日期调整时间。
  time,

  /// 连续日期列与当天时间列。
  dateAndTime,

  /// 只选年月，提交该月第一个可用日期。
  monthYear,
}

/// 内嵌日期与时间选择器。默认保持原有的年月日布局，不受设备时区转换影响。
class CupertinoDatePicker extends ModelValue<DateTime> {
  /// 不传初值时显示今天。外部值超出范围时仅调整显示，不在构建阶段回写。
  CupertinoDatePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    DateTime? minimumDate,
    DateTime? maximumDate,
    this.mode = .date,
    this.minuteInterval = 1,
    this.use24hFormat = true,
    this.timeLabels = const .new(),
    this.dateLabelBuilder,
    this.disabled = false,
    this.autofocus = false,
    this.itemExtent = 36,
    this.visibleItemCount = 5,
    this.labels = const (year: '年', month: '月', day: '日'),
    this.style,
  }) : assert(itemExtent > 0 && itemExtent < double.infinity),
       assert(visibleItemCount > 0 && visibleItemCount.isOdd),
       minimumDate = _bound(minimumDate ?? DateTime(1), mode, minuteInterval, true),
       maximumDate = _bound(maximumDate ?? DateTime(9999, 12, 31, 23, 59), mode, minuteInterval, false) {
    if (this.minimumDate.isAfter(this.maximumDate)) throw ArgumentError('日期范围内没有合法刻度。');
  }

  /// 只在时间模式下按步长向区间内部对齐，避免显示一个实际上不能提交的时刻。
  static DateTime _bound(DateTime date, CupertinoDatePickerMode mode, int interval, bool lower) {
    _Clock.validate(interval, 1);
    if (mode == .date || mode == .monthYear) return DatePicker.day(date);
    final minute = date.minute ~/ interval * interval;
    final aligned = DateTime(date.year, date.month, date.day, date.hour, minute);
    if (!lower || (minute == date.minute && date.second == 0 && date.millisecond == 0 && date.microsecond == 0)) {
      return aligned;
    }
    return .new(date.year, date.month, date.day, date.hour, minute + interval);
  }

  /// 包含两端的实际可选范围，默认从 0001-01-01 到 9999-12-31。
  final DateTime minimumDate, maximumDate;

  /// 选择日期、时间、日期时间或年月。
  final CupertinoDatePickerMode mode;

  /// 分钟步长，须整除 60。
  final int minuteInterval;

  /// 是否使用 24 小时制。
  final bool use24hFormat;

  /// 时间列的本地化名称。
  final CupertinoTimePickerLabels timeLabels;

  /// 日期时间模式下的日期显示文本，默认按 MM-DD 展示。
  final String Function(DateTime date)? dateLabelBuilder;

  /// 禁用各列的滚动和选择。
  final bool disabled;

  /// 初次挂载时聚焦首列。
  final bool autofocus;

  /// 每行最小高度。
  final double itemExtent;

  /// 可见行数，使用正奇数使选中行居中。
  final int visibleItemCount;

  /// 三列分别使用的本地化读屏名称。
  final ({String year, String month, String day}) labels;

  /// 整体外观，三列共享一条选中带。
  final Style? style;

  @override
  State<CupertinoDatePicker> createState() => _DatePickerState();
}

class _DatePickerState extends State<CupertinoDatePicker>
    with ModelValueMixin<CupertinoDatePicker, DateTime>, FormModelValueMixin<CupertinoDatePicker, DateTime> {
  @override
  DateTime get defaultValue => .now();

  @override
  Widget build(BuildContext context) {
    final first = widget.minimumDate;
    final last = widget.maximumDate;
    if (widget.mode == .time || widget.mode == .dateAndTime) return _buildClock(first, last);
    final calendar = DatePicker(min: first, max: last);
    final date = calendar.resolve(value);
    final monthStart = date.year == first.year ? first.month : 1;
    final monthEnd = date.year == last.year ? last.month : 12;
    final dayStart = date.year == first.year && date.month == first.month ? first.day : 1;
    final dayEnd = date.year == last.year && date.month == last.month
        ? last.day
        : DateTime(date.year, date.month + 1, 0).day;

    // 先处理目标月份的月末，再处理包含端点的业务范围，避免 2 月 31 日溢出到 3 月。
    void select({int? year, int? month, int? day}) {
      // 两列可能在同一帧停稳，后一列必须基于最新的值而不是构建时的快照。
      final latest = calendar.resolve(value);
      final y = year ?? latest.year;
      final m = month ?? latest.month;
      final d = widget.mode == .monthYear ? 1 : math.min(day ?? latest.day, DateTime(y, m + 1, 0).day);
      setValue(calendar.resolve(.new(y, m, d)));
    }

    _Wheel numbers(String label, int current, int start, int end, ValueChanged<int> select, {bool year = false}) =>
        .new(
          index: current - start,
          count: end - start + 1,
          disabled: widget.disabled,
          autofocus: year && widget.autofocus,
          semanticLabel: label,
          textAt: (i) => (start + i).toString().padLeft(year ? 4 : 2, '0'),
          onSelected: (i) => select(start + i),
        );

    return _WheelGroup(
      itemExtent: widget.itemExtent,
      visibleItemCount: widget.visibleItemCount,
      style: widget.style,
      columns: [
        numbers(widget.labels.year, date.year, first.year, last.year, (v) => select(year: v), year: true),
        numbers(widget.labels.month, date.month, monthStart, monthEnd, (v) => select(month: v)),
        if (widget.mode == .date) numbers(widget.labels.day, date.day, dayStart, dayEnd, (v) => select(day: v)),
      ],
    );
  }

  /// 用 UTC 日历分量计算列索引，不用当地午夜相减，排除夏令时导致的 23/25 小时日。
  Widget _buildClock(DateTime first, DateTime last) {
    final withDate = widget.mode == .dateAndTime;
    final calendar = DatePicker(min: first, max: last);
    DateTime latest() {
      final local = DateTime(value.year, value.month, value.day, value.hour, value.minute);
      return local.isBefore(first)
          ? first
          : local.isAfter(last)
          ? last
          : local;
    }

    final date = calendar.resolve(latest());
    DateTime utc(DateTime d) => .utc(d.year, d.month, d.day);
    final start = utc(first);
    DateTime dayAt(int index) => .new(first.year, first.month, first.day + index);
    Duration wallTime(DateTime d) => .new(hours: d.hour, minutes: d.minute);
    TimePicker picker(DateTime day) => .new(
      min: day == DatePicker.day(first) ? wallTime(first) : null,
      max: day == DatePicker.day(last) ? wallTime(last) : null,
      minuteStep: widget.minuteInterval,
    );
    void commit(DateTime day, Duration time) {
      final legal = picker(day).resolve(time)!;
      setValue(.new(day.year, day.month, day.day, legal.inHours, legal.inMinutes % 60));
    }

    final clock = _Clock(
      source: () => (picker: picker(calendar.resolve(value)), time: wallTime(latest())),
      onChanged: (time) => commit(calendar.resolve(value), time),
      disabled: widget.disabled,
      autofocus: widget.autofocus && !withDate,
      labels: widget.timeLabels,
      use24hFormat: widget.use24hFormat,
    );
    return _WheelGroup(
      itemExtent: widget.itemExtent,
      visibleItemCount: widget.visibleItemCount,
      style: widget.style,
      columns: [
        if (withDate)
          .new(
            flex: 2,
            index: utc(date).difference(start).inDays,
            count: utc(last).difference(start).inDays + 1,
            disabled: widget.disabled,
            autofocus: widget.autofocus,
            semanticLabel: widget.labels.day,
            textAt: (i) => calendar.format(dayAt(i)),
            childAt: (i) => widget.dateLabelBuilder?.call(dayAt(i)) ?? calendar.format(dayAt(i)).substring(5),
            onSelected: (i) => commit(dayAt(i), wallTime(latest())),
          ),
        ...clock.columns,
      ],
    );
  }
}
