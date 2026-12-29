import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/agenda.dart';
import '../desktop/clock.dart';
import '../desktop/session.dart';

part 'calendar_event.dart';

enum _View {
  month('月'),
  week('周'),
  agenda('日程');

  const _View(this.label);
  final String label;
}

/// 日期来自会话时钟；每个视图使用相同的选中日和日历筛选，不在月视图复制事件。
class const CalendarApp({super.key, required final AppInstance instance, required final DesktopSession session})
    extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) => WindowContent(
    titleBar: const WinTitleBarStyle.modern(),
    child: CalendarApp(instance: instance, session: session),
  );

  @override
  State<CalendarApp> createState() => _Schedule();
}

class _Schedule extends State<CalendarApp> {
  DesktopSession get s => widget.session;
  DesktopAgenda get book => s.calendar;
  DateTime get today => DesktopAgenda.day(s.localNow);
  late DateTime chosen = today;
  _View view = _View.month;
  final Set<bool> calendars = {true, false};
  bool navigation = true, flyout = false;
  final _focus = FocusNode(debugLabel: '日历日期');
  final _query = ValueNotifier('');
  final _searchFocus = FocusNode(debugLabel: '搜索事件');
  bool searching = false;
  Color get ink => s.prefs.foreground;
  bool get dark => s.prefs.dark;
  Color get surface => s.prefs.surface;
  Color get tint => s.prefs.accent;
  Color get rail => Color.lerp(surface, tint, dark ? .13 : .08)!;
  Color get line => ink.withValues(alpha: s.prefs.highContrast ? .8 : .14);
  Color get muted => ink.withValues(alpha: .66);
  int get first => s.prefs.firstDayMonday ? 1 : 7;
  DateTime get month => DateTime(chosen.year, chosen.month);
  DateTime get week => DateTime(chosen.year, chosen.month, chosen.day - (chosen.weekday - first) % 7);
  Color _color(bool work) => work ? Color(dark ? 0xffbf98ef : 0xff8658bf) : tint;
  Color _on(Color background) => Color(background.computeLuminance() > .35 ? 0xff111111 : 0xffffffff);
  List<AgendaEvent> _events(DateTime date) =>
      book.on(date).where((e) => calendars.contains(e.work)).toList(growable: false);

  @override
  void initState() {
    super.initState();
    widget.instance.route.addListener(_route);
    _route();
  }

  /// 时钟面板可以重复打开同一天；消费后不留下阻止下一次相同请求的值。
  void _route() {
    final page = widget.instance.route.value;
    if (page == null) return;
    widget.instance.route.value = null;
    final date = DateTime.tryParse(page);
    if (date != null) {
      setState(() {
        chosen = DesktopAgenda.day(date);
        view = _View.agenda;
        flyout = false;
        searching = false;
        _query.value = '';
      });
    }
  }

