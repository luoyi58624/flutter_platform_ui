part of 'date_picker.dart';

/// 草稿只在激活某一天时更新。翻月、切年、键盘游标都由同一份浏览位置驱动。
class _Calendar extends StatefulWidget {
  const _Calendar({
    super.key,
    required this.first,
    required this.last,
    required this.selected,
    required this.onSelect,
    required this.labels,
    required this.ink,
    required this.accent,
    required this.onAccent,
    required this.shade,
  });

  final DateTime first, last, selected;
  final ValueChanged<DateTime> onSelect;
  final material.MaterialLocalizations? labels;
  final Color ink, accent, onAccent, shade;

  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  static const _row = 48.0;
  final _grid = FocusNode(debugLabel: 'M2DatePicker.grid');
  final _today = DatePicker.day(DateTime.now());
  late DateTime _cursor = widget.selected;
  late PageDriver _pages = .new(initialPage: _page(_cursor), keepPage: false);
  GlobalKey<ScrollState>? _years;
  BuildContext? _active;

  int _page(DateTime day) => (day.year - widget.first.year) * 12 + day.month - widget.first.month;
  int get _lastPage => _page(widget.last);
  DateTime _month(int page) => .new(widget.first.year, widget.first.month + page);
  DateTime _bound(DateTime day) => day.isBefore(widget.first)
      ? widget.first
      : day.isAfter(widget.last)
      ? widget.last
      : day;

  /// 用日历分量而不是 24 小时偏移，避免夏令时和闰日引起跨月偏差。
  DateTime _inMonth(int year, int month) =>
      _bound(.new(year, month, _cursor.day.clamp(1, DateTime(year, month + 1, 0).day)));

  /// 不足六行时前后补齐禁用年份，保证小范围选择器的选中年份仍在屏内。
  int get _yearCount => (widget.last.year - widget.first.year + 1).clamp(18, 1 << 30);
  int get _firstYear => widget.first.year - (_yearCount - (widget.last.year - widget.first.year + 1)) ~/ 2;
  double _rowTop(int year) => (year - _firstYear) ~/ 3 * _row;

  @override
  void dispose() {
    _grid.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 旋转后即使游标没动，外层键盘避让视口也可能已经缩短。
    MediaQuery.sizeOf(context);
    MediaQuery.viewInsetsOf(context);
    _reveal();
  }

