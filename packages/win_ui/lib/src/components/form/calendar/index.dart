import 'package:core_widgets/base_widgets.dart' show Components;
import 'package:core_widgets/cores.dart' show Div, PointerEventDetails, Positioned, Stack, Text;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/gestures.dart' show kPrimaryButton;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart';
import '../../basic/command/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

part 'range_calendar.dart';

/// Windows 月历。视图月份与选中日期独立，翻页不会误提交日期。
/// [firstWeekday] 使用 [DateTime.monday] 至 [DateTime.sunday]。[min] 和 [max] 包含端点，
/// 按日历日期比较。点击页标题可从日进入月份、年份选择；整张日期网格只占一个 Tab 落点。
class const WinCalendar({
  super.key,
  required final DateTime value,
  required final ValueChanged<DateTime> onChanged,
  final DateTime? today,
  final DateTime? min,
  final DateTime? max,
  final bool autofocus = false,
  final FocusNode? focusNode,
  final ValueChanged<DateTime>? onMonthChanged,
  final bool Function(DateTime date)? hasEvent,
  final int firstWeekday = DateTime.monday,
  final double rowHeight = 38,
  final Color? foreground,
  final Color? accent,
}) extends StatefulWidget {
  this : assert(firstWeekday >= 1 && firstWeekday <= 7), assert(rowHeight >= 24);
  @override
  State<WinCalendar> createState() => _CalendarState();
}

