part of 'index.dart';

/// 仅改变宿主的绘制，不操作窗口管理器。松开按键、鼠标移出时将 [WinWindowHost.peek] 设回 null。
final class WinWindowPeek {
  /// 临时透过所有可见窗口查看桌面，保留窗口轮廓。
  const WinWindowPeek.desktop() : target = null;

  /// 单独预览指定窗口，包括最小化窗口。不会还原、切换工作区、请求焦点或改变层叠顺序。
  const WinWindowPeek.window(WinWindow window) : target = window;

  final WinWindow? target;
}

/// 在有界区域中显示 [manager] 的全部窗口。默认整个宿主都是工作区。
///
/// 最小化或位于其他工作区的窗口保留元素树和表单状态，但不绘制、不参与焦点遍历，也不运行 ticker。
/// [background] 不随窗口激活和移动而重建，可用于放置桌面图标或工作区底图。
class const WinWindowHost({
  super.key,
  required final WinWindowManager manager,
  final Widget? background,

  /// 相对于宿主的可用区域，决定桌面背景、开窗、最大化和贴靠的范围。
  /// 拖动时只限制标题栏上的抓点，窗体可越过工作区边界。
  final Rect? workArea,

  /// 覆盖整个宿主的桌面前景，例如任务栏。移动中的窗口临时绘制在它上方。
  final Widget? foreground,

  /// 速览桌面或单个窗口。已关闭或属于其他管理器的目标将被忽略。
  final WinWindowPeek? peek,

  /// 拖动标题栏触边时允许贴靠。关闭后仍可拖动窗口越过工作区边界。
  final bool snap = true,

  /// 用户拖到边缘或角落、松开并完成贴靠后触发。可读取窗口的 mode 展示剩余区域的候选窗口。
  /// 预览、取消和程序调用 arrange 不触发。
  final ValueChanged<WinWindow>? onSnap,
}) extends StatefulWidget {
  @override
  State<WinWindowHost> createState() => _HostState();
}

class _HostState extends State<WinWindowHost> with TickerProviderStateMixin {
  final _stackKey = GlobalKey();
  late final _SnapFeedback _preview;

  @override
  void initState() {
    super.initState();
    _preview = _SnapFeedback(this);
  }

  Offset _local(Offset position) =>
      (_stackKey.currentContext!.findRenderObject()! as RenderBox).globalToLocal(position);

  /// 子控件先收到按下，双击可能已经打开或唤回另一个窗口。
  /// 只有激活目标仍与命中时的画面一致，外层监听器才能把焦点交给原窗口或桌面。
  void Function(PointerEventDetails)? _activateOnDown(WinWindow? target) {
    final manager = widget.manager;
    final active = manager.active;
    if (active == target) return null;
    return (_) {
      if (manager.active != active) return;
      target == null ? manager.deactivate() : target.activate();
    };
  }

  @override
  void dispose() {
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final ratio = skin.classic ? MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0 : null;
    // 工作区本身也可能在带小数偏移的父布局中。只在这里统一一次坐标原点，
    // 让整窗平移时复用的客户区图层和其中各控件新绘的边线使用同一张像素网格。
    return Div(
      style: skin.classic ? const .new(options: .new(pixelSnap: true)) : null,
      child: _workspace(skin, ratio),
    );
  }

