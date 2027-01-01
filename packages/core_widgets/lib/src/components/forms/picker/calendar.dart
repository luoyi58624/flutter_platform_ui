import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/widgets.dart';
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, KeyRepeatEvent;

/// 确认式日期选择器的月历。浏览游标不修改草稿；只有激活日期时才通知 [onSelect]。
/// 日期均为本地零点。子类只负责标题和格子的外观。
abstract class const Calendar({
  super.key,
  required final DateTime first,
  required final DateTime last,
  required final DateTime selected,
  required final ValueChanged<DateTime> onSelect,

  /// 周日为 0，周一为 1。
  final int weekStart = 0,

  /// 与星期栏对齐的月视图留白。
  final EdgeInsetsGeometry monthPadding = EdgeInsets.zero,

  /// 年份网格的行高，同时用于键盘导航时显露当前行。
  final double yearHeight = 48,
}) extends StatefulWidget {
  /// 月份标题与星期栏。翻月回调为 null 时表示该方向已到边界。
  @protected
  Widget buildHeader(
    BuildContext context,
    DateTime cursor, {
    required bool years,
    required VoidCallback toggleYears,
    required VoidCallback? previous,
    required VoidCallback? next,
  });

  /// 日期或年份。禁用的格子没有 [activate]，键盘焦点与选中值相互独立。
  @protected
  Widget buildCell(DateTime date, {required bool year, required bool focused, required VoidCallback? activate});

  @override
  State<Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<Calendar> {
  double get _row => widget.yearHeight;
  final _grid = FocusNode(debugLabel: 'Calendar.grid');
  final _active = GlobalKey();
  late DateTime _cursor = widget.selected;
  late PageDriver _pages = .new(initialPage: _page(_cursor), keepPage: false);
  GlobalKey<ScrollState>? _years;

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
      if (!mounted || !_grid.hasPrimaryFocus || _active.currentContext == null) return;
      final cell = _active.currentContext!.findRenderObject();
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

  /// 只有日期从外部改变时才定位，用户自己选日后不打断网格的键盘焦点。
  @override
  void didUpdateWidget(Calendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.first != oldWidget.first ||
        widget.last != oldWidget.last ||
        widget.selected != oldWidget.selected && widget.selected != _cursor) {
      _cursor = widget.selected;
      _showMonth();
    }
  }

  void _showMonth() {
    _years = null;
    _pages.dispose();
    _pages = .new(initialPage: _page(_cursor), keepPage: false);
    _reveal();
  }

  void _toggleYears() {
    if (_years == null) {
      setState(() => _years = .new());
      _reveal();
    } else {
      setState(_showMonth);
    }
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
    final page = switch (key) {
      .pageDown => 1,
      .pageUp => -1,
      _ => 0,
    };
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

  void _turn(int step) => _pages.animateToPage(_page(_cursor) + step, duration: const .new(milliseconds: 200));

  @override
  Widget build(BuildContext context) {
    final years = _years;
    final page = _page(_cursor);
    return Column(
      children: [
        widget.buildHeader(
          context,
          _cursor,
          years: years != null,
          toggleYears: _toggleYears,
          previous: page == 0 ? null : () => _turn(-1),
          next: page == _lastPage ? null : () => _turn(1),
        ),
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
                    key: ObjectKey(_pages),
                    controller: _pages,
                    onPageChanged: _pageChanged,
                    itemCount: _lastPage + 1,
                    itemBuilder: (_, index) => _days(_month(index)),
                  )
                : Scroll(
                    primary: false,
                    key: years,
                    keepOffset: false,
                    initialPixels: (_rowTop(_cursor.year) - 2 * _row).clamp(0, double.infinity),
                    children: [
                      VirtualGrid.builder(
                        crossAxisCount: 3,
                        mainAxisExtent: _row,
                        itemCount: _yearCount,
                        itemBuilder: (_, index) => _cell(.new(_firstYear + index), year: true),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _days(DateTime month) {
    final start = 1 - (month.weekday - widget.weekStart) % 7;
    final count = DateTime(month.year, month.month + 1, 0).day;
    return Padding(
      padding: widget.monthPadding,
      child: Column(
        children: [
          for (var i = start; i < start + 42; i += 7)
            Expanded(
              child: Row(
                children: [
                  for (var n = i; n < i + 7; n++)
                    Expanded(
                      child: n < 1 || n > count ? const SizedBox.shrink() : _cell(.new(month.year, month.month, n)),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(DateTime date, {bool year = false}) {
    // 保留格子所属的月页或年份网格。旧年份的二次激活不能穿透为日期提交。
    final view = _years ?? _pages;
    void activate() {
      if (!mounted || !identical(_years ?? _pages, view)) return;
      if (year || _page(date) == _page(_cursor)) _activate(year ? _inMonth(date.year, _cursor.month) : date);
    }

    final active = year ? date.year == _cursor.year : date == _cursor;
    final enabled = year ? date.year >= widget.first.year && date.year <= widget.last.year : date == _bound(date);
    return Center(
      key: active ? _active : null,
      child: widget.buildCell(
        date,
        year: year,
        focused: active && _grid.hasPrimaryFocus,
        activate: enabled ? activate : null,
      ),
    );
  }
}