enum _Level { day, month, year }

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
  Widget _grid(Widget days) => days;
  DateTime get _month => DateTime(_cursor.year, _cursor.month);
  int get _decade => _cursor.year - _cursor.year % 10;
  static int _id(DateTime d) => (d.year * 13 + d.month) * 32 + d.day;
  static DateTime _day(DateTime v) => DateTime(v.year, v.month, v.day);
  static bool _same(DateTime a, DateTime b) => _id(a) == _id(b);

  DateTime _limit(DateTime date) {
    final first = widget.min, last = widget.max;
    assert(first == null || last == null || _id(first) <= _id(last));
    if (first != null && _id(date) < _id(first)) return _day(first);
    if (last != null && _id(date) > _id(last)) return _day(last);
    return _day(date);
  }

  /// 切换月份时先收回目标月末，不能让 1 月 31 日翻过整个 2 月。
  DateTime _at(int year, int month) {
    final last = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, _cursor.day.clamp(1, last));
  }

  @override
  void didUpdateWidget(WinCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_same(widget.value, oldWidget.value)) {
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

  DateTime _page(int step) => _limit(
    _at(
      _cursor.year,
      _cursor.month +
          step *
              switch (_level) {
                .day => 1,
                .month => 12,
                .year => 120,
              },
    ),
  );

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
    switch (_level) {
      case .day:
        _show(target);
        widget.onChanged(_cursor);
      case .month:
        _show(target, level: .day);
      case .year:
        _show(target, level: .month);
    }
  }

  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    final key = event.logicalKey;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final columns = _level == .day ? 7 : 4;
    final step = switch (key) {
      LogicalKeyboardKey.arrowLeft => rtl ? 1 : -1,
      LogicalKeyboardKey.arrowRight => rtl ? -1 : 1,
      LogicalKeyboardKey.arrowUp => -columns,
      LogicalKeyboardKey.arrowDown => columns,
      _ => null,
    };
    if (step != null) {
      final next = _limit(switch (_level) {
        .day => DateTime(_cursor.year, _cursor.month, _cursor.day + step),
        .month => _at(_cursor.year, _cursor.month + step),
        .year => _at(_cursor.year + step, _cursor.month),
      });
      if (next != _cursor) {
        if (_level == .day) {
          _choose(next);
        } else {
          _show(next);
        }
      }
    } else if (key == LogicalKeyboardKey.pageUp || key == LogicalKeyboardKey.pageDown) {
      final delta = key == LogicalKeyboardKey.pageUp ? -1 : 1;
      if (_canMove(delta)) {
        if (_level == .day && _selection != null && HardwareKeyboard.instance.isShiftPressed) {
          _choose(_page(delta));
        } else {
          _show(_page(delta));
        }
      }
    } else if (key == LogicalKeyboardKey.home || key == LogicalKeyboardKey.end) {
      final start = key == LogicalKeyboardKey.home;
      final next = switch (_level) {
        .day => start ? _month : DateTime(_cursor.year, _cursor.month + 1, 0),
        .month => _at(_cursor.year, start ? 1 : 12),
        .year => _at(_decade + (start ? 0 : 9), _cursor.month),
      };
      if (_level == .day) {
        _choose(_limit(next));
      } else {
        _show(next);
      }
    } else if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      if (event is KeyDownEvent) _choose(_cursor);
    } else if (key == LogicalKeyboardKey.escape && _level != .day) {
      _show(_cursor, level: _level == .year ? .month : .day);
    } else {
      return .ignored;
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final ink = widget.foreground ?? skin.ink;
    final tint = widget.accent ?? skin.accent;
    final today = widget.today ?? DateTime.now();
    final month = _month;
    final start = (month.weekday - widget.firstWeekday) % 7;
    final height = widget.rowHeight;
    final fill = ink.withValues(alpha: .13);
    final labels = (Components.instance as WinComponents).labels;
    final english = labels == .english;
    final page = (month, start, height, ink, tint, labels);
    if (page != _pageKey && _level == .day) {
      _pageKey = page;
      _days = List.generate(42, (i) => _DayCell(.new(month.year, month.month, i - start + 1), labels), growable: false);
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
      final channel = range != null && selected
          ? (endpoint ? tint : middle)
          : solid
          ? tint
          : const Color(0x00000000);
      final face = solid
          ? Color(tint.computeLuminance() > .38 ? 0xff111111 : 0xffffffff)
          : range != null && selected
          ? (skin.contrast ? skin.paper : ink)
          : current
          ? ink
          : ink.withValues(alpha: .43);
      final label = cell.label;
      return cell.tile = Expanded(
        child: Padding(
          padding: range == null ? const .all(1.5) : .zero,
          child: WinCommandButton(
            key: ValueKey(label),
            semanticLabel: label,
            selected: selected,
            height: range == null ? height - 3 : height,
            style: .new(
              options: range == null ? null : const .new(pixelSnap: true, isAntiAlias: false, physicalPixels: true),
              width: '100%',
              padding: .zero,
              bgColor: channel,
              onHover: .new(bgColor: solid || range != null && selected ? channel : fill),
            ),
            onPressed: enabled ? () => _choose(date) : null,
            child: SizedBox.expand(
              child: Div(
                style: .new(
                  border: range != null && now
                      ? .all(borderColor: solid ? face : tint, borderWidth: 2)
                      : selected && range == null
                      ? .all(borderColor: now ? face : tint, borderWidth: 2)
                      : focused
                      ? .all(borderColor: ink)
                      : null,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(bottom: marked ? (compact ? 5 : 3) : 0),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('${date.day}', style: .new(color: face, fontSize: 14)),
                      ),
                    ),
                    if (marked)
                      Positioned(
                        bottom: compact ? 2.5 : 4,
                        child: Div(
                          style: .new(
                            width: compact ? 3 : 4,
                            height: compact ? 3 : 4,
                            bgColor: solid || range != null && selected ? face : tint,
                            borderRadius: .circular(999),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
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
      return Expanded(
        child: WinCommandButton(
          key: ValueKey(text),
          height: height * 2,
          selected: current,
          style: Style(
            width: '100%',
            padding: EdgeInsets.zero,
            bgColor: current ? tint.withValues(alpha: .36) : const Color(0x00000000),
            onHover: Style(bgColor: fill),
          ),
          onPressed: enabled ? () => _choose(target) : null,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, style: .new(color: color)),
          ),
        ),
      );
    }

    final title = switch (_level) {
      .day => english ? '${labels.month(month.month)} ${month.year}' : '${month.year} 年 ${month.month} 月',
      .month => english ? '${month.year}' : '${month.year} 年',
      .year => '$_decade - ${_decade + 9}',
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Div(
                style: .new(alignment: AlignmentDirectional.centerStart.resolve(Directionality.of(context))),
                child: WinCommandButton(
                  key: const ValueKey('calendar-period'),
                  height: 38,
                  style: Style(onHover: Style(bgColor: fill)),
                  onPressed: () {
                    focus.requestFocus();
                    _show(
                      _cursor,
                      level: switch (_level) {
                        .day => .month,
                        .month => .year,
                        .year => .day,
                      },
                    );
                  },
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(title, style: .new(color: ink, fontSize: 14)),
                  ),
                ),
              ),
            ),
            for (final step in [-1, 1])
              WinCommandButton(
                width: 40,
                height: 38,
                tooltip: step < 0 ? (english ? 'Previous' : '上一页') : (english ? 'Next' : '下一页'),
                style: Style(onHover: Style(bgColor: fill)),
                onPressed: _canMove(step)
                    ? () {
                        focus.requestFocus();
                        _show(_page(step));
                      }
                    : null,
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_level != .day)
                  for (var r = 0; r < 3; r++)
                    SizedBox(
                      height: height * 2 + 11,
                      child: Row(children: [for (var c = 0; c < 4; c++) period(r * 4 + c)]),
                    )
                else ...[
                  SizedBox(
                    height: 33,
                    child: Row(
                      children: [
                        for (var i = 0; i < 7; i++)
                          Expanded(
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  labels.weekdays[(widget.firstWeekday + i - 1) % 7],
                                  style: .new(color: ink, fontSize: 13),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  _grid(
                    Column(
                      mainAxisSize: .min,
                      children: [
                        for (var r = 0; r < 6; r++)
                          SizedBox(
                            height: height,
                            child: Row(children: [for (var c = 0; c < 7; c++) day(r * 7 + c)]),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