  /// 仅在键盘导航或视口变更时显露当前格，不抢用户的手动滚动和横向分页。
  void _reveal() {
    if (!_grid.hasPrimaryFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_grid.hasPrimaryFocus || _active?.mounted != true) return;
      final cell = _active!.findRenderObject();
      if (cell == null || !cell.attached) return;
      context.findRenderObject()?.showOnScreen(descendant: cell, rect: cell.paintBounds.inflate(2));
    });
  }

  void _setCursor(DateTime date) {
    if (_cursor == date) return;
    setState(() => _cursor = date);
    _reveal();
  }

  void _pageChanged(int index) {
    if (index == _page(_cursor)) return;
    final month = _month(index);
    _setCursor(_inMonth(month.year, month.month));
  }

  void _toggleYears() {
    setState(() {
      if (_years == null) {
        _years = .new();
      } else {
        _years = null;
        _pages.dispose();
        _pages = .new(initialPage: _page(_cursor), keepPage: false);
      }
    });
    _reveal();
  }

  void _activate(DateTime day) {
    _setCursor(day);
    if (_years != null) {
      _toggleYears();
    } else {
      widget.onSelect(day);
    }
  }

  /// 网格只有一个 Tab 落点。方向键移动焦点，Enter / 空格选定，最终提交仍交给对话框。
  KeyEventResult _key(FocusNode _, KeyEvent event) {
    final mods = HardwareKeyboard.instance;
    if (event is! KeyDownEvent && event is! KeyRepeatEvent ||
        mods.isControlPressed ||
        mods.isAltPressed ||
        mods.isMetaPressed) {
      return .ignored;
    }
    final key = event.logicalKey;
    if (key == .enter || key == .numpadEnter || key == .space) {
      if (event is KeyDownEvent) _activate(_cursor);
      return .handled;
    }
    final years = _years;
    final step = Directionality.of(context) == .rtl ? -1 : 1;
    final row = years == null ? 7 : 3;
    final delta = switch (key) {
      .arrowLeft => -step,
      .arrowRight => step,
      .arrowUp => -row,
      .arrowDown => row,
      _ => 0,
    };
    final page = key == .pageDown
        ? 1
        : key == .pageUp
        ? -1
        : 0;
    if (delta == 0 && page == 0 && key != .home && key != .end) return .ignored;

    final date = _cursor;
    if (years != null) {
      final year = key == .home
          ? widget.first.year
          : key == .end
          ? widget.last.year
          : date.year + delta + 15 * page;
      _setCursor(_inMonth(year, date.month));
      if (years.currentState case final state?) {
        final top = _rowTop(_cursor.year);
        final end = top + _row - state.viewportDimension;
        if (top < state.offset) state.jumpTo(top);
        if (end > state.offset) state.jumpTo(end);
      }
    } else {
      final target = page != 0
          ? _inMonth(date.year, date.month + page)
          : _bound(
              key == .home
                  ? .new(date.year, date.month)
                  : key == .end
                  ? .new(date.year, date.month + 1, 0)
                  : .new(date.year, date.month, date.day + delta),
            );
      _setCursor(target);
      if (_page(date) != _page(target)) _pages.jumpToPage(_page(target));
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 340,
    child: LayoutBuilder(
      builder: (context, box) {
        final cell = (box.maxWidth - 16) / 7;
        final maxScale = ((cell - 4) / 28).clamp(1.0, 1.5);
        final labels = widget.labels;
        final scale = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: maxScale).scale(14) / 14;
        final zh = Localizations.localeOf(context).languageCode == 'zh';
        final compact = labels == null || box.maxWidth - 152 < (zh ? 72 : 126) * scale;
        final month = compact
            ? '${_cursor.year}-${_cursor.month.toString().padLeft(2, '0')}'
            : labels.formatMonthYear(_cursor);
        final years = _years;
        return MediaQuery.withClampedTextScaling(
          maxScaleFactor: maxScale,
          child: Div(
            style: .new(direction: Directionality.of(context), color: widget.ink, userSelect: .none),
            child: Column(
              children: [
                _toolbar(month),
                if (years == null) _weekdays(),
                Expanded(
                  child: Focus(
                    focusNode: _grid,
                    onKeyEvent: _key,
                    onFocusChange: (_) {
                      setState(() {});
                      _reveal();
                    },
                    child: years == null
                        ? PageView.builder(
                            controller: _pages,
                            onPageChanged: _pageChanged,
                            itemCount: _lastPage + 1,
                            itemBuilder: (_, index) => _days(_month(index), cell.clamp(0.0, 36.0)),
                          )
                        : Scroll(
                            primary: false,
                            initialPixels: (_rowTop(_cursor.year) - 2 * _row).clamp(0, double.infinity),
                            keepOffset: false,
                            key: years,
                            children: [
                              VirtualGrid.builder(
                                crossAxisCount: 3,
                                mainAxisExtent: _row,
                                itemCount: _yearCount,
                                itemBuilder: (_, index) =>
                                    _year(_firstYear + index, (box.maxWidth / 3 - 8).clamp(0, 72)),
                              ),
                            ],
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Widget _toolbar(String month) {
    final labels = widget.labels;
    final current = _page(_cursor);
    final expanded = _years != null;
    final secondary = widget.ink.withValues(alpha: .65);
    return SizedBox(
      height: 56,
      child: Padding(
        padding: const .symmetric(horizontal: 8),
        child: Row(
          children: [
            Expanded(
              child: Button(
                style: .new(
                  height: 48,
                  alignment: .centerStart,
                  padding: const .symmetric(horizontal: 16),
                  cursor: SystemMouseCursors.click,
                  borderRadius: .circular(4),
                  onHover: .new(bgColor: widget.ink.withValues(alpha: .04)),
                  onTap: .new(bgColor: widget.ink.withValues(alpha: .12)),
                  onFocusVisible: .new(bgColor: widget.ink.withValues(alpha: .10)),
                ),
                expanded: expanded,
                onTap: (_) => _toggleYears(),
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    Flexible(
                      child: FittedBox(
                        fit: .scaleDown,
                        child: Text(month, style: const .new(fontSize: 14, fontWeight: .w500, maxLines: 1)),
                      ),
                    ),
                    Icon(expanded ? material.Icons.arrow_drop_up : material.Icons.arrow_drop_down, color: secondary),
                  ],
                ),
              ),
            ),
            if (!expanded)
              for (final prev in [true, false])
                M2IconButton(
                  style: .new(iconColor: secondary),
                  tooltip: prev
                      ? labels?.previousMonthTooltip ?? 'Previous month'
                      : labels?.nextMonthTooltip ?? 'Next month',
                  icon: prev ? material.Icons.chevron_left : material.Icons.chevron_right,
                  disabled: current == (prev ? 0 : _lastPage),
                  onTap: (_) =>
                      _pages.animateToPage(current + (prev ? -1 : 1), duration: const .new(milliseconds: 200)),
                ),
          ],
        ),
      ),
    );
  }

  int get _start => widget.labels?.firstDayOfWeekIndex ?? 0;

  Widget _weekdays() {
    final names = widget.labels?.narrowWeekdays ?? const ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    return SizedBox(
      height: 32,
      child: Padding(
        padding: const .symmetric(horizontal: 8),
        child: Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    names[(i + _start) % 7],
                    style: .new(fontSize: 12, fontWeight: .w500, color: widget.ink.withValues(alpha: .65)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _days(DateTime month, double diameter) {
    final offset = (month.weekday - _start) % 7;
    final count = DateTime(month.year, month.month + 1, 0).day;
    return Padding(
      padding: const .symmetric(horizontal: 8),
      child: Column(
        children: [
          for (var i = 1 - offset; i <= 42 - offset; i += 7)
            Expanded(
              child: Row(
                children: [
                  for (var n = i; n < i + 7; n++)
                    Expanded(
                      child: n < 1 || n > count
                          ? const SizedBox.shrink()
                          : _day(.new(month.year, month.month, n), diameter),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _day(DateTime day, double diameter) => _cell(
    widget.labels?.formatDecimal(day.day) ?? day.day.toString(),
    label: widget.labels?.formatFullDate(day) ?? day.toIso8601String().split('T').first,
    width: diameter,
    current: day == _today,
    active: day == _cursor,
    selected: day == widget.selected,
    activate: day == _bound(day) ? () => _activate(day) : null,
  );

  Widget _year(int year, double width) {
    final label = widget.labels?.formatYear(.new(year)) ?? year.toString();
    return _cell(
      label,
      label: label,
      width: width,
      current: year == _today.year,
      active: year == _cursor.year,
      selected: year == widget.selected.year,
      activate: year < widget.first.year || year > widget.last.year
          ? null
          : () => _activate(_inMonth(year, _cursor.month)),
    );
  }

  Widget _cell(
    String text, {
    required String label,
    required double width,
    required bool current,
    required bool active,
    required bool selected,
    required VoidCallback? activate,
  }) {
    final enabled = activate != null;
    final focused = active && _grid.hasPrimaryFocus;
    final ink = !enabled
        ? widget.ink.withValues(alpha: .38)
        : selected
        ? widget.onAccent
        : current
        ? widget.accent
        : widget.ink;
    Color overlay(double alpha) => selected
        ? Color.alphaBlend(widget.shade.withValues(alpha: alpha), widget.accent)
        : ink.withValues(alpha: alpha);
    final cell = Div(
      style: .new(
        width: width,
        height: width.clamp(0, 36),
        alignment: .center,
        borderRadius: .circular(18),
        cursor: enabled ? SystemMouseCursors.click : null,
        bgColor: selected
            ? widget.accent
            : focused
            ? overlay(.1)
            : null,
        outline: focused || current && enabled && !selected
            ? .new(outlineColor: ink, outlineOffset: -1, outlineWidth: focused ? 2 : 1)
            : null,
        onHover: enabled ? .new(bgColor: overlay(.08)) : null,
        onTap: enabled ? .new(bgColor: overlay(.12)) : null,
      ),
      event: activate == null ? null : .new(onTap: (_) => activate()),
      semantics: .new(
        container: true,
        properties: .new(
          focused: enabled ? focused : null,
          label: label,
          button: true,
          selected: selected,
          enabled: enabled,
          onTap: activate,
        ),
      ),
      child: ExcludeSemantics(
        child: Text(
          text,
          style: .new(fontSize: _years == null ? 14 : 16, color: ink, maxLines: 1),
        ),
      ),
    );
    return Center(
      child: active
          ? Builder(
              builder: (context) {
                _active = context;
                return cell;
              },
            )
          : cell,
    );
  }
}
