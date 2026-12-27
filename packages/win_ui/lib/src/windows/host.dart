part of 'window.dart';

/// 仅改变宿主的绘制，不操作窗口管理器。松开按键、鼠标移出时将 [WinWindowHost.peek] 设回 null。
final class WinWindowPeek {
  /// 临时透过所有可见窗口查看桌面，保留窗口轮廓。
  const WinWindowPeek.desktop() : target = null;

  /// 单独预览指定窗口，包括最小化窗口。不会还原、切换工作区、请求焦点或改变层叠顺序。
  const WinWindowPeek.window(WinWindow window) : target = window;

  final WinWindow? target;
}

/// 在有界区域中显示 [manager] 的全部窗口。任务栏放在宿主之外即可保留工作区。
///
/// 最小化或位于其他工作区的窗口保留元素树和表单状态，但不绘制、不参与焦点遍历，也不运行 ticker。
/// [background] 不随窗口激活和移动而重建，可用于放置桌面图标或工作区底图。
class const WinWindowHost({
  super.key,
  required final WinWindowManager manager,
  final Widget? background,

  /// 速览桌面或单个窗口。已关闭或属于其他管理器的目标将被忽略。
  final WinWindowPeek? peek,
  final bool snap = true,

  /// 用户拖到边缘或角落、松开并完成贴靠后触发。可读取窗口的 mode 展示剩余区域的候选窗口。
  /// 预览、取消和程序调用 arrange 不触发。
  final ValueChanged<WinWindow>? onSnap,
}) extends StatefulWidget {
  @override
  State<WinWindowHost> createState() => _HostState();
}

class _HostState extends State<WinWindowHost> {
  final _stackKey = GlobalKey();
  final _preview = ValueNotifier<Rect?>(null);

