import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Calendar, DatePicker, FormModelValueMixin;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/widgets.dart' show ModelValue, ModelValueMixin;

import '../../../app/index.dart';
import '../../basic/button/index.dart';

/// 可横滑翻月、切换年份网格和用键盘选日的内嵌月历。浏览月份不会修改已选日期。
class CupertinoCalendar extends ModelValue<DateTime> {
  /// 日期范围包含两端。星期标签始终从周日开始提供，按 weekStart 自动旋转。
  CupertinoCalendar({
    super.key,
    super.value,
    super.modelValue,
    super.onChanged,
    DateTime? minimumDate,
    DateTime? maximumDate,
    this.weekStart = 0,
    this.weekdayLabels = const ['日', '一', '二', '三', '四', '五', '六'],
    this.previousLabel = '上个月',
    this.nextLabel = '下个月',
    this.monthLabelBuilder,
    this.selectableDayPredicate,
    this.disabled = false,
    this.style,
  }) : minimumDate = DatePicker.day(minimumDate ?? DateTime(1)),
       maximumDate = DatePicker.day(maximumDate ?? DateTime(9999, 12, 31)) {
    if (this.minimumDate.isAfter(this.maximumDate)) throw ArgumentError('日期上下界不能倒置。');
    RangeError.checkValueInInterval(weekStart, 0, 6, 'weekStart');
    if (weekdayLabels.length != 7) throw ArgumentError.value(weekdayLabels, 'weekdayLabels');
  }

  /// 可选日期范围，按本地日历日期比较。
  final DateTime minimumDate, maximumDate;

  /// 每周首日，0 表示周日，1 表示周一。
  final int weekStart;

  /// 七个星期标签，从周日开始。
  final List<String> weekdayLabels;

  /// 翻月的读屏标签和月份标题。
  final String previousLabel, nextLabel;
  final String Function(DateTime month)? monthLabelBuilder;

  /// 返回 false 的日期不能通过指针、键盘或读屏服务提交。
  final bool Function(DateTime date)? selectableDayPredicate;

  /// 是否禁用交互。
  final bool disabled;

  /// 整体外观。
  final Style? style;

  @override
  State<CupertinoCalendar> createState() => _CalendarState();
}

