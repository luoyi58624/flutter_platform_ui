part of 'calendar.dart';

/// 有方向的日期范围。只读取传入日期的年月日，不按瞬时时区换算。
/// [anchor] 是固定端，[extent] 是活动端；[start] 与 [end] 始终按时间排列，含两端。
@immutable
class WinDateRange {
  WinDateRange(DateTime anchor, DateTime extent)
    : anchor = DateTime(anchor.year, anchor.month, anchor.day),
      extent = DateTime(extent.year, extent.month, extent.day);

  final DateTime anchor, extent;
  DateTime get start => anchor.isBefore(extent) ? anchor : extent;
  DateTime get end => anchor.isBefore(extent) ? extent : anchor;

  /// 按日历日计数；夏令时切换不能让一天变成零天。
  int get days =>
      DateTime.utc(end.year, end.month, end.day).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      1;

  @override
  bool operator ==(Object other) => other is WinDateRange && other.anchor == anchor && other.extent == extent;
  @override
  int get hashCode => Object.hash(anchor, extent);
}

/// 可连续选择多天的 Windows 月历。单击选择一天，Shift+单击、Shift+移动键扩展；
/// 鼠标或笔拖动只预览，释放才提交，Esc 取消。翻页不隐式改写选择。
class WinRangeCalendar extends WinCalendar {
  WinRangeCalendar({
    super.key,
    required this.selection,
    required this.onRangeChanged,
    this.maxDays,
    super.today,
    super.min,
    super.max,
    super.autofocus,
    super.focusNode,
    super.onMonthChanged,
    super.hasEvent,
    super.firstWeekday,
    super.rowHeight,
    super.foreground,
    super.accent,
  }) : assert(maxDays == null || maxDays > 0),
       super(value: selection.extent, onChanged: (day) => onRangeChanged(.new(day, day)));

  /// 由外部持有的完整选择，方向用于连续按 Shift 时保留原锚点。
  final WinDateRange selection;
  final ValueChanged<WinDateRange> onRangeChanged;

  /// 一次最多选择的天数，包含起止日期。未设置时仅按 [min] 和 [max] 截断。
  final int? maxDays;

  @override
  State<WinCalendar> createState() => _IntervalState();
}

class _IntervalState extends _CalendarState {
  WinRangeCalendar get _field => widget as WinRangeCalendar;
  int? _pointer;
  Offset _origin = .zero;
  DateTime? _anchor;
  WinDateRange? _draft;
  VoidCallback? _unlock;

  @override
  WinDateRange get _selection => _draft ?? _field.selection;

  @override
  void didUpdateWidget(WinCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget as WinRangeCalendar;
    if (before.selection != _field.selection ||
        before.firstWeekday != widget.firstWeekday ||
        before.min != widget.min ||
        before.max != widget.max ||
        before.maxDays != _field.maxDays ||
        before.rowHeight != widget.rowHeight) {
      _reset();
    }
  }

  void _reset() {
    _unlock?.call();
    _unlock = null;
    _pointer = null;
    _anchor = null;
    _draft = null;
  }

  WinDateRange _range(DateTime anchor, DateTime extent) {
    final result = WinDateRange(_limit(anchor), _limit(extent));
    final limit = _field.maxDays;
    if (limit == null || result.days <= limit) return result;
    final first = result.anchor;
    final delta = first.isBefore(result.extent) ? limit - 1 : 1 - limit;
    return .new(first, DateTime(first.year, first.month, first.day + delta));
  }

  void _commit(WinDateRange next) {
    _reset();
    focus.requestFocus();
    _show(next.extent);
    if (next != _field.selection) _field.onRangeChanged(next);
  }

  @override
  void _choose(DateTime target) {
    if (_level != .day) {
      super._choose(target);
      return;
    }
    final anchor = HardwareKeyboard.instance.isShiftPressed ? _field.selection.anchor : target;
    _commit(_range(anchor, target));
  }

  @override
  KeyEventResult _keys(FocusNode node, KeyEvent event) {
    if (_pointer == null) return super._keys(node, event);
    if (event.logicalKey == .escape && event is KeyDownEvent) setState(_reset);
    return .handled;
  }

  /// 以日期网格为唯一的指针坐标系，反向和 RTL 不依赖单元重建顺序。
  @override
  Widget _grid(Widget days) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      final rtl = Directionality.of(context) == TextDirection.rtl;
      DateTime? hit(Offset local) {
        if (local.dx < 0 || local.dx >= width || local.dy < 0 || local.dy >= widget.rowHeight * 6) return null;
        final row = (local.dy / widget.rowHeight).floor();
        final col = (local.dx * 7 / width).floor().clamp(0, 6);
        return _days[row * 7 + (rtl ? 6 - col : col)].date;
      }

      void begin(PointerEventDetails e) {
        if (_pointer != null || e.buttons != kPrimaryButton) return;
        final kind = e.pointerEvent.kind;
        if (kind != .mouse && kind != .stylus) return;
        final date = hit(e.localPosition);
        if (date == null || date != _limit(date)) return;
        _pointer = e.pointer;
        _origin = e.localPosition;
        _anchor = HardwareKeyboard.instance.isShiftPressed ? _field.selection.anchor : date;
        focus.requestFocus();
      }

      void move(PointerEventDetails e) {
        if (e.pointer != _pointer || e.buttons != kPrimaryButton) return;
        if (_draft == null && (e.localPosition - _origin).distanceSquared < 16) return;
        final target = hit(e.localPosition);
        if (target == null || target == _draft?.extent) return;
        if (_draft == null) _unlock = e.lockMouseDrag();
        final range = _range(_anchor!, target);
        if (range != _draft) setState(() => _draft = range);
      }

      void end(PointerEventDetails e) {
        if (e.pointer != _pointer) return;
        if (_draft == null) {
          _reset();
          return;
        }
        final hitDay = hit(e.localPosition);
        if (hitDay == null) {
          setState(_reset);
          return;
        }
        _commit(_range(_anchor!, hitDay));
      }

      return Div(
        event: .new(
          behavior: .opaque,
          onPointerDown: begin,
          onPointerMove: move,
          onPointerUp: end,
          onPointerCancel: (e) {
            if (e.pointer == _pointer && mounted) setState(_reset);
          },
        ),
        child: days,
      );
    },
  );
}
