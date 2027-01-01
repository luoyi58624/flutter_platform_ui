import 'package:core_widgets/base_widgets.dart' show Components, DatePicker, PickerThemeData, Tokens;
import 'package:core_widgets/cores.dart' show Div, PointerEventDetails, Positioned, Stack, Text, StyleContext;
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart';
import '../../basic/command/index.dart';
import '../../layout/uniform_grid/index.dart';
import '../date_time_picker/index.dart' show WinPickerThemeData;
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

part 'range_calendar.dart';

/// Windows 月历。视图月份与选中日期独立，翻页不会误提交日期。
/// [min] 和 [max] 包含端点，[WinPickerThemeData] 决定每周首日、今天和日期格的外观，
/// 按日历日期比较。点击页标题可从日进入月份、年份选择；整张日期网格只占一个 Tab 落点。
class const WinCalendar({
  super.key,
  required final DateTime value,
  required final ValueChanged<DateTime> onChanged,
  final DateTime? min,
  final DateTime? max,
  final bool autofocus = false,
  final FocusNode? focusNode,
  final ValueChanged<DateTime>? onMonthChanged,
  final bool Function(DateTime date)? hasEvent,
}) extends StatefulWidget {
  @override
  State<WinCalendar> createState() => _CalendarState();
}

enum _Level {
  day(1),
  month(12),
  year(120);

  const _Level(this.months);
  final int months;
  _Level get down => this == year ? month : day;
  _Level get up => values[(index + 1) % values.length];
}

/// 只缓存当前月的 42 个格。日期、语义名称按日历页分配，焦点和标记按实际变化更新。
class _DayCell(final DateTime date, final WinLabels labels) {
  late final label = labels.date(date);
  Record? state;
  late Widget tile;
}

class _CalendarState extends State<WinCalendar> {
  final _focus = FocusNode(debugLabel: '日历网格');
  FocusNode get focus => widget.focusNode ?? _focus;
  _Level _level = .day;
  late DateTime _cursor = _limit(widget.value);
  Record? _pageKey;
  late List<_DayCell> _days;
  WinDateRange? get _selection => null;
  Widget _grid(Widget days, double height) => days;
  void _resetDrag() {}
  DateTime get _month => .new(_cursor.year, _cursor.month);
  int get _decade => _cursor.year - _cursor.year % 10;
  static int _id(DateTime d) => (d.year * 13 + d.month) * 32 + d.day;
  DateTime _limit(DateTime date) {
    final first = widget.min, last = widget.max;
    assert(first == null || last == null || _id(first) <= _id(last));
    if (first != null && _id(date) < _id(first)) return DatePicker.day(first);
    if (last != null && _id(date) > _id(last)) return DatePicker.day(last);
    return DatePicker.day(date);
  }

  /// 切换月份时先收回目标月末，不能让 1 月 31 日翻过整个 2 月。
  DateTime _at(int year, int month) {
    final last = DateTime(year, month + 1, 0).day;
    return .new(year, month, _cursor.day.clamp(1, last));
  }

