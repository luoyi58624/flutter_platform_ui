part of 'index.dart';

class _WindowFrame extends StatefulWidget {
  const _WindowFrame({super.key, required this.window, required this.active, required this.hidden});
  final WinWindow window;
  final bool active;
  final bool hidden;

  @override
  State<_WindowFrame> createState() => _WindowFrameState();
}

class _WindowFrameState extends State<_WindowFrame> {
  final _focus = FocusScopeNode(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);
  WinWindow get window => widget.window;
  _RenderWindows get layer => window._owner._render!;

  @override
  void initState() {
    super.initState();
    if (widget.active) _restoreFocus();
  }

  @override
  void didUpdateWidget(_WindowFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) _restoreFocus();
  }

  void _restoreFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.active && !_focus.hasFocus) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final floating = window.placement == .floating;
    final inset = floating ? _grip : 0.0;
    return RepaintBoundary(
      child: Offstage(
        offstage: widget.hidden,
        child: TickerMode(
          enabled: !widget.hidden,
          child: FocusScope(
            node: _focus,
            canRequestFocus: !widget.hidden,
            descendantsAreFocusable: !widget.hidden,
            child: ElView(
              event: ElEvent(onPointerDown: (_) => window.activate()),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    left: inset,
                    top: inset,
                    right: inset,
                    bottom: inset,
                    child: ElView(
                      key: ValueKey('window-${window.id}'),
                      style: ElStyle(
                        bgColor: const Color(0xffffffff),
                        color: const Color(0xff242424),
                        border: ElBorder.all(
                          borderColor: widget.active ? const Color(0xff0078d7) : const Color(0xffaaaaaa),
                        ),
                        boxShadow: floating
                            ? const [BoxShadow(color: Color(0x55000000), blurRadius: 20, offset: Offset(0, 6))]
                            : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _titleBar(),
                          Expanded(child: RepaintBoundary(child: window.child)),
                        ],
                      ),
                    ),
                  ),
                  if (floating)
                    for (final edge in _Edge.values) _handle(edge),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _titleBar() => ElView(
    style: ElStyle(
      height: 32,
      fontFamily: 'Segoe UI',
      fontFamilyFallback: const ['Microsoft YaHei UI', 'Microsoft YaHei'],
      color: widget.active ? const Color(0xff242424) : const Color(0xff777777),
      fontSize: 12,
    ),
    child: Row(
      children: [
        Expanded(
          child: ElView(
            key: ValueKey('title-${window.id}'),
            event: _gesture(),
            style: const ElStyle(height: 32, alignment: .centerLeft, padding: EdgeInsets.symmetric(horizontal: 8)),
            child: Row(
              spacing: 6,
              children: [
                window.icon,
                Expanded(child: ElText(window.title, maxLines: 1, overflow: .ellipsis)),
              ],
            ),
          ),
        ),
        _action('最小化', 'M1 6h10', window.minimize),
        _action(
          window.maximized ? '还原' : '最大化',
          window.maximized ? 'M1.5 3.5h7v7h-7zM3.5 3V1.5h7v7H9' : 'M1.5 1.5h9v9h-9z',
          window.toggleMaximize,
        ),
        _action('关闭', 'M1 1l10 10M11 1L1 11', window.close),
      ],
    ),
  );

  Widget _action(String label, String path, VoidCallback action) => Semantics(
    label: label,
    button: true,
    child: ElView(
      event: ElEvent(onTap: (_) => action()),
      style: ElStyle(
        width: 42,
        height: 32,
        alignment: .center,
        onHover: label == '关闭'
            ? const ElStyle(bgColor: Color(0xffe81123), color: Color(0xffffffff))
            : const ElStyle(bgColor: Color(0xffe5e5e5)),
      ),
      child: ElIcon.svg('<svg viewBox="0 0 12 12"><path d="$path" fill="none" stroke="currentColor"/></svg>', size: 12),
    ),
  );

  Widget _handle(_Edge edge) => Positioned(
    left: edge.inset(edge.x),
    right: edge.inset(-edge.x),
    top: edge.inset(edge.y),
    bottom: edge.inset(-edge.y),
    width: edge.x == 0 ? null : _grip,
    height: edge.y == 0 ? null : _grip,
    child: ElView(key: ValueKey('resize-${window.id}-${edge.name}'), event: _gesture(edge)),
  );

  // 使用工作区坐标，始终相对按下时的矩形计算，避免窗口自身移动影响增量。
  Offset _down = Offset.zero;
  Rect _start = Rect.zero;
  Rect? _beforeDrag;
  WinPlacement _original = .floating;

  ElEvent _gesture([_Edge? edge]) => ElEvent(
    cursor: edge?.cursor,
    config: const ElEventConfig(dragStartDistance: 2),
    onDoubleTap: edge == null ? (_) => window.toggleMaximize() : null,
    onDragDown: (event) => _down = layer.globalToLocal(event.globalPosition),
    onDragStart: (event) {
      _beforeDrag = window._normal;
      _original = window.placement;
      _start = window.bounds;
      if (_original != .floating) {
        final normal = _fit(window._normal!, layer.size);
        final fraction = (_down.dx - _start.left) / _start.width;
        _start = Offset(_down.dx - fraction * normal.width, _start.top) & normal.size;
      }
      _drag(event, edge);
    },
    onDragUpdate: (event) => _drag(event, edge),
    onDragEnd: (event) {
      final snap = _drag(event, edge);
      layer.preview(null);
      if (snap != null) {
        window._normal = _beforeDrag;
        window.place(snap);
      }
      _beforeDrag = null;
    },
    onDragCancel: (_) {
      if (_beforeDrag == null) return;
      window._owner._render?.preview(null);
      window._normal = _beforeDrag;
      window.place(_original);
      _beforeDrag = null;
    },
  );

  WinPlacement? _drag(ElDragEventDetails event, _Edge? edge) {
    final point = layer.globalToLocal(event.globalPosition);
    final delta = point - _down;
    final area = layer.size;
    if (edge != null) {
      window.setBounds(edge.resize(_start, delta, area));
      return null;
    }
    window.setBounds(_fit(_start.shift(delta), area));
    final placement = _snapAt(point, area);
    layer.preview(placement);
    return placement;
  }
}

WinPlacement? _snapAt(Offset p, Size area) {
  if (area.width >= _minSize.width * 2 && (p.dx <= 10 || p.dx >= area.width - 10)) {
    final left = p.dx <= 10;
    if (area.height >= _minSize.height * 2) {
      if (p.dy <= 60) return left ? .topLeft : .topRight;
      if (p.dy >= area.height - 60) return left ? .bottomLeft : .bottomRight;
    }
    return left ? .left : .right;
  }
  return p.dy <= 8 ? .maximized : null;
}

enum _Edge {
  left(-1, 0, SystemMouseCursors.resizeLeftRight),
  right(1, 0, SystemMouseCursors.resizeLeftRight),
  top(0, -1, SystemMouseCursors.resizeUpDown),
  bottom(0, 1, SystemMouseCursors.resizeUpDown),
  topLeft(-1, -1, SystemMouseCursors.resizeUpLeftDownRight),
  bottomRight(1, 1, SystemMouseCursors.resizeUpLeftDownRight),
  topRight(1, -1, SystemMouseCursors.resizeUpRightDownLeft),
  bottomLeft(-1, 1, SystemMouseCursors.resizeUpRightDownLeft);

  const _Edge(this.x, this.y, this.cursor);
  final int x;
  final int y;
  final MouseCursor cursor;

  // -1 贴边，0 给角落留出热区，1 由对边定位。
  double? inset(int direction) => switch (direction) {
    -1 => 0,
    0 => _grip,
    _ => null,
  };

  Rect resize(Rect start, Offset delta, Size area) {
    final w = math.min(start.width, _minSize.width);
    final h = math.min(start.height, _minSize.height);
    return Rect.fromLTRB(
      x < 0 ? (start.left + delta.dx).clamp(0.0, start.right - w) : start.left,
      y < 0 ? (start.top + delta.dy).clamp(0.0, start.bottom - h) : start.top,
      x > 0 ? (start.right + delta.dx).clamp(start.left + w, area.width) : start.right,
      y > 0 ? (start.bottom + delta.dy).clamp(start.top + h, area.height) : start.bottom,
    );
  }
}