  Widget _workspace(ControlSkin skin, double? ratio) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screen = constraints.biggest;
        assert(screen.isFinite, 'WinWindowHost 需要有界的工作区。');
        final work = widget.workArea ?? Offset.zero & screen;
        assert(
          work.isFinite &&
              work.width >= 0 &&
              work.height >= 0 &&
              work.left >= 0 &&
              work.top >= 0 &&
              work.right <= screen.width &&
              work.bottom <= screen.height,
        );
        return ListenableBuilder(
          listenable: widget.manager,
          child: widget.background,
          builder: (context, background) {
            final target = widget.peek?.target;
            final peek = target != null && (target.closed || target.manager != widget.manager) ? null : widget.peek;
            return core.Stack(
              key: _stackKey,
              fit: .expand,
              children: [
                core.Positioned.fromRect(
                  rect: work,
                  child: Div(
                    event: .new(onPointerDown: _activateOnDown(null)),
                    child: background == null ? null : RepaintBoundary(child: background),
                  ),
                ),
                if (peek != null)
                  for (final w in widget.manager._stack)
                    if (w.visible && w != peek.target)
                      core.Positioned.fromRect(
                        rect: _Surface.from(w, work, ratio).rect,
                        child: IgnorePointer(
                          child: Div(
                            style: .new(
                              bgColor: const .new(0x0fffffff),
                              border: .all(
                                borderColor: const .new(0x88ffffff),
                                borderWidth: ratio == null ? 1 : 1 / ratio,
                              ),
                              boxShadow: const [
                                core.BoxShadow(color: .new(0x20000000), blurRadius: 7, blurStyle: BlurStyle.outer),
                              ],
                            ),
                          ),
                        ),
                      ),
                for (final w in widget.manager._stack) ...[
                  // 贴靠指示器在拖动窗背后，不给标题栏和客户区染色。
                  if (w.active) _preview.layer(skin, ratio),
                  _Slot(
                    key: ObjectKey(w),
                    host: this,
                    window: w,
                    work: work,
                    ratio: ratio,
                    active: w.active,
                    offstage: !w.visible,
                    peek: peek,
                    mode: w.mode,
                  ),
                ],
                if (widget.foreground case final foreground?)
                  RepaintBoundary(key: const ValueKey('foreground'), child: foreground),
                if (skin.classic && widget.manager.active != null)
                  core.Positioned.fill(zIndex: 2, child: _preview.layer(skin, ratio, pulse: true)),
              ],
            );
          },
        );
      },
    );
  }
}

/// 模型保留逻辑坐标。普通窗口保持物理宽高，避免平移一像素却触发整个客户区重排；
/// 平铺或贴靠时改为对齐共享的右、下边界，奇数尺寸的工作区不会漏出背景。
class _Surface {
  _Surface(Rect rect, double? ratio, {required bool tiled, Rect? fit}) {
    if (ratio == null) {
      origin = rect.topLeft;
      size = rect.size;
      return;
    }
    double snap(double v) => (v * ratio + 1e-10).roundToDouble();
    final x = snap(rect.left), y = snap(rect.top);
    final width = tiled ? snap(rect.right) - x : snap(rect.width);
    final height = tiled ? snap(rect.bottom) - y : snap(rect.height);
    // 程序定位时，宽高和原点同时向上取整可能会多占一像素。
    // 只在这种情况下把窗框收回；不能把同一个限制套到用户正在拖动或刚放下的窗口。
    origin = fit == null
        ? .new(x / ratio, y / ratio)
        : .new(math.min(x, snap(fit.right) - width) / ratio, math.min(y, snap(fit.bottom) - height) / ratio);
    size = .new(width / ratio, height / ratio);
  }

  factory _Surface.from(WinWindow window, Rect work, double? ratio, {Rect? drag}) => _Surface(
    (drag ?? window.boundsFor(work.size)).shift(work.topLeft),
    ratio,
    tiled: drag == null && (window.mode != .normal || window.manager.currentWorkspace._undo.containsKey(window)),
    fit: drag == null && window._position?.draggedIn == null ? work : null,
  );

  late final Offset origin;
  late final Size size;
  Rect get rect => origin & size;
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
  _Drag(this.grip, this.pointer, this.start, this.original, this.restored)
    : grab = original.size == restored
          ? start - original.topLeft
          : .new((start.dx - original.left) * restored.width / math.max(1, original.width), start.dy - original.top);

  final _Grip grip;
  final int pointer;
  final Offset start;
  final Rect original;
  final Size restored;
  final Offset grab;
  WinWindowMode? snap;

  Rect move(WinWindow window, Offset point, Size area) {
    // 整窗平移只跟随抓点。拖离贴靠/最大化时保留水平比例，不把窗框提前吸到工作区内。
    if (grip == .move) return (point - grab) & restored;
    final delta = point - start;
    final min = window.minimumSize;
    final bar = window.titleBar;
    final handle = bar.buttonWidth * (bar.showMinMax ? 3 : 1) + 12;
    final x = _resize(grip.x, delta.dx, original.left, original.right, area.width, min.width, handle);
    final y = _resize(grip.y, delta.dy, original.top, original.bottom, area.height, min.height, bar.height + 2);
    return .fromLTRB(
      grip.x < 0 ? original.left + x : original.left,
      grip.y < 0 ? original.top + y : original.top,
      grip.x > 0 ? original.right + x : original.right,
      grip.y > 0 ? original.bottom + y : original.bottom,
    );
  }

