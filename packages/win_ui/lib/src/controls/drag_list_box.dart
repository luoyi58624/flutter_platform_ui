part of 'list_box.dart';

/// Windows 可拖动的单选列表框。鼠标主键拖动插入行，靠近上下边缘自动滚动，
/// Esc 或移出视口释放取消。键盘可用 Alt+↑ / Alt+↓ 移动当前行。
///
/// [onReorder] 给出业务值与移除原行后应插入的最终下标，调用方负责提交新列表。
/// 传 null 可锁定顺序而保留选择。禁用行不能作为拖动源。长列表可使用 [WinListSource]。
class WinDragListBox<T extends Object> extends WinListBox<T> {
  const WinDragListBox({
    super.key,
    required super.options,
    required super.selected,
    required super.onChanged,
    required this.onReorder,
    super.onActivate,
    super.autofocus,
    super.focusNode,
    super.rowHeight,
    super.semanticLabel,
  });

  final void Function(T value, int index)? onReorder;

  @override
  State<WinListBox<T>> createState() => _DragListState<T>();
}

/// 只有视口接收拖动，行移出回收区后仍然能继续；预览不修改选项或重建行。
class _DragListState<T extends Object> extends _ListBoxState<T> with SingleTickerProviderStateMixin {
  final _indicator = ValueNotifier<double?>(null);
  Ticker? _ticker;
  Duration _last = .zero;
  double _speed = 0;
  int? _pointer;
  int _from = -1, _to = -1;
  T? _value;
  Offset _origin = .zero, _position = .zero;
  Size _viewport = .zero;
  bool _moving = false;
  VoidCallback? _unlock;

  WinDragListBox<T> get _box => widget as WinDragListBox<T>;
  bool get _canMove => _enabled && _box.onReorder != null && _items.length > 1;

  @override
  void Function(int, int)? get _moveRow => _canMove ? _move : null;

