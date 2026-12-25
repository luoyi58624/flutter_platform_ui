part of 'host.dart';

/// 一次面板展示只对应一张命令表。几何变化复用它，范围变化或面板关闭立即使它失效。
class _Commands implements SelectionMenuState {
  _Commands(this.host, this.toolbar, {this.pointer})
    : revision = host._revision,
      session = host.session,
      source = host.look,
      binding = host.session.backend.bindingIdentity;

  final _SelectionHostState host;
  final SelectionSession session;
  final SelectionFeedback? source;
  final Object binding;
  final int revision;
  final bool toolbar;
  bool get _bound =>
      host._allowed &&
      session == host.session &&
      host._revision == revision &&
      identical(binding, session.backend.bindingIdentity) &&
      host.look == source;
  bool get valid =>
      _bound && (toolbar ? host._toolbar == this && host._toolbarVisible : host._menu == this && host._menuEnabled);
  SelectionActions get actions => host.widget.actions(toolbar: toolbar);
  late final SelectionActions initial = actions;
  late final String? _text = initial.selectedText?.call();
  final Offset? pointer;
  late final Widget content = Builder(
    key: ObjectKey(this),
    builder: (context) =>
        (toolbar ? host.toolbar : SelectionGlobalConfig.contextMenuBuilder)?.call(context, this) ??
        const SizedBox.shrink(),
  );

  /// 仅更新锚点时复用本轮菜单，不让系统命令、正文或菜单内容重建。
  ValueNotifier<SelectionMenuGeometry>? _geometry;
  @override
  ValueListenable<SelectionMenuGeometry> get geometry => _geometry!;
  void updateGeometry(SelectionMenuGeometry value) {
    final current = _geometry ??= ValueNotifier(value);
    if (current.value == value) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (valid) current.value = value;
    });
  }

  @override
  SelectionMenuType get type => toolbar ? .floatingToolbar : .contextMenu;
  @override
  bool get isActive => valid;
  @override
  bool get hasSelection => valid && !session.backend.isCollapsed;
  @override
  String? get selectedText => valid ? _text : null;
  @override
  bool get supportsCut => initial.cut != null;
  @override
  bool get supportsPaste => initial.paste != null;
  @override
  bool get canCopy => valid && actions.command(.copy) != null;
  @override
  bool get canCut => valid && actions.command(.cut) != null;
  @override
  bool get canPaste => valid && actions.command(.paste) != null;
  @override
  bool get canSelectAll => valid && actions.command(.selectAll) != null;
  @override
  bool get canReplace => valid && initial.replace != null && actions.replace != null;
  @override
  void copy() => _invoke(.copy);
  @override
  void cut() => _invoke(.cut);
  @override
  void paste() => _invoke(.paste);
  @override
  void selectAll() => _invoke(.selectAll);
  @override
  void replace(String text) {
    if (canReplace) initial.replace!(text);
  }

  @override
  void clearSelection() {
    if (valid) session.clearSelection();
  }

  @override
  void close() {
    if (!valid) return;
    if (toolbar) {
      session.hideToolbar();
    } else {
      host._closeMenu();
      host._refresh();
    }
  }

  void _invoke(ContextMenuButtonType type) {
    if (!valid) return;
    final run = actions.command(type);
    if (run == null) return;
    run();
    if (!toolbar || !_bound) return;
    if (type == .selectAll) {
      session.showChrome();
    } else {
      session.hideToolbar();
    }
  }
}

/// 可选的内置定位。直接返回普通 Widget 则由调用方布局整个浮层。
class SelectionMenuPositioned extends StatelessWidget {
  const SelectionMenuPositioned({super.key, required this.state, required this.builder});

  /// 本轮菜单，不可跨轮次复用。
  final SelectionMenuState state;

  /// 测量后可根据展开方向调整箭头或更多按钮。
  final Widget Function(BuildContext context, ({bool isAbove}) placement) builder;

  @override
  Widget build(BuildContext context) {
    final slot = context.dependOnInheritedWidgetOfExactType<_MenuLayout>()!;
    assert(identical(slot.state, state));
    return slot.position(builder(context, (isAbove: slot.above)));
  }
}

/// 只将布局能力带给可选定位节点，不分发组件实现或外观。
class _MenuLayout extends InheritedWidget {
  const _MenuLayout({required this.state, required this.above, required this.position, required super.child});
  final SelectionMenuState state;
  final bool above;
  final Widget Function(Widget) position;
  @override
  bool updateShouldNotify(_MenuLayout oldWidget) => true;
}

class const _Toolbar(final _SelectionHostState host, final _Commands? commands, final double handleHeight)
    extends StatefulWidget {
  @override
  State<_Toolbar> createState() => _ToolbarState();
}