  @override
  void dispose() {
    widget.instance.route.removeListener(_route);
    _focus.dispose();
    _query.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _select(DateTime date, {_View? mode}) {
    setState(() {
      chosen = DesktopAgenda.day(date);
      flyout = false;
      view = mode ?? view;
      searching = false;
      _query.value = '';
    });
    _focus.requestFocus();
  }

  void _page(int direction) {
    if (view == _View.week) {
      _select(DateTime(chosen.year, chosen.month, chosen.day + 7 * direction));
    } else if (view == _View.agenda) {
      _select(DateTime(chosen.year, chosen.month, chosen.day + direction));
    } else {
      final last = DateTime(chosen.year, chosen.month + direction + 1, 0);
      _select(DateTime(last.year, last.month, math.min(chosen.day, last.day)));
    }
  }

  void _search(bool open) {
    setState(() {
      searching = open;
      flyout = false;
      if (!open) _query.value = '';
    });
    if (open) {
      _searchFocus.requestFocus();
    } else {
      _focus.requestFocus();
    }
  }

  Future<void> _edit({AgendaEvent? event, DateTime? date, int? atHour}) async {
    if (flyout) setState(() => flyout = false);
    final result = await WinDialog.show<DateTime>(
      context,
      width: 570,
      builder: (ctx) => WinFluent(
        child: _Appointment(session: s, day: date ?? chosen, event: event, hour: atHour),
      ),
    );
    if (!mounted || widget.instance.window.closed) return;
    if (result != null) _select(result);
  }

  KeyEventResult _keys(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return .ignored;
    if (const Shortcut(.keyN, primary: true).matches(e)) {
      _edit();
    } else if (const Shortcut(.keyF, primary: true).matches(e)) {
      _search(true);
    } else if (const Shortcut(.escape).matches(e) && (flyout || searching)) {
      _search(false);
    } else {
      if (_searchFocus.hasFocus || !_focus.hasPrimaryFocus) return .ignored;
      final delta = switch (e.logicalKey) {
        LogicalKeyboardKey.arrowLeft => -1,
        LogicalKeyboardKey.arrowRight => 1,
        LogicalKeyboardKey.arrowUp => -7,
        LogicalKeyboardKey.arrowDown => 7,
        _ => 0,
      };
      if (delta != 0) {
        _select(DateTime(chosen.year, chosen.month, chosen.day + delta));
      } else if (const Shortcut(.pageDown).matches(e)) {
        _page(1);
      } else if (const Shortcut(.pageUp).matches(e)) {
        _page(-1);
      } else if (const Shortcut(.home).matches(e)) {
        _select(today);
      } else if (const Shortcut(.enter).matches(e)) {
        _edit();
      } else {
        return .ignored;
      }
    }
    return .handled;
  }

  Widget _tool(String id, String label, WinSymbol symbol, VoidCallback action) => WinCommandButton(
    key: ValueKey('agenda-$id'),
    tooltip: label,
    onPressed: action,
    width: 40,
    height: 40,
    child: WinIcon(symbol, size: 17, color: ink),
  );

  Widget _panel() => Div(
    style: .new(bgColor: rail),
    child: Scroll(
      children: [
        Padding(
          padding: const .symmetric(horizontal: 12, vertical: 12),
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              WinButton(
                key: const ValueKey('agenda-create'),
                primary: true,
                onTap: (_) => _edit(),
                child: const Row(
                  mainAxisAlignment: .center,
                  children: [
                    WinIcon(.add, size: 16),
                    SizedBox(width: 9),
                    Flexible(
                      child: Text('新建事件', style: .new(maxLines: 1, textOverflow: .ellipsis)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              WinCalendar(
                value: chosen,
                today: today,
                firstWeekday: first,
                rowHeight: 28,
                hasEvent: (date) => _events(date).isNotEmpty,
                onChanged: (v) => _select(v),
              ),
              const SizedBox(height: 12),
              Div(
                style: .new(bgColor: line),
                child: const SizedBox(height: 1),
              ),
              const SizedBox(height: 16),
              const Text('我的日历', style: .new(fontSize: 15, fontWeight: .w600)),
              for (final kind in [false, true])
                Padding(
                  padding: const .only(top: 12),
                  child: WinCheckbox(
                    key: ValueKey('agenda-filter-$kind'),
                    style: const .new(alignment: AlignmentDirectional.centerStart),
                    value: calendars.contains(kind),
                    label: Row(
                      mainAxisSize: .min,
                      children: [
                        Div(
                          style: .new(bgColor: _color(kind)),
                          child: const SizedBox.square(dimension: 12),
                        ),
                        const SizedBox(width: 8),
                        Text(kind ? '工作' : '个人'),
                      ],
                    ),
                    onChanged: (v) => setState(() {
                      if (v) {
                        calendars.add(kind);
                      } else {
                        calendars.remove(kind);
                      }
                    }),
                  ),
                ),
              const SizedBox(height: 22),
              WinHyperlink('日期和时间设置', onPressed: () => s.launch(.settings, page: 'date')),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _toolbar(bool wide, bool short) {
    if (searching) {
      return Row(
        children: [
          _tool('end-search', '返回', .back, () => _search(false)),
          Expanded(
            child: WinInput(
              key: const ValueKey('agenda-query'),
              focusNode: _searchFocus,
              modelValue: _query,
              clearable: true,
              placeholder: '搜索事件、地点和备注',
              prefix: const WinIcon(.search, size: 15),
            ),
          ),
          const SizedBox(width: 10),
        ],
      );
    }
    void toggle() => setState(() {
      if (wide) {
        navigation = !navigation;
      } else {
        flyout = !flyout;
      }
    });
    return Row(
      children: [
        _tool('nav', '导航窗格', .menu, toggle),
        if (!wide || !navigation) _tool('add', '新建事件 (Ctrl+N)', .add, () => _edit()),
        if (!short)
          WinCommandButton(
            key: const ValueKey('agenda-today'),
            onPressed: () => _select(today),
            height: 38,
            child: const Text('今天'),
          ),
        _tool('prev', '上一个', .left, () => _page(-1)),
        _tool('next', '下一个', .right, () => _page(1)),
        const SizedBox(width: 4),
        Expanded(
          child: Div(
            style: .new(alignment: .centerLeft, width: '100%'),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                short ? '${chosen.month}月' : '${chosen.year}年${chosen.month}月',
                style: .new(fontSize: 20, fontWeight: .w600),
              ),
            ),
          ),
        ),
        if (short)
          WinMenuButton(
            key: const ValueKey('agenda-views'),
            tooltip: '切换视图',
            width: 54,
            height: 40,
            items: [
              MenuItem(title: '今天', onPressed: () => _select(today)),
              for (final item in _View.values)
                MenuItem(
                  title: item.label,
                  selected: item == view,
                  onPressed: () => _select(chosen, mode: item),
                ),
            ],
            child: WinIcon(view == _View.agenda ? .list : .calendar, size: 17),
          ),
        if (!short)
          for (final item in _View.values)
            WinCommandButton(
              key: ValueKey('agenda-${item.name}'),
              width: 58,
              height: 40,
              onPressed: () => _select(chosen, mode: item),
              child: Div(
                style: .new(
                  alignment: .center,
                  height: 40,
                  border: .only(
                    borderBottom: .new(borderWidth: 2, borderColor: view == item ? tint : const Color(0x00000000)),
                  ),
                ),
                child: FittedBox(fit: BoxFit.scaleDown, child: Text(item.label)),
              ),
            ),
        _tool('search', '搜索 (Ctrl+F)', .search, () => _search(true)),
        const SizedBox(width: 4),
      ],
    );
  }

  Widget _day(DateTime date, double rowHeight, bool small) {
    final items = _events(date);
    final current = date == today;
    final inMonth = date.month == chosen.month;
    final selected = date == chosen;
    final color = current
        ? _on(tint)
        : inMonth
        ? ink
        : muted;
    final diameter = math.min(26.0, rowHeight - 4);
    final dayLabel = ShellClock.date(date, separator: '-');
    final limit = math.max(0, ((rowHeight - 34) / 21).floor());
    final count = items.length > limit ? math.max(0, limit - 1) : items.length;
    return Div(
      style: .new(bgColor: inMonth ? surface : rail),
      child: WinSelectionItem(
        key: ValueKey('day-$dayLabel'),
        semanticLabel: '${ShellClock.longDate(date)}，${items.length} 个事件',
        selected: selected,
        style: Style(onSelected: Style(bgColor: tint.withValues(alpha: .12))),
        onSelect: () => _select(date),
        onOpen: () => _edit(date: date),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Div(
              style: .new(alignment: small ? Alignment.center : Alignment.topRight, width: '100%', height: '100%'),
              child: Padding(
                padding: EdgeInsets.only(top: small ? 0 : 2, right: small ? 0 : 4),
                child: Div(
                  style: .new(
                    height: diameter,
                    width: diameter,
                    alignment: .center,
                    borderRadius: const BorderRadius.all(.circular(999)),
                    bgColor: current ? tint : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${date.day}',
                      style: .new(
                        fontSize: small ? 14 : 16,
                        fontWeight: current || selected ? FontWeight.w600 : FontWeight.normal,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (items.isNotEmpty)
              if (small || limit == 0)
                Positioned(
                  bottom: 1,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Div(
                      style: .new(
                        width: 5,
                        height: 5,
                        borderRadius: const BorderRadius.all(.circular(999)),
                        bgColor: _color(items.first.work),
                      ),
                    ),
                  ),
                )
              else
                Positioned(
                  top: 29,
                  left: 2,
                  right: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in items.take(count)) _tag(item),
                      if (items.length > limit)
                        WinCommandButton(
                          height: 20,
                          onPressed: () => _select(date, mode: _View.agenda),
                          semanticLabel: '显示当天所有事件',
                          style: const Style(padding: EdgeInsets.zero),
                          child: _text('+${items.length - count}', 12),
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _text(String value, double size, {Color? color}) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      value,
      style: .new(fontSize: size, color: color ?? ink, maxLines: 1),
    ),
  );

  Widget _tag(AgendaEvent e) {
    final color = _color(e.work);
    return Padding(
      padding: const EdgeInsets.only(bottom: 1),
      child: WinCommandButton(
        height: 20,
        key: ValueKey('agenda-tag-${e.id}'),
        semanticLabel: e.summary,
        style: Style(
          padding: EdgeInsets.zero,
          alignment: Alignment.centerLeft,
          bgColor: e.allDay ? color : color.withValues(alpha: .14),
          onHover: Style(bgColor: e.allDay ? Color.lerp(color, ink, .12) : color.withValues(alpha: .32)),
        ),
        onPressed: () => _edit(event: e),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 4),
          child: Text(
            e.summary,
            style: .new(
              fontSize: 12,
              lineHeight: 1.25,
              color: e.allDay ? _on(color) : ink,
              maxLines: 1,
              textOverflow: .ellipsis,
            ),
          ),
        ),
      ),
    );
  }

  Widget _month() => LayoutBuilder(
    builder: (context, box) {
      final offset = (month.weekday - first) % 7;
      final days = DateTime(month.year, month.month + 1, 0).day;
      final rows = (offset + days + 6) ~/ 7;
      final brief = box.maxWidth < 490;
      final h = (box.maxHeight - 29 - rows + 1) / rows;
      final small = brief || h < 51 || MediaQuery.textScalerOf(context).scale(12) > 15;
      if (h < 22) return _list(monthly: true);
      return Column(
        children: [
          SizedBox(
            height: 28,
            child: WinUniformGrid(
              columns: 7,
              children: [
                for (int i = 0; i < 7; i++)
                  Div(
                    style: .new(alignment: small ? Alignment.center : Alignment.centerRight, width: '100%'),
                    child: Padding(
                      padding: EdgeInsets.only(right: small ? 0 : 9),
                      child: _text(ShellClock.days[(first + i - 1) % 7].substring(brief ? 2 : 0), 13, color: muted),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Div(
              style: .new(bgColor: line),
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: WinUniformGrid(
                  columns: 7,
                  spacing: 1,
                  children: [
                    for (int i = 0; i < rows * 7; i++)
                      _day(DateTime(month.year, month.month, 1 - offset + i), h, small),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _list({bool monthly = false, bool weekly = false, String? query}) {
    final search = query != null;
    final start = search
        ? DateTime(1)
        : monthly
        ? month
        : weekly
        ? week
        : chosen;
    final end = search
        ? DateTime(9999, 12, 31)
        : monthly
        ? DateTime(month.year, month.month + 1, 0)
        : weekly
        ? DateTime(week.year, week.month, week.day + 6)
        : chosen;
    final values = book.between(start, end, query: query ?? '').where((e) => calendars.contains(e.work)).toList();
    final label = search
        ? '搜索结果 (${values.length})'
        : monthly
        ? '${month.month}月日程'
        : weekly
        ? '${start.month}月${start.day}日 – ${end.month}月${end.day}日'
        : ShellClock.longDate(chosen);
    return Scroll(
      key: ValueKey((view, start, query)),
      primary: false,
      children: [
        VirtualPadding(
          padding: const .all(12),
          child: VirtualList.builder(
            itemCount: values.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: .new(fontSize: 19, fontWeight: .w600)),
                      if (values.isEmpty) ...[
                        const SizedBox(height: 26),
                        Text(search ? '未找到匹配的事件。' : '没有安排的事件。', style: .new(color: muted)),
                        if (!search)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: WinHyperlink('添加事件', onPressed: () => _edit()),
                          ),
                      ],
                    ],
                  ),
                );
              }
              final event = values[i - 1];
              final time = event.allDay
                  ? '全天'
                  : '${ShellClock.time(event.start, hour24: s.prefs.hour24)} – ${ShellClock.time(event.end, hour24: s.prefs.hour24)}';
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (start != end && (i == 1 || values[i - 2].day != event.day))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 14, 8, 4),
                      child: Text(
                        ShellClock.longDate(event.day),
                        style: .new(color: muted, fontWeight: .w600),
                      ),
                    ),
                  WinCommandButton(
                    key: ValueKey('agenda-event-${event.id}'),
                    style: const Style(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
                    onPressed: () => _edit(event: event),
                    child: Div(
                      style: .new(
                        padding: const .only(left: 14, right: 8, top: 5, bottom: 5),
                        width: '100%',
                        border: .only(borderLeft: .new(borderWidth: 4, borderColor: _color(event.work))),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.title,
                            style: .new(color: ink, fontSize: 17, fontWeight: .w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [time, if (event.place.isNotEmpty) event.place].join('  ·  '),
                            style: .new(color: muted, fontSize: 14),
                          ),
                          if (event.notes.isNotEmpty)
                            Text(
                              event.notes,
                              style: .new(color: muted, maxLines: 3, textOverflow: .ellipsis),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Div(
                    style: .new(bgColor: line),
                    child: const SizedBox(height: 1),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  /// 从 7:00 附近进入每周时间表。同一天重叠的预约按列排布，末尾超出午夜的部分裁到当天。
  Widget _week() => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 570 || box.maxHeight < 240 || MediaQuery.textScalerOf(context).scale(12) > 16) {
        return _list(weekly: true);
      }
      const hour = 48.0;
      final days = List.generate(7, (i) => DateTime(week.year, week.month, week.day + i));
      Widget column(DateTime day) {
        final entries = _events(day).where((e) => !e.allDay).toList();
        // 按实际绘制高度划分冲突组。短日程也有最小命中区，不同组之间归还整列宽度。
        final slots = <({double top, double height, int lane})>[];
        final lanes = <int>[];
        final ends = <double>[];
        void finishGroup() {
          while (lanes.length < slots.length) {
            lanes.add(ends.length);
          }
          ends.clear();
        }

        double bottom = 0;
        for (final item in entries) {
          final start = item.time!.inMinutes / 60 * hour;
          final top = math.min(start, 24 * hour - 22);
          final end = (start + item.length.inMinutes / 60 * hour).clamp(top + 22, 24 * hour);
          if (top >= bottom) finishGroup();
          var slot = ends.indexWhere((y) => y <= top);
          if (slot == -1) {
            slot = ends.length;
            ends.add(end);
          } else {
            ends[slot] = end;
          }
          bottom = math.max(bottom, end);
          slots.add((top: top, height: end - top, lane: slot));
        }
        finishGroup();
        return LayoutBuilder(
          builder: (context, limits) {
            return Stack(
              fit: StackFit.expand,
              children: [
                Div(
                  event: .new(
                    behavior: .opaque,
                    onTapUp: (e) => _edit(date: day, atHour: (e.localPosition.dy / hour).floor().clamp(0, 23)),
                  ),
                  child: Div(
                    style: .new(bgColor: day == chosen ? rail : surface),
                    child: Column(
                      children: [
                        for (int i = 0; i < 24; i++)
                          Div(
                            style: .new(
                              height: hour,
                              options: WinComponents.nativeLines,
                              border: .only(borderTop: .new(borderColor: line)),
                              width: '100%',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                for (final (i, e) in entries.indexed)
                  Positioned(
                    top: slots[i].top,
                    left: slots[i].lane * limits.maxWidth / lanes[i],
                    width: limits.maxWidth / lanes[i],
                    height: slots[i].height,
                    child: WinCommandButton(
                      key: ValueKey('appointment-${e.id}'),
                      style: Style(
                        padding: const EdgeInsets.all(4),
                        bgColor: _color(e.work).withValues(alpha: .32),
                        alignment: Alignment.topLeft,
                        onHover: Style(bgColor: _color(e.work).withValues(alpha: .56)),
                      ),
                      onPressed: () => _edit(event: e),
                      semanticLabel: e.summary,
                      tooltip: e.summary,
                      child: Text(
                        e.title,
                        style: .new(
                          fontSize: 13,
                          color: ink,
                          textOverflow: .ellipsis,
                          maxLines: slots[i].height >= 45 ? 2 : 1,
                        ),
                      ),
                    ),
                  ),
                if (day == today)
                  Positioned(
                    top: s.localNow.hour * hour + s.localNow.minute / 60 * hour,
                    left: 0,
                    right: 0,
                    child: IgnorePointer(
                      child: Div(
                        style: .new(bgColor: tint),
                        child: const SizedBox(height: 2),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      }

      return Column(
        children: [
          SizedBox(
            height: 68,
            child: Row(
              children: [
                const SizedBox(width: 54),
                for (final day in days)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        WinCommandButton(
                          height: 38,
                          onPressed: () => _select(day, mode: _View.agenda),
                          selected: chosen == day,
                          child: _text('${day.day} ${ShellClock.days[day.weekday - 1].substring(2)}', 15),
                        ),
                        if (_events(day).where((e) => e.allDay).firstOrNull case final item?) _tag(item),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Scroll(
              initialPixels: 48 * 7,
              key: _hours,
              children: [
                SizedBox(
                  height: 24 * hour,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 54,
                        child: Column(
                          children: [
                            for (int i = 0; i < 24; i++)
                              SizedBox(
                                height: hour,
                                child: Div(
                                  style: .new(alignment: .topCenter, width: '100%'),
                                  child: _text('${ShellClock.two(i)}:00', 12, color: muted),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Div(
                          style: .new(bgColor: line),
                          child: WinUniformGrid(columns: 7, spacing: 1, children: [for (final d in days) column(d)]),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );

  final _hours = GlobalKey<ScrollState>();

  @override
  Widget build(BuildContext context) {
    DesktopSession.of(context);
    return WinFluent(
      child: Focus(
        autofocus: true,
        focusNode: _focus,
        onKeyEvent: _keys,
        child: Div(
          style: .new(color: ink, fontSize: 14, lineHeight: 1.35),
          child: Div(
            style: .new(bgColor: surface),
            child: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 812;
                final short = box.maxWidth < 655 || MediaQuery.textScalerOf(context).scale(13) > 18;
                final visible = wide && navigation;
                return ListenableBuilder(
                  listenable: book,
                  builder: (context, _) {
                    Widget main() => Column(
                      children: [
                        SizedBox(height: 50, child: _toolbar(wide, short)),
                        Div(
                          style: .new(bgColor: line),
                          child: const SizedBox(height: 1, width: double.infinity),
                        ),
                        Expanded(
                          child: searching
                              ? ValueListenableBuilder(
                                  valueListenable: _query,
                                  builder: (context, value, _) => _list(query: value),
                                )
                              : switch (view) {
                                  _View.month => _month(),
                                  _View.week => _week(),
                                  _View.agenda => _list(),
                                },
                        ),
                        if (view == _View.month && !searching && box.maxHeight >= 288)
                          WinCommandButton(
                            height: 40,
                            onPressed: () => _select(chosen, mode: _View.agenda),
                            key: const ValueKey('agenda-selection'),
                            style: const Style(padding: EdgeInsets.symmetric(horizontal: 13)),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${chosen.month}月${chosen.day}日  ·  ${_events(chosen).firstOrNull?.title ?? '没有事件'}',
                                    style: .new(fontSize: 13, color: ink, maxLines: 1, textOverflow: .ellipsis),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const WinIcon(.right, size: 13),
                              ],
                            ),
                          ),
                      ],
                    );
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (visible) SizedBox(width: 252, child: _panel()),
                            Expanded(child: main()),
                          ],
                        ),
                        if (!wide && flyout) ...[
                          Div(
                            event: .new(behavior: .opaque, onTap: (_) => setState(() => flyout = false)),
                            child: const Div(style: .new(bgColor: .new(0x40000000))),
                          ),
                          Div(
                            style: .new(alignment: .centerLeft, width: '100%', height: '100%'),
                            child: SizedBox(width: 268, height: double.infinity, child: _panel()),
                          ),
                        ],
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