  /// 固定对边。最小尺寸约束整窗而非可见部分；越界时只需为标题栏留出可拖回的空间。
  double _resize(int side, double delta, double low, double high, double limit, double minimum, double handle) {
    if (side == 0) return 0;
    final extent = high - low;
    final visible = math.min(high, limit) - math.max(low, 0.0);
    final shrink = math.max(0.0, math.min(extent - minimum, visible - math.min(minimum, handle)));
    final grow = math.max(0.0, math.min(limit - extent, side < 0 ? low : limit - high));
    return side < 0 ? delta.clamp(-grow, shrink) : delta.clamp(-shrink, grow);
  }

  /// 仅在放下时找回标题栏。即使拖到了任务栏或宿主以外，下次也能从原抓点附近拖回来。
  Rect placement(Rect rect, Size area, double titleHeight) {
    if (grip != .move) return rect;
    final margin = math.min(12.0, area.width / 2);
    final left = math.min(0.0, margin - grab.dx);
    final right = math.max(area.width - rect.width, area.width - margin - grab.dx);
    final bottom = math.max(0.0, area.height - titleHeight - 2);
    return Offset(rect.left.clamp(left, right), rect.top.clamp(0, bottom)) & rect.size;
  }

  /// 触顶最大化，触边平分；在窄屏上优先保留能容纳最小尺寸的贴靠方式。
  WinWindowMode? target(Offset point, Size area, Size minimum) {
    // 先到达边缘才能触发。沿同一条边滑动时，允许抓点轻微退回，避免光圈反复重启。
    const release = 12.0;
    final left = point.dx < area.width / 2;
    final sameSide = switch (snap) {
      .left || .topLeft || .bottomLeft => left,
      .right || .topRight || .bottomRight => !left,
      _ => false,
    };
    final distance = left ? point.dx : area.width - point.dx;
    if (area.width >= minimum.width * 2 && distance <= (sameSide ? release : 1)) {
      if (area.height >= minimum.height * 2) {
        if (point.dy <= 24) return left ? .topLeft : .topRight;
        if (point.dy >= area.height - 24) return left ? .bottomLeft : .bottomRight;
      }
      return left ? .left : .right;
    }
    return point.dy <= (snap == .maximized ? release : 1) ? .maximized : null;
  }
}