  @override
  void didUpdateWidget(WinCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_id(widget.value) != _id(oldWidget.value)) {
      _cursor = _limit(widget.value);
      _level = .day;
    } else if (widget.min != oldWidget.min || widget.max != oldWidget.max) {
      _cursor = _limit(_cursor);
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _show(DateTime target, {_Level? level}) {
    final old = _month;
    setState(() {
      _cursor = _limit(target);
      _level = level ?? _level;
    });
    if (old != _month) widget.onMonthChanged?.call(_month);
  }

  DateTime _page(int step) => _limit(_at(_cursor.year, _cursor.month + step * _level.months));

  bool _canMove(int step) {
    final next = _page(step);
    return switch (_level) {
      .day => next.month != _cursor.month || next.year != _cursor.year,
      .month => next.year != _cursor.year,
      .year => next.year - next.year % 10 != _decade,
    };
  }

  void _choose(DateTime target) {
    focus.requestFocus();
    final wasDay = _level == .day;
    _show(target, level: _level.down);
    if (wasDay) widget.onChanged(_cursor);
  }

  /// 方向键在日视图立即提交，在年月视图只移动光标。Shift 翻页只扩展范围选择。
  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    final sign = Directionality.of(context) == .rtl ? -1 : 1;
    final columns = _level == .day ? 7 : 4;
    final step = switch (key) {
      .arrowLeft => -sign,
      .arrowRight => sign,
      .arrowUp => -columns,
      .arrowDown => columns,
      _ => 0,
    };
    final year = _cursor.year, month = _cursor.month;
    final day = _level == .day;
    if (step != 0 || key == .home || key == .end) {
      final edge = step == 0;
      final start = key == .home;
      final next = _limit(switch (_level) {
        .day => edge ? (start ? _month : .new(year, month + 1, 0)) : .new(year, month, _cursor.day + step),
        .month => _at(year, edge ? (start ? 1 : 12) : month + step),
        .year => _at(edge ? _decade + (start ? 0 : 9) : year + step, month),
      });
      if (edge || next != _cursor) {
        day ? _choose(next) : _show(next);
      }
    } else if (key == .pageUp || key == .pageDown) {
      final delta = key == .pageUp ? -1 : 1;
      if (_canMove(delta)) {
        final extend = day && _selection != null && HardwareKeyboard.instance.isShiftPressed;
        extend ? _choose(_page(delta)) : _show(_page(delta));
      }
    } else if (key == .enter || key == .space || key == .numpadEnter) {
      if (event is KeyDownEvent) _choose(_cursor);
    } else if (key == .escape && !day) {
      _show(_cursor, level: _level.down);
    } else {
      return .ignored;
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final theme = StyleContext(context).getVar<PickerThemeData>(Tokens.picker);
    final local = theme is WinPickerThemeData ? theme : null;
    final item = theme?.itemStyle;
    final ink = item?.color ?? skin.ink;
    final tint = item?.onSelected?.bgColor ?? skin.accent;
    final today = local?.today ?? DateTime.now();
    final month = _month;
    final level = _level;
    // 42 个日期格会缓存回调；不能用旧月份或旧层级的操作确认当前日期。
    void choose(DateTime target) {
      if (mounted && level == _level && month == _month && target == _limit(target)) _choose(target);
    }

    final firstWeekday = local?.firstWeekday ?? DateTime.monday;
    final start = (month.weekday - firstWeekday) % 7;
    final height = switch (item?.height) {
      num h when h.isFinite && h >= 24 => h.toDouble(),
      _ => 38.0,
    };
    final fill = ink.withValues(alpha: .13);
    final labels = (Components.instance as WinComponents).labels;
    final english = labels == .english;
    final page = (month, start, height, ink, tint, labels);
    if (page != _pageKey && _level == .day) {
      _resetDrag();
      _pageKey = page;
      _days = .generate(42, (i) => .new(.new(month.year, month.month, i - start + 1), labels), growable: false);
    }
    final first = widget.min == null ? null : _id(widget.min!);
    final last = widget.max == null ? null : _id(widget.max!);
    final todayId = _id(today);
    final range = _selection;
    final from = _id(range?.start ?? widget.value);
    final to = range == null ? from : _id(range.end);
    final middle = range == null
        ? tint
        : skin.contrast
        ? skin.ink
        : Color.alphaBlend(tint.withValues(alpha: skin.dark ? .32 : .2), skin.paper);
    final focusedId = focus.hasFocus ? _id(_cursor) : null;
    Widget day(int i) {
      final cell = _days[i];
      final date = cell.date;
      final id = _id(date);
      final current = date.month == month.month;
      final enabled = (first == null || id >= first) && (last == null || id <= last);
      final now = id == todayId;
      final selected = id >= from && id <= to && (enabled || range == null);
      final endpoint = selected && range != null && (id == from || id == to);
      final focused = id == focusedId;
      final marked = widget.hasEvent?.call(date) ?? false;
      final state = (enabled, now, selected, focused, marked, endpoint, range != null && selected ? middle : null);
      if (cell.state == state) return cell.tile;
      cell.state = state;
      final compact = height < 34;
      final solid = endpoint || (now && range == null);
      final inRange = range != null && selected;
      final channel = solid
          ? tint
          : inRange
          ? middle
          : const Color(0x00000000);
      final face = solid
          ? Color(tint.computeLuminance() > .38 ? 0xff111111 : 0xffffffff)
          : inRange
          ? (skin.contrast ? skin.paper : ink)
          : current
          ? ink
          : ink.withValues(alpha: .43);
      final label = cell.label;
      final ring = range == null ? selected : now;
      final size = compact ? 3.0 : 4.0;
      return cell.tile = Padding(
        padding: range == null ? const .all(1.5) : .zero,
        child: WinCommandButton(
          key: ValueKey(label),
          semanticLabel: label,
          selected: selected,
          onPressed: enabled ? () => choose(date) : null,
          style: .new(
            options: range == null ? null : const .new(pixelSnap: true, isAntiAlias: false, physicalPixels: true),
            padding: .zero,
            color: face,
            fontSize: 14,
            border: ring
                ? .all(borderColor: solid ? face : tint, borderWidth: 2)
                : focused
                ? .all(borderColor: ink)
                : null,
            bgColor: channel,
            onHover: .new(bgColor: solid || inRange ? channel : fill),
          ),
          child: Stack(
            alignment: .center,
            children: [
              Padding(
                padding: .only(bottom: marked ? (compact ? 5 : 3) : 0),
                child: FittedBox(fit: .scaleDown, child: Text('${date.day}')),
              ),
              if (marked)
                Positioned(
                  bottom: compact ? 2.5 : 4,
                  child: Div(
                    style: .new(
                      width: size,
                      height: size,
                      bgColor: solid || inRange ? face : tint,
                      borderRadius: .circular(size),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    Widget period(int i) {
      final yearly = _level == .year;
      final year = yearly ? _decade + i - 1 : _cursor.year;
      final m = yearly ? _cursor.month : i + 1;
      final target = _limit(_at(year, m));
      final enabled = target.year == year && (yearly || target.month == m);
      final current = yearly ? year == _cursor.year : m == _cursor.month;
      final color = yearly && (i == 0 || i == 11) ? ink.withValues(alpha: .5) : ink;
      final text = yearly ? '$year' : labels.month(m);
      return Padding(
        padding: const .symmetric(vertical: 5.5),
        child: WinCommandButton(
          key: ValueKey(text),
          selected: current,
          style: .new(
            color: color,
            padding: .zero,
            bgColor: current ? tint.withValues(alpha: .36) : const .new(0x00000000),
            onHover: .new(bgColor: fill),
          ),
          onPressed: enabled ? () => choose(target) : null,
          child: FittedBox(fit: .scaleDown, child: Text(text)),
        ),
      );
    }

    final title = switch (_level) {
      .day => english ? '${labels.month(month.month)} ${month.year}' : '${month.year} 年 ${month.month} 月',
      .month => english ? '${month.year}' : '${month.year} 年',
      .year => '$_decade - ${_decade + 9}',
    };
    void move(DateTime date, [_Level? level]) {
      focus.requestFocus();
      _show(date, level: level);
    }

    final grid = _level == .day
        ? Column(
            mainAxisSize: .min,
            children: [
              SizedBox(
                height: 33,
                child: WinUniformGrid(
                  columns: 7,
                  children: [
                    for (var j = 0; j < 7; j++)
                      Center(
                        child: FittedBox(
                          fit: .scaleDown,
                          child: Text(
                            labels.weekdays[(firstWeekday + j - 1) % 7],
                            style: .new(color: ink, fontSize: 13),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              _grid(
                SizedBox(
                  height: height * 6,
                  child: WinUniformGrid(columns: 7, children: .generate(42, day)),
                ),
                height,
              ),
            ],
          )
        : SizedBox(
            height: height * 6 + 33,
            child: WinUniformGrid(columns: 4, children: .generate(12, period)),
          );
    return Column(
      mainAxisSize: .min,
      children: [
        Row(
          children: [
            Expanded(
              child: Div(
                style: .new(alignment: AlignmentDirectional.centerStart),
                child: WinCommandButton(
                  key: const ValueKey('calendar-period'),
                  style: .new(
                    height: 38,
                    color: ink,
                    fontSize: 14,
                    onHover: .new(bgColor: fill),
                  ),
                  onPressed: () => move(_cursor, _level.up),
                  child: FittedBox(fit: .scaleDown, child: Text(title)),
                ),
              ),
            ),
            for (final step in [-1, 1])
              WinCommandButton(
                tooltip: step < 0 ? (english ? 'Previous' : '上一页') : (english ? 'Next' : '下一页'),
                style: .new(width: 40, height: 38, onHover: .new(bgColor: fill)),
                onPressed: _canMove(step) ? () => move(_page(step)) : null,
                child: WinIcon(step < 0 ? .up : .down, color: ink),
              ),
          ],
        ),
        Focus(
          focusNode: focus,
          autofocus: widget.autofocus,
          onKeyEvent: _keys,
          onFocusChange: (_) {
            if (mounted) setState(() {});
          },
          descendantsAreFocusable: false,
          child: Div(
            semantics: .new(
              container: true,
              explicitChildNodes: true,
              label: title,
              value: _level == .day ? labels.date(_cursor) : null,
            ),
            child: grid,
          ),
        ),
      ],
    );
  }
}
