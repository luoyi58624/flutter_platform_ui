part of 'app.dart';

/// 视口级的空白命中、框选与拖放。行点击及表头交互仍由实际控件处理。
class const _Surface({super.key, required final _ExplorerState owner, required final bool active})
    extends StatefulWidget {
  @override
  State<_Surface> createState() => _SurfaceState();
}

class _SurfaceState extends State<_Surface> {
  _ExplorerState get owner => widget.owner;
  ExplorerModel get model => owner.model;
  final _details = GlobalKey<_DetailsState>();
  final _icons = GlobalKey<_IconsState>();
  int? _pointer;
  Entry? _source;
  Offset _origin = Offset.zero;
  Set<Entry> _before = {};
  bool _ctrl = false, _shift = false;
  Rect? _marquee;
  FileDrag? _drag;
  VoidCallback? _unlock;
  bool get details => !model.grouped && model.layout == .details;

  void reveal(Entry e) {
    _details.currentState?.reveal(e);
    _icons.currentState?.reveal(e);
  }

  bool cancel() {
    if (_pointer == null) return false;
    _unlock?.call();
    _unlock = null;
    _drag?.cancel();
    _drag = null;
    _pointer = null;
    model.select(_before);
    setState(() => _marquee = null);
    return true;
  }

  @override
  void dispose() {
    _drag?.cancel();
    super.dispose();
  }

  bool _isHeader(Offset at) => details && at.dy < math.max(30, MediaQuery.textScalerOf(context).scale(12) * 1.38 + 4);

  void _down(PointerDownEvent e) {
    if (_pointer != null || owner.editing != null || _isHeader(e.localPosition)) return;
    final hit = FileSite.at(e);
    if (hit == null || hit.directory != model.folder) return;
    final item = hit.item;
    if (e.buttons == kSecondaryButton) {
      if (item == null) owner.contextMenu(null, e.position);
      return;
    }
    if (e.buttons != kPrimaryButton || e.kind == PointerDeviceKind.touch) return;
    if (owner.picking) {
      if (item == null) {
        owner.listFocus.requestFocus();
        model.select([]);
      }
      return;
    }
    _pointer = e.pointer;
    _origin = e.localPosition;
    _source = item;
    _before = model.selected.toSet();
    _ctrl = HardwareKeyboard.instance.isControlPressed;
    _shift = HardwareKeyboard.instance.isShiftPressed;
    owner.listFocus.requestFocus();
    if (item == null && !_ctrl && !_shift) model.select([]);
  }

  /// 只扫描本视口挂载的标记；同一行不同列的框选结果按文件身份去重。
  Set<Entry> _intersect(Rect area) {
    final root = context.findRenderObject()! as RenderBox;
    final hits = <Entry>{};
    void collect(RenderObject child) {
      if (child is RenderMetaData && child.metaData is FileSite) {
        final e = (child.metaData as FileSite).item;
        if (e != null && child.hasSize) {
          final rect = child.localToGlobal(Offset.zero, ancestor: root) & child.size;
          if (rect.overlaps(area)) hits.add(e);
          return;
        }
      }
      child.visitChildren(collect);
    }

    root.visitChildren(collect);
    return hits;
  }

  void _move(PointerEventDetails details) {
    final e = details.pointerEvent as PointerMoveEvent;
    if (e.pointer != _pointer) return;
    if (_marquee == null && _drag == null) {
      if ((e.localPosition - _origin).distanceSquared < 25) return;
      _unlock = details.lockMouseDrag();
    }
    final source = _source;
    if (source != null) {
      if (_drag == null) {
        if (!model.contains(source)) model.select([source]);
        _drag = FileDrag(owner.session, model.selected);
      }
      _drag!.update(context, e);
      return;
    }
    final box = Offset.zero & context.size!;
    final area = Rect.fromPoints(_origin, e.localPosition).intersect(box);
    final hits = _intersect(area);
    if (_shift || _ctrl) {
      for (final e in _before) {
        if (_ctrl && hits.remove(e)) continue;
        hits.add(e);
      }
    }
    setState(() => _marquee = area);
    model.select(hits);
  }

  void _up(PointerUpEvent e) {
    if (e.pointer != _pointer) return;
    _unlock = null;
    _pointer = null;
    _drag?.release(context, e);
    _drag = null;
    if (_marquee != null) setState(() => _marquee = null);
  }

  void _zoom(PointerSignalEvent e) {
    if (e is! PointerScrollEvent || !HardwareKeyboard.instance.isControlPressed) return;
    GestureBinding.instance.pointerSignalResolver.register(e, (_) {
      final modes = ExplorerLayout.values;
      final index = model.layout.index + (e.scrollDelta.dy > 0 ? 1 : -1);
      owner.changeView(modes[index.clamp(0, modes.length - 1)]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.active && !owner.treeFocus.hasFocus;
    return Div(
      event: .new(
        behavior: .deferToChild,
        onPointerDown: (e) => _down(e.pointerEvent as PointerDownEvent),
        onPointerMove: _move,
        onPointerUp: (e) => _up(e.pointerEvent as PointerUpEvent),
        onPointerCancel: (e) {
          if (e.pointer == _pointer) cancel();
        },
        onPointerSignal: (e) => _zoom(e.pointerEvent as PointerSignalEvent),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FileSite(
            key: const ValueKey('explorer-view'),
            directory: model.folder,
            onReceived: owner.select,
            child: details
                ? _Details(key: _details, owner: owner, active: active)
                : _Icons(key: _icons, owner: owner, active: active),
          ),
          if (_marquee case final rect? when !rect.isEmpty)
            Positioned.fromRect(
              rect: rect,
              child: Div(
                style: .new(pointerEvents: .none),
                child: Div(
                  style: .new(
                    bgColor: const .new(0x334893df),
                    options: WinComponents.nativeLines,
                    border: .all(borderColor: const .new(0xff0078d7)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
