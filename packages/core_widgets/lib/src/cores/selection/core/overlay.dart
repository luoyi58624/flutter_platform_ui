part of 'host.dart';

class const _Overlay(final _SelectionHostState host, {required super.key}) extends StatefulWidget {
  @override
  State<_Overlay> createState() => _OverlayState();
}

class _OverlayState extends State<_Overlay> {
  _SelectionHostState get host => widget.host;
  bool get _ios => host.style.feedbackPlatform == .iOS;
  SelectionSession get session => host.session;
  ({double start, double end})? _extents;
  // 句柄只随外观改变而重建，移动时只更新投影。
  final _handles = <SelectionHandleSide, _HandleInput>{};
  SelectionHandleBuilder? _handleBuilder;
  Rect? _lensRect;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _handleBuilder = null;
    _handles.clear();
  }

  void _occlusion(Rect? rect) {
    final last = _lensRect;
    _lensRect = rect;
    final drag = session.dragInfoListenable.value;
    if (drag?.kind != .handle || !(host.look?.behind ?? host._android)) return;
    final points = session.endpointsListenable.value;
    if (points == null) return;
    for (final input in _handles.values) {
      final point = input.side == .start ? points.start : points.end;
      if (!point.visible || drag?.side == point.side && host.look?.dragged != false) continue;
      final bounds = (point.globalBottom - input.visual.anchor) & input.visual.size;
      if ((last?.overlaps(bounds) ?? false) == (rect?.overlaps(bounds) ?? false)) continue;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      break;
    }
  }

  MagnifierInfo? _lastLens;
  int _motion = 0;

  /// 入场与退场共享时长。关闭动效时不为退场多保留一帧采样。
  Duration get _lensDuration => MediaQuery.maybeDisableAnimationsOf(context) == true
      ? .zero
      : host.transition?.totalDuration ?? (_ios ? const .new(milliseconds: 150) : .zero);

  void _publish(double start, double end) {
    final next = (start: start, end: end);
    if (next == _extents) return;
    _extents = next;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _extents == next) host.widget.onHandleExtentsChanged?.call(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    final points = session.endpointsListenable.value;
    final drag = session.dragInfoListenable.value;
    final menu = host._menu;
    if (menu != null && menu.isActive) {
      final anchor = menu.pointer! & Size.zero;
      final viewport = ViewportBounds.overlay(context, MediaQuery.sizeOf(context));
      menu.updateGeometry((anchor: anchor, viewport: viewport, handleHeight: 0.0));
      return TapRegion(
        onTapOutside: (_) => menu.close(),
        child: _MenuLayout(
          state: menu,
          above: false,
          position: (child) => _Position(
            host._link,
            (matrix, size, clip) {
              final point = MatrixUtils.transformPoint(matrix, host.local(anchor.topLeft));
              final dx = point.dx + size.width > viewport.right ? point.dx - size.width : point.dx;
              final dy = point.dy + size.height > viewport.bottom ? point.dy - size.height : point.dy;
              return Offset(
                dx.clamp(viewport.left, math.max(viewport.left, viewport.right - size.width)),
                dy.clamp(viewport.top, math.max(viewport.top, viewport.bottom - size.height)),
              );
            },
            child: Div(
              style: .new(maxWidth: viewport.width, maxHeight: viewport.height),
              child: child,
            ),
          ),
          child: _MenuFocus(key: ObjectKey(menu), onDismiss: menu.close, child: menu.content),
        ),
      );
    }
    final magnifierBuilder = drag != null || _lastLens != null ? host.magnifierBuilder : null;
    final focus = magnifierBuilder == null || !host._touchChrome || drag == null
        ? null
        : session.magnifierLineGeometry();
    MagnifierInfo? info;
    if (drag != null && focus != null && focus.line.lineHeight > 0) {
      final line = focus.line;
      final bounds = Rect.fromLTWH(line.lineLeft, line.lineTop, line.lineRight - line.lineLeft, line.lineHeight);
      info = MagnifierInfo(
        globalGesturePosition: drag.globalPosition,
        currentLineBoundaries: bounds,
        caretRect: .fromLTWH(focus.caretX - 1, line.lineTop, 2, line.lineHeight),
        fieldBounds: points?.fieldBounds ?? Offset.zero & MediaQuery.sizeOf(context),
      );
    }
    if (info != null && _lastLens == null) _motion++;
    // 零时长退场直接卸载。保留上一帧会让 Tween 的 onEnd 在父级 build 中同步触发 setState。
    if (_lastLens != null && info == null && (magnifierBuilder == null || _lensDuration == .zero)) {
      _lastLens = null;
    }
    if (info != null) _lastLens = info;
    final last = _lastLens;
    final handleBuilder = host.handleBuilder;
    if (_handleBuilder != handleBuilder) {
      _handleBuilder = handleBuilder;
      _handles.clear();
    }
    // 同行混排时，段落方向不一定是所选文字的方向。用可见端点的物理顺序把手柄朝外摆放；
    // 跨行、端点被裁剪或重合时，仍按端点自己的书写方向，不改变逻辑起止与拖动角色。
    final sameLine =
        points != null &&
        !points.isCollapsed &&
        points.start.visible &&
        points.end.visible &&
        points.start.globalBottom.dy == points.end.globalBottom.dy &&
        points.start.globalPosition.dx != points.end.globalPosition.dx;
    _HandleInput? handle(SelectionHandleEndpoint point) {
      if (handleBuilder == null) return null;
      final rtl = sameLine
          ? points.start.globalPosition.dx > points.end.globalPosition.dx
          : point.textDirection == .rtl;
      final left = (point.side == .start) != rtl;
      final direction = points!.isCollapsed
          ? SelectionHandleDirection.center
          : (left ? SelectionHandleDirection.left : SelectionHandleDirection.right);
      final color = point.handleColor ?? host.widget.handleColor;
      final spec = (direction: direction, color: color, stem: point.lineHeight, devices: host.look?.devices);
      final old = _handles[point.side];
      if (old?.spec == spec) return old;
      final v = handleBuilder(context, direction: direction, color: color, stemLength: point.lineHeight);
      if (v == null) {
        _handles.remove(point.side);
        return null;
      }
      return _handles[point.side] = _HandleInput(session, point.side, spec, v, _hitRect(v.size));
    }

    final first = points == null ? null : handle(points.start);
    final second = points == null || points.isCollapsed ? null : handle(points.end);
    final start = first?.visual, end = second?.visual;
    double extent(SelectionHandleSpec? v) => v == null ? 0 : math.max(0, _hitRect(v.size).bottom - v.anchor.dy);
    _publish(extent(start), extent(end));
    if (drag?.kind == SelectionDragKind.handle && (drag?.side == SelectionHandleSide.start ? start : end) == null) {
      final active = session;
      scheduleMicrotask(() {
        if (mounted && active == session && active.dragInfoListenable.value == drag) active.endHandleDrag();
      });
    }
    double below(SelectionHandleSpec? v, SelectionHandleEndpoint? point) =>
        v == null || point?.visible != true ? 0 : math.max(0, v.size.height - v.anchor.dy);
    final height = math.max(below(start, points?.start), below(end, points?.end));
    final panel = host.toolbar == null
        ? null
        : _Toolbar(host, host._toolbarVisible ? (host._toolbar ??= _Commands(host, true)) : null, height);
    final mirror = magnifierBuilder == null || last == null ? null : _lens(magnifierBuilder, last, info, drag);
    if (mirror == null) _occlusion(null);
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        if (first != null) _handle(points!, points.start, first, end),
        if (second != null) _handle(points!, points.end, second, start),
        ?mirror,
        ?panel,
      ],
    );
  }

  /// 按预设尺寸先定位，再根据最终镜框中心计算采样偏移。
  Widget _lens(SelectionMagnifierBuilder builder, MagnifierInfo last, MagnifierInfo? info, SelectionDragInfo? drag) {
    final style = host.style;
    final size = style.magnifierSize;
    final platform = style.feedbackPlatform;
    final ios = platform == .iOS;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final transition = reduce ? null : host.transition;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: info == null ? 0 : 1),
      duration: _lensDuration,
      curve: transition?.delayedCurve ?? Curves.linear,
      onEnd: () {
        if (info == null && mounted) setState(() => _lastLens = null);
      },
      builder: (context, opacity, _) {
        Widget place(BuildContext context, MagnifierInfo? shown) {
          if (shown == null) return const Div();
          final (rect, sample) = selectionLensGeometry(context, shown, size, opacity, feedbackPlatform: platform);
          final lens = builder(context, size: size, focalPointOffset: sample - rect.center, opacity: opacity);
          final anchor = host.local(rect.center);
          final mirror = _Position(
            host._link,
            (matrix, size, clip) => _place(matrix, anchor, -size.center(Offset.zero), size, clip),
            accepts: (_) => false,
            child: SizedBox.fromSize(size: size, child: lens),
          );
          _occlusion(rect);
          return mirror;
        }

        if (drag?.kind == SelectionDragKind.caret) return place(context, last);
        return SelectionMagnifierMotion(
          key: ValueKey(_motion),
          info: last,
          transition: transition,
          duration: reduce ? .zero : .new(milliseconds: ios ? 45 : 100),
          curve: ios ? Curves.linear : Curves.easeOut,
          trackHorizontal: ios,
          builder: place,
        );
      },
    );
  }

  Widget _handle(
    SelectionEndpointsInfo points,
    SelectionHandleEndpoint point,
    _HandleInput input,
    SelectionHandleSpec? other,
  ) {
    final s = session;
    final drag = s.dragInfoListenable.value;
    final look = host.look;
    final v = input.visual, hit = input.hit;
    final visible =
        host._touchChrome &&
        point.visible &&
        drag?.kind != SelectionDragKind.longPress &&
        !(drag?.side == point.side && look?.dragged != false) &&
        !(s.scrollActivityListenable.value && (look?.scrolling ?? host._android));
    Offset current() {
      final endpoints = s.endpointsListenable.value;
      final edge = point.side == SelectionHandleSide.start ? endpoints?.start : endpoints?.end;
      return (edge ?? point).globalBottom;
    }

    final lens = _lensRect;
    return _Position(
      host._link,
      (matrix, size, clip) => _place(matrix, host.local(current()), hit.topLeft - v.anchor, size, clip),
      key: ValueKey((point.side == SelectionHandleSide.start) != s.handlesSwapped),
      // 两个 44px 热区可能重叠，不能让绘制在上面的末端抢走起点。
      accepts: (position) {
        if (other == null || drag != null) return true;
        final peer = point.side == SelectionHandleSide.start ? points.end : points.start;
        if (!peer.visible) return true;
        final delta = position - hit.size.center(Offset.zero);
        final peerOffset = current() - v.anchor + v.size.center(Offset.zero) + delta - peer.globalBottom + other.anchor;
        return !_hitRect(other.size).contains(peerOffset) ||
            delta.distanceSquared <= (peerOffset - other.size.center(Offset.zero)).distanceSquared;
      },
      hiddenPosition: () => current() + hit.topLeft - v.anchor,
      visible:
          visible &&
          !(drag != null &&
              lens != null &&
              (look?.behind ?? host._android) &&
              lens.overlaps((point.globalBottom - v.anchor) & v.size)),
      child: input,
    );
  }
}

