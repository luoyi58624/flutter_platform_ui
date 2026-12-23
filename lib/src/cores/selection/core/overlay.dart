part of 'host.dart';

class const _Overlay(final _SelectionHostState host, {required super.key}) extends StatefulWidget {
  @override
  State<_Overlay> createState() => _OverlayState();
}

class _OverlayState extends State<_Overlay> {
  _SelectionHostState get host => widget.host;
  SelectionSession get session => host.session;
  ({double start, double end})? _extents;
  // 缓存当前左右两只句柄和一个镜框。移动只改变投影，控件不依赖端点位置。
  final _handles = <SelectionHandleSide, _HandleInput>{};
  ({Size size, Widget Function({required Offset focalPointOffset, required double opacity}) build})? _visual;
  ElMagnifier? _magnifier;
  ElComponents? _components;
  Rect? _lensRect;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _components = null;
  }

  void _occlusion(Rect? rect) {
    final last = _lensRect;
    _lensRect = rect;
    final drag = session.dragInfoListenable.value;
    if (drag?.kind != SelectionDragKind.handle || !(host.look?.behind ?? _android)) return;
    final points = session.endpointsListenable.value;
    if (points == null) return;
    for (final input in _handles.values) {
      final point = input.side == .start ? points.start : points.end;
      if (!point.visible || drag?.side == point.side && (host.look?.dragged ?? host._showByDefault)) continue;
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
    if (_components != host.components) {
      _components = host.components;
      _handles.clear();
      _magnifier = null;
      _visual = null;
    }
    final lens =
        (drag != null || _lastLens != null) && host.widget.visibility.magnifier && host.look?.magnifier != false
        ? _visual ??= host.components.magnifierBuilder?.call(context)
        : null;
    final focus = lens == null || !host._mobile || drag == null ? null : session.magnifierLineGeometry();
    MagnifierInfo? info;
    if (drag != null && focus != null && focus.line.lineHeight > 0) {
      final line = focus.line;
      final bounds = Rect.fromLTWH(line.lineLeft, line.lineTop, line.lineRight - line.lineLeft, line.lineHeight);
      if (!_ios || drag.globalPosition.dy <= bounds.center.dy + 48) {
        info = MagnifierInfo(
          globalGesturePosition: drag.globalPosition,
          currentLineBoundaries: bounds,
          caretRect: Rect.fromLTWH(focus.caretX - 1, line.lineTop, 2, line.lineHeight),
          fieldBounds: points?.fieldBounds ?? Offset.zero & MediaQuery.sizeOf(context),
        );
      }
    }
    if (info != null && _lastLens == null) _motion++;
    if (lens == null || !_ios && host.transition == null) _lastLens = null;
    if (info != null) _lastLens = info;
    final last = _lastLens;
    _HandleInput? handle(SelectionHandleEndpoint point) {
      final builder = host.handles;
      if (builder == null) return null;
      final left = (point.side == .start) != (point.textDirection == .rtl);
      final direction = points!.isCollapsed
          ? ElHandleDirection.center
          : (left ? ElHandleDirection.left : ElHandleDirection.right);
      final color = point.handleColor ?? host.widget.handleColor;
      final spec = (direction: direction, color: color, stem: point.lineHeight, devices: host.look?.devices);
      final old = _handles[point.side];
      if (old?.spec == spec) return old;
      final v = builder(context, direction: direction, color: color, stemLength: point.lineHeight);
      if (v == null) {
        _handles.remove(point.side);
        return null;
      }
      return _handles[point.side] = _HandleInput(session, point.side, spec, v, _hitRect(v.size));
    }

    final first = points == null ? null : handle(points.start);
    final second = points == null || points.isCollapsed ? null : handle(points.end);
    final start = first?.visual, end = second?.visual;
    double extent(({Widget child, Size size, Offset anchor})? v) =>
        v == null ? 0 : math.max(0, _hitRect(v.size).bottom - v.anchor.dy);
    _publish(extent(start), extent(end));
    if (drag?.kind == SelectionDragKind.handle && (drag?.side == SelectionHandleSide.start ? start : end) == null) {
      final active = session;
      scheduleMicrotask(() {
        if (mounted && active == session && active.dragInfoListenable.value == drag) active.endHandleDrag();
      });
    }
    double below(({Widget child, Size size, Offset anchor})? v, SelectionHandleEndpoint? point) =>
        v == null || point?.visible != true ? 0 : math.max(0, v.size.height - v.anchor.dy);
    final height = math.max(below(start, points?.start), below(end, points?.end));
    final panel = host.toolbar == null
        ? null
        : _Toolbar(host, host._toolbarVisible ? (host._toolbar ??= _Commands(host, true)) : null, height);
    final mirror = lens == null || last == null ? null : _lens(lens, last, info, drag);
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

  Widget _lens(
    ({Size size, Widget Function({required Offset focalPointOffset, required double opacity}) build}) lens,
    MagnifierInfo last,
    MagnifierInfo? info,
    SelectionDragInfo? drag,
  ) {
    final transition = host.transition;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: info == null ? 0 : 1),
      duration: transition?.totalDuration ?? (_ios ? const Duration(milliseconds: 150) : Duration.zero),
      curve: transition?.delayedCurve ?? Curves.linear,
      onEnd: () {
        if (info == null && mounted) setState(() => _lastLens = null);
      },
      builder: (context, opacity, _) {
        Widget place(BuildContext context, MagnifierInfo? shown) {
          if (shown == null) return const ElView();
          final (rect, sample) = selectionLensGeometry(context, shown, lens.size, opacity);
          final anchor = host.local(rect.center);
          final offset = sample - rect.center;
          if (_magnifier?.focalPointOffset != offset || _magnifier?.opacity != opacity) {
            _magnifier = ElMagnifier(builder: (_) => lens, focalPointOffset: offset, opacity: opacity);
          }
          final mirror = _Position(
            host._link,
            (matrix, size, clip) => _place(matrix, anchor, -size.center(Offset.zero), size, clip),
            accepts: (_) => false,
            child: _magnifier!,
          );
          _occlusion(rect);
          return mirror;
        }

        if (drag?.kind == SelectionDragKind.caret) return place(context, last);
        return SelectionMagnifierMotion(
          key: ValueKey(_motion),
          info: last,
          transition: transition,
          duration: Duration(milliseconds: _ios ? 45 : 100),
          curve: _ios ? Curves.linear : Curves.easeOut,
          trackHorizontal: _ios,
          builder: place,
        );
      },
    );
  }

  Widget _handle(
    SelectionEndpointsInfo points,
    SelectionHandleEndpoint point,
    _HandleInput input,
    ({Widget child, Size size, Offset anchor})? other,
  ) {
    final s = session;
    final drag = s.dragInfoListenable.value;
    final look = host.look;
    final v = input.visual, hit = input.hit;
    final visible =
        host._mobile &&
        point.visible &&
        drag?.kind != SelectionDragKind.longPress &&
        !(drag?.side == point.side && (look?.dragged ?? host._showByDefault)) &&
        !(s.scrollActivityListenable.value && (look?.scrolling ?? _android));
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
              (look?.behind ?? _android) &&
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
(Rect, Offset) selectionLensGeometry(BuildContext context, MagnifierInfo info, Size size, double opacity) {
  final line = info.currentLineBoundaries;
  final finger = info.globalGesturePosition;
  final y = line.center.dy;
  final centerY = _ios ? y + math.max(0.0, finger.dy - y) / 10 - 49.75 + 26 * (1 - opacity) : y - 42;
  final media = MediaQuery.of(context);
  final view = ElPopupGeometry.viewport(media.size, media);
  final margin = _ios ? 10.0 : 0.0;
  final left = math.max(view.left, margin);
  final right = math.max(left, math.min(view.right, media.size.width - margin) - size.width);
  final rect = Rect.fromLTWH(
    (finger.dx - size.width / 2).clamp(left, right),
    (centerY - size.height / 2).clamp(view.top, math.max(view.top, view.bottom - size.height)),
    size.width,
    size.height,
  );
  return (rect, Offset(_ios ? rect.center.dx : finger.dx.clamp(line.left, line.right), y));
}

class const _HandleInput(
  final SelectionSession session,
  final SelectionHandleSide side,
  final ({ElHandleDirection direction, Color color, double stem, Set<PointerDeviceKind>? devices}) spec,
  final ({Widget child, Size size, Offset anchor}) visual,
  final Rect hit,
) extends StatefulWidget {
  @override
  State<_HandleInput> createState() => _HandleInputState();
}

class _HandleInputState extends State<_HandleInput> {
  Offset? down;
  int? pointer;
  bool dragging = false;
  bool accepts(ElGestureDetails event) => widget.spec.devices?.contains(event.pointerEvent?.kind) ?? true;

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
    return ElView(
      style: ElStyle(
        width: hit.width,
        height: hit.height,
        bgColor: const Color(0x00000000),
        pointerEvents: .auto,
        alignment: Alignment.center,
      ),
      event: ElEvent(
        config: ElEventConfig(dragStartDistance: 6, dragDevices: widget.spec.devices),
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
          event
            ..eagerGesture(cancelSelfTap: true)
            ..stopPropagation();
          dragging = true;
          widget.session
            ..beginHandleDrag(widget.side, down!, kind: event.pointerEvent.kind)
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
      child: ElView(
        style: ElStyle(width: v.size.width, height: v.size.height),
        child: Stack(
          alignment: .topLeft,
          fit: .expand,
          children: [
            v.child.key == selectionHandleVisualKey
                ? v.child
                : KeyedSubtree(key: selectionHandleVisualKey, child: v.child),
          ],
        ),
      ),
    );
  }
}