class const _Slot({
  super.key,
  required final _HostState host,
  required final WinWindow window,
  required final Rect work,
  required final double? ratio,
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
  final _motion = ValueNotifier<Rect?>(null);
  // 槽位按窗口身份复用。窗框自行订阅 _Scope；八个热区只在输入时读取当前布局。
  late final _floatingFrame = _chrome(true);
  late final _maximizedFrame = _chrome(false);
  late final _edges = [for (final grip in _Grip.values.skip(1)) _edge(grip)];
  _Drag? _drag;
  PointerUpEvent? _lastTitleTap;
  WinWindow get window => widget.window;
  Size get area => widget.work.size;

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
    if (!widget.active ||
        widget.work != oldWidget.work ||
        widget.ratio != oldWidget.ratio ||
        widget.mode != oldWidget.mode ||
        widget.peek != null) {
      _cancel();
    }
  }

  void _focusWindow() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && window.active && !_focus.hasFocus) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    if (_drag != null) widget.host._preview.clear(window);
    _motion.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// 首击松手只记录候选。第二次按下命中就切换窗口，不再为这根指针建立移动会话。
  void _begin(PointerDownEvent e, _Grip grip) {
    if (_drag != null) return;
    final last = _lastTitleTap;
    _lastTitleTap = null;
    if (e.buttons != kPrimaryButton) return;
    if (grip == .move &&
        window.resizable &&
        last != null &&
        last.kind == e.kind &&
        e.timeStamp - last.timeStamp < const .new(milliseconds: 480) &&
        (e.position - last.position).distanceSquared <= 25) {
      window.maximized ? window.restore() : window.maximize();
      return;
    }
    final start = widget.host._local(e.position) - widget.work.topLeft;
    final bounds = window.boundsFor(area);
    // 鼠标抓住的是已对齐的像素，而不是对齐前的逻辑坐标。只校正原点，不能改写保存的宽高。
    final original = grip == .move
        ? (_Surface.from(window, widget.work, widget.ratio).origin - widget.work.topLeft) & bounds.size
        : bounds;
    final restored = grip == .move && window.mode != .normal ? window._normalBounds(area).size : bounds.size;
    _drag = _Drag(grip, e.pointer, start, original, restored);
  }

  void _move(PointerMoveEvent e) {
    final drag = _drag;
    if (drag == null || e.pointer != drag.pointer) return;
    final local = widget.host._local(e.position) - widget.work.topLeft;
    if (_motion.value == null && (local - drag.start).distanceSquared < 9) return;
    // 与系统移动循环一样，抵达任务栏时停下的是抓点，不是窗口的底边。
    final point = drag.grip == .move ? Offset(local.dx.clamp(0, area.width), local.dy.clamp(0, area.height)) : local;
    _motion.value = drag.move(window, point, area);
    if (drag.grip == .move && window.resizable) {
      final next = widget.host.widget.snap ? drag.target(point, area, window.minimumSize) : null;
      if (next == drag.snap) return;
      drag.snap = next;
      widget.host._preview.update(
        window,
        next?.areaFor(area)?.shift(widget.work.topLeft),
        point + widget.work.topLeft,
        animate: !MediaQuery.disableAnimationsOf(context),
      );
    }
  }

  VoidCallback? _unlockDrag;

  void _cancel() {
    if (_drag == null) return;
    _unlockDrag?.call();
    _unlockDrag = null;
    widget.host._preview.clear(window);
    _drag = null;
    _motion.value = null;
  }

  void _end(PointerUpEvent e) {
    final drag = _drag;
    if (drag == null || e.pointer != drag.pointer) return;
    final rect = _motion.value;
    _cancel();
    if (drag.snap case final mode?) {
      window.arrange(mode);
      if (mounted && !window.closed && window.mode == mode) widget.host.widget.onSnap?.call(window);
    } else if (rect != null) {
      window._setBounds(
        drag.placement(rect, area, window.titleBar.height),
        draggedIn: area,
        resize: drag.grip != .move,
      );
    } else if (drag.grip == .move && window.resizable) {
      _lastTitleTap = e;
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

  Widget _handle(_Grip grip, {Widget? child}) => Div(
    style: .new(cursor: grip.cursor),
    event: .new(
      onPointerDown: (e) {
        _begin(e.pointerEvent as PointerDownEvent, grip);
        if (_drag?.pointer == e.pointer) _unlockDrag = e.lockMouseDrag();
      },
      onPointerMove: (e) => _move(e.pointerEvent as PointerMoveEvent),
      onPointerUp: (e) => _end(e.pointerEvent as PointerUpEvent),
      onPointerCancel: (e) {
        if (e.pointer == _drag?.pointer) _cancel();
      },
    ),
    child: child,
  );

  /// 主要命中区放在边框外，避免吃掉客户区贴边的滚动条和关闭按钮。
  Widget _edge(_Grip g) {
    const reach = 5.0;
    final corner = g.x != 0 && g.y != 0;
    final length = corner ? 10.0 : reach;
    return core.Positioned(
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
      child: _handle(g),
    );
  }

  @override
  Widget build(BuildContext context) {
    late final floating = _frame(true);
    // 每帧只更新外层位置；标题栏、焦点树和客户区复用同一个 child。
    return ValueListenableBuilder(
      valueListenable: _motion,
      builder: (context, rect, child) {
        final surface = _Surface.from(window, widget.work, widget.ratio, drag: rect);
        final moving = rect != null && _drag?.grip == .move;
        return core.Positioned(
          left: surface.origin.dx - 4,
          top: surface.origin.dy - 4,
          width: surface.size.width + 8,
          height: surface.size.height + 8,
          zIndex: moving && widget.host.widget.foreground != null ? 1 : 0,
          child: moving ? floating : child!,
        );
      },
      child: window.maximized ? _frame(false) : floating,
    );
  }

  _Frame _chrome(bool floating) => .new(
    floating: floating,
    menu: _systemMenu,
    openMenu: _openSystemMenu,
    grip: (child) => _handle(.move, child: child),
  );

  Widget _frame(bool floating) => IgnorePointer(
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
              _focus.unfocus(disposition: .previouslyFocusedChild);
            }
          },
          onKeyEvent: _keys,
          child: Div(
            event: .new(behavior: .deferToChild, onPointerDown: widget.host._activateOnDown(window)),
            child: core.Stack(
              clipBehavior: .none,
              children: [
                core.Positioned.fill(
                  left: 4,
                  right: 4,
                  top: 4,
                  bottom: 4,
                  child: _Scope(window: window, child: floating ? _floatingFrame : _maximizedFrame),
                ),
                if (window.resizable && floating) ..._edges,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
