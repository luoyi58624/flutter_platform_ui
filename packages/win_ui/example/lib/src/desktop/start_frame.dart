part of 'start.dart';

/// 边框只在松开时提交设置。拖动中不通知桌面和已打开的应用，也不重建菜单内容。
class const _StartFrame({required final StartLayout layout, required final Widget child}) extends StatefulWidget {
  @override
  State<_StartFrame> createState() => _StartFrameState();
}

class _StartFrameState extends State<_StartFrame> {
  StartLayout get layout => widget.layout;
  DesktopPreferences get prefs => layout.prefs;
  int? _pointer, _columns;
  double? _height;
  late Offset _origin;
  late double _beginHeight;
  late int _beginColumns;
  VoidCallback? _unlock;

  void _reset() {
    _unlock?.call();
    _unlock = null;
    if (_pointer != null) FocusManager.instance.removeEarlyKeyEventHandler(_escape);
    _pointer = _columns = null;
    _height = null;
  }

  @override
  void dispose() {
    _reset();
    super.dispose();
  }

  KeyEventResult _escape(KeyEvent event) {
    if (event is! KeyDownEvent || event.logicalKey != .escape || _pointer == null) return .ignored;
    setState(_reset);
    return .handled;
  }

  void _start(PointerEventDetails details) {
    final event = details.pointerEvent;
    if (event.buttons != kPrimaryButton || _pointer != null) return;
    _unlock = details.lockMouseDrag();
    _pointer = event.pointer;
    _origin = event.position;
    _beginColumns = layout.columns;
    _beginHeight = layout.size().height;
    FocusManager.instance.addEarlyKeyEventHandler(_escape);
  }

  void _move(PointerMoveEvent event, bool horizontal) {
    if (event.pointer != _pointer) return;
    // 面板自己也在移动；把起点和终点用同一帧的变换还原，兼容显示缩放与四边停靠。
    final box = context.findRenderObject()! as RenderBox;
    final delta = box.globalToLocal(event.position) - box.globalToLocal(_origin);
    if (horizontal) {
      final dx = prefs.taskbarEdge == .right ? -delta.dx : delta.dx;
      final count = (_beginColumns + (dx / StartLayout.stride).round()).clamp(1, layout.maxColumns);
      if (count != (_columns ?? _beginColumns)) setState(() => _columns = count);
    } else {
      final dy = prefs.taskbarEdge == .bottom ? -delta.dy : delta.dy;
      final h = layout.height((_beginHeight + dy).roundToDouble());
      if (h != (_height ?? _beginHeight)) setState(() => _height = h);
    }
  }

  void _finish(PointerEvent event) {
    if (event.pointer != _pointer) return;
    final height = _height, columns = _columns;
    setState(_reset);
    if (event is! PointerUpEvent || prefs.fullStart) return;
    if (columns != null && columns != _beginColumns) prefs.update((p) => p.startColumns = columns);
    if (height != null && height != _beginHeight) prefs.update((p) => p.startHeight = height);
  }

  Widget _handle({required bool horizontal}) => Div(
    event: .new(cursor: horizontal ? SystemMouseCursors.resizeLeftRight : SystemMouseCursors.resizeUpDown),
    child: Div(
      key: ValueKey(horizontal ? 'start-width' : 'start-height'),
      style: .new(width: '100%', height: '100%'),
      event: .new(
        behavior: .opaque,
        onPointerDown: _start,
        onPointerMove: (e) => _move(e.pointerEvent as PointerMoveEvent, horizontal),
        onPointerUp: (e) => _finish(e.pointerEvent),
        onPointerCancel: _finish,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final size = layout.size(groups: _columns, requestedHeight: _height);
    final right = prefs.taskbarEdge == .right;
    final bottom = prefs.taskbarEdge == .bottom;
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          if (prefs.fullStart && prefs.transparency) DesktopWallpaper(preferences: prefs),
          widget.child,
          if (!prefs.fullStart && layout.maxColumns > 1)
            Positioned(
              left: right ? 0 : null,
              right: right ? null : 0,
              top: 0,
              bottom: 0,
              width: 5,
              child: _handle(horizontal: true),
            ),
          if (!prefs.fullStart && layout.area.height > 288)
            Positioned(
              left: 0,
              right: 0,
              top: bottom ? 0 : null,
              bottom: bottom ? null : 0,
              height: 5,
              child: _handle(horizontal: false),
            ),
        ],
      ),
    );
  }
}