  @override
  void didUpdateWidget(WinListBox<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pointer != null && (!_valid || oldWidget.rowHeight != widget.rowHeight)) _cancel();
  }

  bool get _valid =>
      _canMove && _from >= 0 && _from < _items.length && _items[_from].value == _value && !_items[_from].disabled;

  @override
  void _focusChanged(bool value) {
    if (!value) _cancel();
    super._focusChanged(value);
  }

  @override
  void dispose() {
    _cancel();
    _ticker?.dispose();
    _indicator.dispose();
    super.dispose();
  }

  void _move(int from, int to) {
    if (!_canMove || from == to || from < 0 || from >= _items.length || to < 0 || to >= _items.length) return;
    final item = _items[from];
    if (item.disabled) return;
    if (_cursor != from || !widget.selected.contains(item.value)) {
      _focus.requestFocus();
      _select(from);
    }
    _box.onReorder!(item.value, to);
  }

  @override
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    if (_moving) {
      if (event.logicalKey == .escape) {
        _cancel();
        return .handled;
      }
      return .ignored;
    }
    final keys = HardwareKeyboard.instance;
    if (_canMove && keys.isAltPressed && !keys.isControlPressed && !keys.isMetaPressed && !keys.isShiftPressed) {
      final step = switch (event.logicalKey) {
        .arrowUp => -1,
        .arrowDown => 1,
        _ => 0,
      };
      if (step != 0) {
        _move(_cursor, _cursor + step);
        return .handled;
      }
    }
    return super._key(node, event);
  }

  void _down(PointerEventDetails e) {
    if (_pointer != null || e.buttons != kPrimaryButton || !_canMove || _scroll.currentState == null) return;
    final kind = e.pointerEvent.kind;
    if (kind != .mouse && kind != .stylus) return;
    final index = ((_scroll.currentState!.offset + e.localPosition.dy) / _height).floor();
    if (index < 0 || index >= _items.length) return;
    final item = _items[index];
    if (item.disabled) return;
    _pointer = e.pointer;
    _origin = e.localPosition;
    _from = index;
    _value = item.value;
  }

  void _drag(PointerEventDetails e) {
    if (_pointer != e.pointer) return;
    if (e.buttons != kPrimaryButton) return _cancel();
    _position = e.localPosition;
    if (!_moving) {
      if ((_position - _origin).distanceSquared < 16) return;
      if (!_valid) return _cancel();
      _unlock = e.lockMouseDrag();
      _moving = true;
      _focus.requestFocus();
      _select(_from);
      _scroll.currentState?.offsetListenable.addListener(_track);
    }
    _track();
  }

  /// 插入线先按原列表的行边界定位，回调再扣掉移出的源行。
  void _track() {
    if (!_moving || _scroll.currentState == null) return;
    if (!_viewport.contains(_position)) {
      _to = -1;
      _indicator.value = null;
      _auto(0);
      return;
    }
    final p = _scroll.currentState!;
    final y = _position.dy, h = _viewport.height;
    final gap = ((p.offset + y) / _height).round().clamp(0, _items.length);
    _to = gap > _from ? gap - 1 : gap;
    _indicator.value = _from == _to ? null : gap * _height - p.offset;
    final edge = math.min(_height, h / 3);
    if (y < edge && p.offset > 0) {
      _auto((y - edge) * 16);
    } else if (y > h - edge && p.offset < p.maxScrollExtent) {
      _auto((y - h + edge) * 16);
    } else {
      _auto(0);
    }
  }

  /// 离开边缘或到达端点即停，不给普通列表分配时钟。
  void _auto(double speed) {
    if (_speed == speed) return;
    _speed = speed;
    if (speed == 0) {
      _ticker?.stop();
      return;
    }
    final ticker = _ticker ??= createTicker(_tick);
    if (!ticker.isActive) {
      _last = .zero;
      ticker.start();
    }
  }

  void _tick(Duration elapsed) {
    if (!_moving || _scroll.currentState == null) return _cancel();
    final dt = math.min(.05, (elapsed - _last).inMicroseconds / Duration.microsecondsPerSecond);
    _last = elapsed;
    final p = _scroll.currentState!;
    p.jumpTo((p.offset + dt * _speed).clamp(0, p.maxScrollExtent));
  }

  void _up(PointerEventDetails e) {
    if (_pointer != e.pointer) return;
    if (!_moving || !_valid) return _cancel();
    _position = e.localPosition;
    _track();
    final from = _from, to = _to;
    _cancel();
    _move(from, to);
  }

  void _cancel() {
    _unlock?.call();
    _unlock = null;
    if (_moving) _scroll.currentState?.offsetListenable.removeListener(_track);
    _auto(0);
    _moving = false;
    _value = null;
    _pointer = null;
    _indicator.value = null;
  }

  @override
  Widget _linear(ControlSkin s) {
    final list = super._linear(s);
    final scale = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, box) {
        _viewport = box.biggest;
        return Div(
          event: .new(
            behavior: .opaque,
            onPointerDown: _down,
            onPointerMove: _drag,
            onPointerUp: _up,
            onPointerCancel: (e) {
              if (e.pointer == _pointer) _cancel();
            },
          ),
          child: CustomPaint(
            foregroundPainter: _InsertionLine(_indicator, s.contrast ? s.ink : s.accent, scale),
            child: list,
          ),
        );
      },
    );
  }
}

class _InsertionLine extends CustomPainter {
  _InsertionLine(this.position, this.color, this.scale) : super(repaint: position);
  final ValueNotifier<double?> position;
  final Color color;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final offset = position.value;
    if (offset == null || size.isEmpty) return;
    final thickness = math.min(size.height, 2 / scale);
    final top = (((offset * scale).round() - 1) / scale).clamp(0.0, size.height - thickness);
    final ink = Paint()
      ..color = color
      ..isAntiAlias = false;
    canvas.drawRect(Rect.fromLTWH(0, top, size.width, thickness), ink);
    final cap = math.min(size.width / 2, 3 / scale);
    final y1 = math.max(0.0, top - cap), y2 = math.min(size.height, top + thickness + cap);
    canvas.drawRect(Rect.fromLTRB(0, y1, cap, y2), ink);
    canvas.drawRect(Rect.fromLTRB(size.width - cap, y1, size.width, y2), ink);
  }

  @override
  bool shouldRepaint(_InsertionLine old) => position != old.position || color != old.color || scale != old.scale;
}