Rect _hitRect(Size size) => Rect.fromCenter(
  center: size.center(Offset.zero),
  width: math.max(44, size.width),
  height: math.max(44, size.height),
);

Offset? _place(Matrix4 matrix, Offset anchor, Offset delta, Size size, Rect? clip) {
  final point = MatrixUtils.transformPoint(matrix, anchor) + delta;
  return clip == null || clip.overlaps(point & size) ? point : null;
}

@visibleForTesting
(Rect, Offset) selectionLensGeometry(
  BuildContext context,
  MagnifierInfo info,
  Size size,
  double opacity, {
  TargetPlatform? feedbackPlatform,
}) {
  final ios = (feedbackPlatform ?? defaultTargetPlatform) == .iOS;
  final line = info.currentLineBoundaries;
  final finger = info.globalGesturePosition;
  final y = line.center.dy;
  // iOS 越界拖选只限制镜框下移，不结束取景。行的切换与边缘滚动仍由真实触点驱动。
  final centerY = ios ? y + (finger.dy - y).clamp(0.0, 48.0) / 10 - 49.75 + 26 * (1 - opacity) : y - 42;
  final screen = MediaQuery.sizeOf(context);
  final view = ViewportBounds.overlay(context, screen);
  final margin = ios ? 10.0 : 0.0;
  final left = math.max(view.left, margin);
  final right = math.max(left, math.min(view.right, screen.width - margin) - size.width);
  final rect = Rect.fromLTWH(
    (finger.dx - size.width / 2).clamp(left, right),
    (centerY - size.height / 2).clamp(view.top, math.max(view.top, view.bottom - size.height)),
    size.width,
    size.height,
  );
  // 镜框沿水平方向跟手，取景中心则停在当前行的可见边缘，避免放大旁边的控件。
  if (ios) {
    final start = math.max(line.left, info.fieldBounds.left);
    final end = math.min(line.right, info.fieldBounds.right);
    final x = start <= end ? rect.center.dx.clamp(start, end) : info.caretRect.center.dx;
    return (rect, .new(x, y));
  }
  return (rect, .new(finger.dx.clamp(line.left, line.right), y));
}