  Offset _local(Offset position) =>
      (_stackKey.currentContext!.findRenderObject()! as RenderBox).globalToLocal(position);

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = ControlSkin.of(context).accent;
    return LayoutBuilder(
      builder: (context, constraints) {
        final area = constraints.biggest;
        assert(area.isFinite, 'WinWindowHost 需要有界的工作区。');
        return ListenableBuilder(
          listenable: widget.manager,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => widget.manager.deactivate(),
            child: widget.background,
          ),
          builder: (context, background) {
            final target = widget.peek?.target;
            final peek = target != null && (target.closed || target.manager != widget.manager) ? null : widget.peek;
            return Stack(
              key: _stackKey,
              fit: StackFit.expand,
              children: [
                background!,
                if (peek != null)
                  for (final w in widget.manager._stack)
                    if (w.visible && w != peek.target)
                      Positioned.fromRect(
                        rect: w.boundsFor(area),
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: const Color(0x0fffffff),
                              border: Border.all(color: const Color(0x88ffffff)),
                              boxShadow: const [
                                BoxShadow(color: Color(0x20000000), blurRadius: 7, blurStyle: BlurStyle.outer),
                              ],
                            ),
                          ),
                        ),
                      ),
                for (final w in widget.manager._stack)
                  _Slot(
                    key: ObjectKey(w),
                    host: this,
                    window: w,
                    area: area,
                    active: w.active,
                    offstage: !w.visible,
                    peek: peek,
                    mode: w.mode,
                  ),
                ValueListenableBuilder(
                  valueListenable: _preview,
                  builder: (context, rect, _) => rect == null
                      ? const IgnorePointer(child: SizedBox.shrink())
                      : Positioned.fromRect(
                          rect: rect,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: .16),
                                border: Border.all(color: accent, width: 2),
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// 仅当窗口切换、贴靠或标题变化时重建依赖者，不把每帧坐标变化传给客户区。
class _Scope extends InheritedWidget {
  _Scope({required this.window, required super.child})
    : active = window.active,
      mode = window.mode,
      minimized = window.minimized,
      visible = window.visible,
      workspace = window.workspace,
      shared = window.onEveryWorkspace,
      title = window.title,
      topmost = window.alwaysOnTop;

  final WinWindow window;
  final bool active, minimized, topmost;
  final WinWorkspace workspace;
  final bool visible, shared;
  final String title;
  final WinWindowMode mode;

  @override
  bool updateShouldNotify(_Scope oldWidget) =>
      window != oldWidget.window ||
      active != oldWidget.active ||
      mode != oldWidget.mode ||
      minimized != oldWidget.minimized ||
      visible != oldWidget.visible ||
      shared != oldWidget.shared ||
      workspace != oldWidget.workspace ||
      title != oldWidget.title ||
      topmost != oldWidget.topmost;
}

enum _Grip {
  move(0, 0),
  left(-1, 0),
  right(1, 0),
  top(0, -1),
  bottom(0, 1),
  topLeft(-1, -1),
  topRight(1, -1),
  bottomLeft(-1, 1),
  bottomRight(1, 1);

  const _Grip(this.x, this.y);
  final int x, y;

  MouseCursor get cursor => switch (this) {
    .top || .bottom => SystemMouseCursors.resizeUpDown,
    .left || .right => SystemMouseCursors.resizeLeftRight,
    .topLeft || .bottomRight => SystemMouseCursors.resizeUpLeftDownRight,
    .topRight || .bottomLeft => SystemMouseCursors.resizeUpRightDownLeft,
    .move => SystemMouseCursors.basic,
  };
}

/// 拖动先在单个窗口内预览，松手才写回句柄。取消时原来的普通/贴靠状态自然保留。
class _Drag {
  _Drag(this.grip, this.pointer, this.start, this.original);

  final _Grip grip;
  final int pointer;
  final Offset start;
  final Rect original;
  Rect? rect;
  WinWindowMode? snap;

  Rect move(WinWindow window, Offset point, Size area) {
    final delta = point - start;
    if (grip == .move) {
      final restored = window._normalBounds(area);
      final width = restored.width;
      final height = restored.height;
      // 拖离最大化标题栏时，指针在新标题栏内仍保留原来的水平比例。
      final grab = (start.dx - original.left) / math.max(1, original.width);
      final x = point.dx - grab * width;
      final y = original.top + delta.dy;
      return Offset(x.roundToDouble().clamp(0, area.width - width), y.roundToDouble().clamp(0, area.height - height)) &
          restored.size;
    }
    final minW = math.min(window.minimumSize.width, original.width);
    final minH = math.min(window.minimumSize.height, original.height);
    final x = delta.dx.roundToDouble(), y = delta.dy.roundToDouble();
    return Rect.fromLTRB(
      grip.x < 0 ? (original.left + x).clamp(0, original.right - minW) : original.left,
      grip.y < 0 ? (original.top + y).clamp(0, original.bottom - minH) : original.top,
      grip.x > 0 ? (original.right + x).clamp(original.left + minW, area.width) : original.right,
      grip.y > 0 ? (original.bottom + y).clamp(original.top + minH, area.height) : original.bottom,
    );
  }

  /// 触顶最大化，触边平分；在窄屏上优先保留能容纳最小尺寸的贴靠方式。
  WinWindowMode? target(Offset point, Size area, Size minimum) {
    if (area.width >= minimum.width * 2 && (point.dx <= 6 || point.dx >= area.width - 6)) {
      final left = point.dx < area.width / 2;
      if (area.height >= minimum.height * 2) {
        if (point.dy <= 24) return left ? .topLeft : .topRight;
        if (point.dy >= area.height - 24) return left ? .bottomLeft : .bottomRight;
      }
      return left ? .left : .right;
    }
    return point.dy <= 5 ? .maximized : null;
  }
}

class const _Slot({
  super.key,
  required final _HostState host,
  required final WinWindow window,
  required final Size area,
  required final bool active,
  required final bool offstage,
  required final WinWindowPeek? peek,
  required final WinWindowMode mode,
}) extends StatefulWidget {
  @override
  State<_Slot> createState() => _SlotState();
}

class _SlotState extends State<_Slot> {
  final _focus = FocusScopeNode(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);
  final _systemMenu = GlobalKey<PopupState>();
  _Drag? _drag;
  Duration? _lastUp;
  Offset? _lastPosition;
  WinWindow get window => widget.window;
  Rect get _bounds => _drag?.rect ?? window.boundsFor(widget.area);

  @override
  void initState() {
    super.initState();
    if (widget.active) _focusWindow();
  }

  @override
  void didUpdateWidget(_Slot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _focusWindow();
    if (!widget.active && oldWidget.active && _focus.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && window.manager.active == null && _focus.hasFocus) _focus.unfocus();
      });
    }
    if (_drag != null && (!widget.active || widget.area != oldWidget.area || widget.mode != oldWidget.mode)) {
      _drag = null;
      _clearPreview();
    }
  }

  void _focusWindow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && window.active && !_focus.hasFocus) _focus.requestFocus();
    });
  }

  void _clearPreview() {
    final host = widget.host;
    if (host._preview.value == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (host.mounted) host._preview.value = null;
    });
  }

  @override
  void dispose() {
    if (_drag != null) _clearPreview();
    _focus.dispose();
    super.dispose();
  }

  void _begin(PointerDownEvent e, _Grip grip) {
    if (e.buttons != kPrimaryButton || _drag != null) return;
    _drag = _Drag(grip, e.pointer, widget.host._local(e.position), _bounds);
  }

  void _move(PointerMoveEvent e) {
    final drag = _drag;
    if (drag == null || e.pointer != drag.pointer) return;
    final pos = widget.host._local(e.position);
    if (drag.rect == null && (pos - drag.start).distanceSquared < 9) return;
    _lastUp = null;
    setState(() => drag.rect = drag.move(window, pos, widget.area));
    if (drag.grip == .move && window.resizable && widget.host.widget.snap) {
      drag.snap = drag.target(pos, widget.area, window.minimumSize);
      widget.host._preview.value = drag.snap?.areaFor(widget.area);
    }
  }

  void _cancel() {
    if (_drag == null) return;
    widget.host._preview.value = null;
    setState(() => _drag = null);
  }

  void _end(PointerUpEvent e) {
    final drag = _drag;
    if (drag == null || e.pointer != drag.pointer) return;
    _cancel();
    if (drag.snap case final mode?) {
      window.arrange(mode);
      if (mounted && !window.closed && window.mode == mode) widget.host.widget.onSnap?.call(window);
    } else if (drag.rect case final rect?) {
      window.setBounds(rect);
    } else if (drag.grip == .move && window.resizable) {
      if (_lastUp != null &&
          e.timeStamp - _lastUp! < const Duration(milliseconds: 480) &&
          (e.position - _lastPosition!).distanceSquared <= 25) {
        _lastUp = null;
        window.maximized ? window.restore() : window.maximize();
      } else {
        _lastUp = e.timeStamp;
        _lastPosition = e.position;
      }
    }
  }

  KeyEventResult _keys(FocusNode _, KeyEvent event) {
    if (!window.active || event is! KeyDownEvent) return .ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape && _drag != null) {
      _cancel();
      return .handled;
    }
    if (const Shortcut(LogicalKeyboardKey.f4, alt: true).matches(event)) {
      window.close();
      return .handled;
    }
    if (const Shortcut(LogicalKeyboardKey.space, alt: true).matches(event)) {
      _openSystemMenu();
      return .handled;
    }
    return .ignored;
  }

  void _openSystemMenu() {
    final box = context.findRenderObject()! as RenderBox;
    _systemMenu.currentState?.open(position: box.localToGlobal(Offset(4, window.titleBar.height)));
  }

  Widget _handle(_Grip grip, {Widget? child}) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (e) => _begin(e, grip),
    onPointerMove: _move,
    onPointerUp: _end,
    onPointerCancel: (e) {
      if (e.pointer == _drag?.pointer) _cancel();
    },
    child: child,
  );

  /// 主要命中区放在边框外，避免吃掉客户区贴边的滚动条和关闭按钮。
  Widget _edge(_Grip g) {
    const reach = 5.0;
    final corner = g.x != 0 && g.y != 0;
    final length = corner ? 10.0 : reach;
    return Positioned(
      left: g.x < 0
          ? 0
          : g.x == 0
          ? 10
          : null,
      right: g.x > 0
          ? 0
          : g.x == 0
          ? 10
          : null,
      top: g.y < 0
          ? 0
          : g.y == 0
          ? 10
          : null,
      bottom: g.y > 0
          ? 0
          : g.y == 0
          ? 10
          : null,
      width: g.x == 0 ? null : length,
      height: g.y == 0 ? null : length,
      child: MouseRegion(cursor: g.cursor, child: _handle(g)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rect = _bounds;
    final floating = !window.maximized || _drag?.rect != null;
    return Positioned.fromRect(
      rect: rect.inflate(4),
      child: IgnorePointer(
        ignoring: widget.peek != null,
        child: Offstage(
          offstage: widget.peek == null ? widget.offstage : widget.peek!.target != window,
          child: TickerMode(
            enabled: !widget.offstage,
            child: FocusScope(
              node: _focus,
              // 指针先到子控件，后到激活窗口的 Listener。后台可见窗口必须允许这一次
              // 精确的焦点请求，否则用户第一次点中的编辑框或列表要再点一次才能输入。
              canRequestFocus: !widget.offstage,
              // 不能让 FocusScope 从最小化时的节点反推该值。以禁用状态重建后，
              // 隐式读取的 false 会随节点保留下来，导致还原时只聚焦窗框而无法输入。
              descendantsAreFocusable: !widget.offstage,
              skipTraversal: !widget.active,
              descendantsAreTraversable: widget.active,
              onFocusChange: (focused) {
                // 同帧启动的后台应用也可能排队 autofocus。不能清空父路由的焦点历史，
                // 否则已经取得焦点的前台编辑器和整棵桌面快捷键树都会被跳过。
                if (focused && !window.active && _focus.hasFocus) {
                  _focus.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
                }
              },
              onKeyEvent: _keys,
              child: Listener(
                onPointerDown: (_) => window.activate(),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      left: 4,
                      right: 4,
                      top: 4,
                      bottom: 4,
                      child: _Scope(
                        window: window,
                        child: _Frame(
                          window: window,
                          floating: floating,
                          menu: _systemMenu,
                          openMenu: _openSystemMenu,
                          grip: (child) => _handle(.move, child: child),
                        ),
                      ),
                    ),
                    if (window.resizable && floating)
                      for (final grip in _Grip.values.skip(1)) _edge(grip),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
