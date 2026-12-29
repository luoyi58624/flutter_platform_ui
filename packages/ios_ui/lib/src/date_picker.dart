part of 'picker.dart';

/// 年、月、日三列联动的内嵌日期选择器。只比较日历日期，用户选择后提交本地零点。
class CupertinoDatePicker extends ModelValue<DateTime> {
  /// 不传初值时显示今天。外部值超出范围时仅调整显示，不在构建阶段回写。
  CupertinoDatePicker({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    DateTime? minimumDate,
    DateTime? maximumDate,
    this.disabled = false,
    this.autofocus = false,
    this.itemExtent = 36,
    this.visibleItemCount = 5,
    this.labels = const (year: '年', month: '月', day: '日'),
    this.style,
  }) : assert(itemExtent > 0 && itemExtent < double.infinity),
       assert(visibleItemCount > 0 && visibleItemCount.isOdd),
       minimumDate = minimumDate == null ? .new(1) : DatePicker.day(minimumDate),
       maximumDate = maximumDate == null ? .new(9999, 12, 31) : DatePicker.day(maximumDate) {
    if (this.minimumDate.isAfter(this.maximumDate)) throw ArgumentError('日期上下界不能倒置。');
  }

  /// 包含两端的日期范围，默认从 0001-01-01 到 9999-12-31。
  final DateTime minimumDate, maximumDate;

  /// 禁用三列的滚动和选择。
  final bool disabled;

  /// 初次挂载时聚焦年份列。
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
      final d = math.min(day ?? latest.day, DateTime(y, m + 1, 0).day);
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
        numbers(widget.labels.day, date.day, dayStart, dayEnd, (v) => select(day: v)),
      ],
    );
  }
}