class const _HandleInput(
  final SelectionSession session,
  final SelectionHandleSide side,
  final ({SelectionHandleDirection direction, Color color, double stem, Set<PointerDeviceKind>? devices}) spec,
  final SelectionHandleSpec visual,
  final Rect hit,
) extends StatefulWidget {
  @override
  State<_HandleInput> createState() => _HandleInputState();
}

class _HandleInputState extends State<_HandleInput> {
  Offset? down;
  int? pointer;
  bool dragging = false;
  bool accepts(GestureDetails event) => widget.spec.devices?.contains(event.pointerEvent?.kind) ?? true;

  void finish() {
    down = null;
    pointer = null;
    if (dragging) {
      dragging = false;
      widget.session.endHandleDrag();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hit = widget.hit;
    final v = widget.visual;
    return Div(
      style: .new(width: hit.width, height: hit.height, bgColor: const .new(0x00000000), alignment: .center),
      event: Event(
        config: EventConfig(dragStartDistance: 6, dragDevices: widget.spec.devices),
        onPointerDown: (event) {
          if (!accepts(event) || pointer != null) return;
          pointer = event.pointer;
          down = event.globalPosition;
          event.stopPropagation();
        },
        onPointerUp: (event) {
          if (pointer == event.pointer && !dragging) finish();
        },
        onPointerCancel: (event) {
          if (pointer == event.pointer) finish();
        },
        onDragStart: (event) {
          if (down == null || pointer != event.pointer || !accepts(event)) return;
          if (!event.eagerGesture(cancelSelfTap: true)) return;
          event.stopPropagation();
          dragging = true;
          widget.session
            ..beginHandleDrag(widget.side, down!, viewId: event.pointerEvent.viewId, kind: event.pointerEvent.kind)
            ..updateHandleDrag(event.globalPosition);
        },
        onDragUpdate: (event) {
          if (dragging && pointer == event.pointer) widget.session.updateHandleDrag(event.globalPosition);
        },
        onDragEnd: (_) => finish(),
        onDragCancel: (_) => finish(),
        onTap: widget.spec.direction != .center
            ? null
            : (event) {
                if (accepts(event)) widget.session.toggleToolbar();
              },
      ),
      child: SizedBox.fromSize(
        size: v.size,
        child: v.child.key == selectionHandleVisualKey
            ? v.child
            : KeyedSubtree(key: selectionHandleVisualKey, child: v.child),
      ),
    );
  }
}

/// 提供独立键盘焦点域，不能让编辑器在菜单打开时继续接收快捷键。
/// 已经跳到其他控件的焦点不回收。
class _MenuFocus extends StatefulWidget {
  const _MenuFocus({super.key, required this.onDismiss, required this.child});

  final VoidCallback onDismiss;

  final Widget child;

  @override
  State<_MenuFocus> createState() => _MenuFocusState();
}

class _MenuFocusState extends State<_MenuFocus> {
  final _focus = FocusScopeNode(debugLabel: 'Selection menu');
  final _previous = FocusManager.instance.primaryFocus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_focus.hasFocus && FocusManager.instance.primaryFocus == _previous) _focus.requestFocus();
    });
  }

  @override
  void deactivate() {
    if (_focus.hasFocus && _previous?.context != null) _previous!.requestFocus();
    super.deactivate();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FocusScope(
    node: _focus,
    autofocus: true,
    onKeyEvent: (_, event) {
      if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
        widget.onDismiss();
        return .handled;
      }
      return .ignored;
    },
    child: widget.child,
  );
}