class _CalendarState extends State<CupertinoCalendar>
    with ModelValueMixin<CupertinoCalendar, DateTime>, FormModelValueMixin<CupertinoCalendar, DateTime> {
  @override
  DateTime get defaultValue => .now();

  int _revision = 0;
  bool _selecting = false;

  /// 用户在网格内选日时保留焦点；外部切换日期时把浏览光标同步到新的月份。
  @override
  void didChangeValue(DateTime previous) {
    if (!_selecting) _revision++;
    super.didChangeValue(previous);
  }

  void _select(DateTime day) {
    if (widget.disabled || widget.selectableDayPredicate?.call(day) == false) return;
    _selecting = true;
    try {
      setValue(day);
    } finally {
      _selecting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final date = DatePicker(min: widget.minimumDate, max: widget.maximumDate).resolve(value);
    final row = math.max(41.0, MediaQuery.textScalerOf(context).scale(17) * 1.6);
    return Div(
      style: Style(
        height: 86 + 6 * row,
        padding: const .symmetric(horizontal: 6, vertical: 4),
        borderRadius: .circular(modern ? 24 : 13),
        bgColor: Div.of(context).bgColor,
        opacity: widget.disabled ? .45 : 1,
      ).merge(widget.style),
      child: ExcludeFocus(
        excluding: widget.disabled,
        child: IgnorePointer(
          ignoring: widget.disabled,
          child: _MonthGrid(
            key: ValueKey((widget.minimumDate, widget.maximumDate, _revision)),
            options: widget,
            first: widget.minimumDate,
            last: widget.maximumDate,
            selected: date,
            onSelect: _select,
            weekStart: widget.weekStart,
            yearHeight: row,
          ),
        ),
      ),
    );
  }
}

/// Calendar 提供翻页、键盘光标、年份虚拟网格和范围判断；只在此处定义 iOS 布局和色彩。
class _MonthGrid extends Calendar {
  _MonthGrid({
    super.key,
    required this.options,
    required super.first,
    required super.last,
    required super.selected,
    required super.onSelect,
    required super.weekStart,
    required super.yearHeight,
  }) : today = DatePicker.day(DateTime.now());

  final CupertinoCalendar options;
  final DateTime today;

  @override
  Widget buildHeader(
    BuildContext context,
    DateTime cursor, {
    required bool years,
    required VoidCallback toggleYears,
    required VoidCallback? previous,
    required VoidCallback? next,
  }) {
    final title = options.monthLabelBuilder?.call(cursor) ?? '${cursor.year}年${cursor.month}月';
    final vars = Div.of(context);
    Widget arrow(bool forward, VoidCallback? action) => CupertinoButton(
      semanticLabel: forward ? options.nextLabel : options.previousLabel,
      disabled: action == null,
      onTap: (_) => action?.call(),
      style: .new(width: 42, height: 42, padding: .zero, iconSize: 18, iconColor: vars.primary),
      child: Icon.svg(
        '<svg viewBox="0 0 20 20"><path d="${forward ? 'M7 3l7 7-7 7' : 'M13 3l-7 7 7 7'}" '
        'stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" fill="none"/></svg>',
        matchTextDirection: true,
      ),
    );
    return Column(
      mainAxisSize: .min,
      children: [
        SizedBox(
          height: 49,
          child: Row(
            spacing: 6,
            children: [
              Expanded(
                child: Div(
                  event: .new(
                    config: const .new(keyboardActivation: .button),
                    onTap: (_) => toggleYears(),
                  ),
                  semantics: .new(label: title, button: true, onTap: toggleYears),
                  style: .new(
                    padding: const .symmetric(horizontal: 6),
                    height: 44,
                    alignment: AlignmentDirectional.centerStart,
                    fontSize: 17,
                    fontWeight: .w600,
                    cursor: SystemMouseCursors.click,
                    onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2)),
                  ),
                  child: Row(
                    spacing: 6,
                    children: [
                      Flexible(
                        child: Div(
                          style: const .new(maxLines: 1, textOverflow: .ellipsis),
                          child: title,
                        ),
                      ),
                      Div(
                        style: .new(
                          iconColor: vars.primary,
                          iconSize: 14,
                          transform: .rotate(
                            years ? (Directionality.of(context) == .rtl ? -math.pi / 2 : math.pi / 2) : 0,
                          ),
                          transition: MediaQuery.disableAnimationsOf(context)
                              ? null
                              : const [.field(.transform, .new(milliseconds: 180), Curves.easeOut)],
                        ),
                        child: const Icon.svg(
                          '<svg viewBox="0 0 16 16"><path d="m5 2 6 6-6 6" fill="none" '
                          'stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>',
                          matchTextDirection: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!years) ...[arrow(false, previous), arrow(true, next)],
            ],
          ),
        ),
        if (!years)
          SizedBox(
            height: 27,
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: Div(
                      style: .new(
                        alignment: .center,
                        fontSize: 12,
                        fontWeight: .w600,
                        color: vars.textColor.withValues(alpha: .58),
                        maxLines: 1,
                      ),
                      child: options.weekdayLabels[(weekStart + i) % 7],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget buildCell(DateTime date, {required bool year, required bool focused, required VoidCallback? activate}) {
    final chosen = year ? date.year == selected.year : date == selected;
    final enabled = activate != null && (year || options.selectableDayPredicate?.call(date) != false);
    final label = year ? '${date.year}' : '${date.day}';
    return Builder(
      builder: (context) {
        final vars = Div.of(context);
        return Div(
          event: enabled ? .new(onTap: (_) => activate()) : null,
          selected: chosen,
          disabled: !enabled,
          semantics: .new(
            container: true,
            exclude: true,
            properties: .new(
              button: true,
              label: year ? label : date.toIso8601String().split('T').first,
              enabled: enabled && !options.disabled,
              selected: chosen,
              onTap: enabled && !options.disabled ? activate : null,
            ),
          ),
          style: .new(
            width: year ? 76 : 37,
            height: 37,
            alignment: .center,
            color: chosen
                ? const .new(0xffffffff)
                : date == today && !year
                ? vars.primary
                : vars.textColor,
            fontSize: year ? 16 : 17,
            fontWeight: chosen ? .w600 : .w400,
            maxLines: 1,
            cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
            bgColor: chosen ? vars.primary : null,
            borderRadius: .circular(22),
            onTap: .new(bgColor: vars.primary.withValues(alpha: .22)),
            outline: focused ? .new(outlineColor: vars.primary, outlineWidth: 1.5, outlineOffset: 1) : null,
            onDisabled: const .new(opacity: .28),
          ),
          child: label,
        );
      },
    );
  }
}