class _ToolbarState extends State<_Toolbar> with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 195),
    reverseDuration: const Duration(milliseconds: 110),
  );
  late final _progress = CurvedAnimation(parent: _motion, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
  _Commands? shown;
  // 异步准备内容时尚未挂载定位节点，不提前消耗入场动画。
  bool _positioned = false;
  bool above = true;
  AxisDirection edge = AxisDirection.up;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Toolbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.commands != widget.commands) _sync();
  }

  void _sync() {
    final request = widget.commands;
    final transition = widget.host.transition;
    final animate =
        MediaQuery.maybeDisableAnimationsOf(context) != true &&
        (transition == null ? _android : transition.totalDuration > Duration.zero);
    if (request != null) {
      if (shown == null) _positioned = false;
      shown = request;
      if (!animate) {
        _motion.value = 1;
      } else if (_positioned && !_motion.isForwardOrCompleted) {
        if (transition == null) {
          _motion.forward();
        } else {
          _motion.animateTo(1, duration: transition.totalDuration, curve: transition.delayedCurve);
        }
      }
    } else if (shown != null) {
      if (!animate || _motion.isDismissed) {
        shown = null;
        _motion.value = 0;
      } else if (_motion.status != AnimationStatus.reverse) {
        final exit = transition == null
            ? _motion.reverse()
            : _motion.animateBack(0, duration: transition.totalDuration, curve: transition.delayedCurve);
        exit.then((_) {
          if (mounted && widget.commands == null) setState(() => shown = null);
        });
      }
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final commands = shown;
    final host = widget.host;
    final panel = host.toolbar;
    final points = host.session.endpointsListenable.value;
    if (commands == null || panel == null || points == null) return const Div();
    final start = points.start, end = points.end;
    if (start.visible != end.visible) edge = start.visible ? AxisDirection.up : AxisDirection.down;
    final mid = (start.globalPosition.dx + end.globalPosition.dx) / 2;
    var anchor =
        points.toolbarAnchor ??
        Rect.fromPoints(
          Offset(mid, math.min(start.globalPosition.dy, end.globalPosition.dy)),
          Offset(mid, math.max(start.globalBottom.dy, end.globalBottom.dy)),
        );
    final media = MediaQuery.of(context);
    var viewport = ViewportBounds.available(media.size, media);
    if (points.dockViewport case final dock?) {
      viewport = viewport.intersect(dock);
      if (viewport.isEmpty) return const Div();
      final side = (anchor.bottom <= viewport.top
          ? AxisDirection.up
          : anchor.top >= viewport.bottom
          ? AxisDirection.down
          : edge);
      anchor = selectionToolbarEdgeAnchor(viewport, side);
    }
    commands.updateGeometry((anchor: anchor, viewport: viewport, handleHeight: widget.handleHeight));
    final visible = commands == widget.commands && commands.valid;
    final top = host.local(anchor.topCenter), bottom = host.local(anchor.bottomCenter);
    final box =
        Overlay.maybeOf(context, rootOverlay: true)?.context.findRenderObject() ??
        host._bodyKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.attached && box.hasSize) {
      viewport = Rect.fromPoints(box.globalToLocal(viewport.topLeft), box.globalToLocal(viewport.bottomRight));
    }
    Offset? locate(Matrix4 matrix, Size size, Rect? clip) {
      final rect = Rect.fromPoints(MatrixUtils.transformPoint(matrix, top), MatrixUtils.transformPoint(matrix, bottom));
      if (clip != null && !clip.overlaps(rect.inflate(1))) return null;
      final placement = selectionToolbarPlacement(
        anchor: rect,
        viewport: viewport,
        childSize: size,
        handleHeight: widget.handleHeight,
      );
      if (placement.isAbove != above) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && shown == commands && above != placement.isAbove) setState(() => above = placement.isAbove);
        });
      }
      return placement.offset;
    }

    Widget position(Widget child) {
      if (!_positioned && commands == widget.commands) {
        _positioned = true;
        _sync();
      }
      final Animation<double> progress = host.transition == null ? _progress : _motion;
      final animated = FadeTransition(
        opacity: host.transition == null
            ? _motion.drive(CurveTween(curve: const Interval(0, .76, curve: Curves.easeOut)))
            : _motion,
        child: SlideTransition(
          position: progress.drive(Tween(begin: Offset(0, above ? .23 : -.23), end: Offset.zero)),
          child: ScaleTransition(
            alignment: above ? Alignment.bottomCenter : Alignment.topCenter,
            scale: progress.drive(Tween(begin: .79, end: 1.0)),
            child: Div(
              key: selectionToolbarKey,
              style: Style(
                maxWidth: math.max(0, viewport.width - 12),
                maxHeight: math.max(0, viewport.height - 12),
                pointerEvents: visible ? .auto : .none,
              ),
              child: child,
            ),
          ),
        ),
      );
      return _Position(
        host._link,
        locate,
        child: ExcludeFocus(
          child: ExcludeSemantics(excluding: !visible, child: animated),
        ),
      );
    }

    return flutter.IgnorePointer(
      ignoring: !visible,
      child: _MenuLayout(state: commands, above: above, position: position, child: commands.content),
    );
  }
}

const selectionToolbarGap = 6.0;

/// 选区两端均不可见时，将锚点放到仍可见的正文视口边缘。
Rect selectionToolbarEdgeAnchor(Rect viewport, AxisDirection edge) =>
    Rect.fromCenter(center: edge == AxisDirection.up ? viewport.topCenter : viewport.bottomCenter, width: 0, height: 0);

/// 按同一坐标系计算位置；viewport 已排除安全区和键盘，本函数再保留统一边距。
({Offset offset, bool isAbove}) selectionToolbarPlacement({
  required Rect anchor,
  required Rect viewport,
  required Size childSize,
  required double handleHeight,
}) {
  final left = viewport.left + selectionToolbarGap;
  final right = math.max(left, viewport.right - selectionToolbarGap - childSize.width);
  final top = viewport.top + selectionToolbarGap;
  final bottom = math.max(top, viewport.bottom - selectionToolbarGap - childSize.height);
  final above = anchor.top - selectionToolbarGap - childSize.height;
  final isAbove = above >= top;
  return (
    offset: Offset(
      (anchor.center.dx - childSize.width / 2).clamp(left, right),
      (isAbove ? above : anchor.bottom + handleHeight + selectionToolbarGap).clamp(top, bottom),
    ),
    isAbove: isAbove,
  );
}
