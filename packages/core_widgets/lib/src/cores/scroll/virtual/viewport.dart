part of '../viewport.dart';

/// 多区段重叠时，决定绘制顺序与相反的命中顺序。
enum VirtualPaintOrder {
  /// 重叠时靠前的区段盖在上面，先接收命中。
  firstIsTop,

  /// 重叠时靠后的区段盖在上面，先接收命中。
  lastIsTop,
}

/// 虚拟区段周围的留白。与普通 Padding 不同，留白会参与窗口位置计算。
class VirtualPadding extends SingleChildRenderObjectWidget {
  const VirtualPadding({super.key, required this.padding, required super.child}) : listenable = null;

  /// 从布局层读取留白，例如编辑器的首尾空隙，不必因此重新构建行。
  const VirtualPadding.listen({super.key, required ValueListenable<EdgeInsets> this.listenable, required super.child})
    : padding = .zero;

  /// 静态内边距，随正文一起移动。listen 构造使用监听值而不是此字段。
  final EdgeInsetsGeometry padding;

  /// 动态内边距来源。变更时只更新布局，未传入时使用 padding。
  final ValueListenable<EdgeInsets>? listenable;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderVirtualPadding(padding.resolve(Directionality.maybeOf(context)), listenable);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderVirtualPadding).update(padding.resolve(Directionality.maybeOf(context)), listenable);
}

class _RenderVirtualPadding extends RenderShiftedBox with VirtualSegment {
  _RenderVirtualPadding(this._padding, this._listen) : super(null);
  EdgeInsets _padding;
  ValueListenable<EdgeInsets>? _listen;

  void update(EdgeInsets padding, ValueListenable<EdgeInsets>? listen) {
    if (_padding == padding && _listen == listen) return;
    if (attached) _listen?.removeListener(markNeedsLayout);
    _listen = listen;
    if (attached) _listen?.addListener(markNeedsLayout);
    _padding = padding;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen?.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _listen?.removeListener(markNeedsLayout);
    super.detach();
  }

  VirtualSegment? get _inner => child is VirtualSegment ? child as VirtualSegment : null;
  @override
  int get businessCount => _inner?.businessCount ?? 1;
  @override
  bool get lazy => _inner?.lazy ?? false;
  @override
  set semanticBase(int value) => _inner?.semanticBase = value;
  @override
  bool get participates => (_listen?.value ?? _padding) != .zero || (_inner?.participates ?? true);

  @override
  bool canPan(double delta) => child is! VirtualSegment || (child! as VirtualSegment).canPan(delta);

  @override
  void performLayout() {
    final p = _listen?.value ?? _padding;
    final c = constraints;
    final before = switch (c.axisDirection) {
      .down => p.top,
      .up => p.bottom,
      .right => p.left,
      .left => p.right,
    };
    final vertical = c.axis == .vertical;
    final cross = math.max(0.0, c.crossAxisExtent - (vertical ? p.horizontal : p.vertical));
    final item = child!;
    final inner = VirtualConstraints(
      position: c.position,
      axisDirection: c.axisDirection,
      crossAxisDirection: c.crossAxisDirection,
      crossAxisExtent: cross,
      localPixels: c.localPixels - before,
      viewportMainAxisExtent: c.viewportMainAxisExtent,
      cache: c.cache,
      precedingScrollExtent: c.precedingScrollExtent + before,
    );
    item.layout(item is VirtualSegment ? inner : inner.asBoxConstraints(), parentUsesSize: true);
    correction = item is VirtualSegment ? item.correction : 0;
    (item.parentData! as BoxParentData).offset = Offset(p.left, p.top);
    size = vertical
        ? Size(c.crossAxisExtent, item.size.height + p.vertical)
        : Size(item.size.width + p.horizontal, c.crossAxisExtent);
  }
}

/// 普通盒与虚拟区段共用一份主轴位置。双轴时横向平移走绘制路径。
class VirtualViewport extends _BoxViewport {
  VirtualViewport({
    super.key,
    required super.axisDirection,
    required super.offset,
    required super.dragDevices,
    required List<Widget> segments,
    this.padding = .zero,
    this.spacing = 0,
    this.horizontal,
    this.contentWidth,
    this.widthListenable,
    super.clipBehavior = .hardEdge,
    super.hitTestBehavior = .opaque,
    Widget? refresh,
    this.scrollCacheExtent,
    this.shrinkWrap = false,
    Key? center,
    this.anchor = 0,
    this.paintOrder = .firstIsTop,
  }) : centerIndex = center == null ? 0 : segments.indexWhere((item) => item.key == center),
       assert(center == null || segments.where((item) => item.key == center).length == 1, 'center 必须是一个区段的 key'),
       assert(padding.isNonNegative && spacing.isFinite && spacing >= 0),
       hasCenter = center != null,
       super(children: [for (final item in segments) _SegmentSlot(item), ?refresh]);

  final EdgeInsets padding;
  final double spacing;
  final bool hasCenter;

  final ScrollHostPosition? horizontal;
  final double Function(double viewportWidth)? contentWidth;
  final Listenable? widthListenable;
  final ScrollCacheExtent? scrollCacheExtent;
  final bool shrinkWrap;
  final int centerIndex;
  final double anchor;
  final VirtualPaintOrder paintOrder;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderVirtualViewport(this, Directionality.maybeOf(context));

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    final view = renderObject as _RenderVirtualViewport;
    view._textDirection = Directionality.maybeOf(context);
    view.update(this);
  }
}

/// 只隔离普通盒的重绘。对实际渲染子项分派，允许组件 build 返回虚拟段。
class _SegmentSlot extends SingleChildRenderObjectWidget {
  _SegmentSlot(Widget item) : super(key: item.key == null ? null : ValueKey(item.key), child: item);
  @override
  _SlotBox createRenderObject(BuildContext context) => .new();
}

class _SlotBox extends ItemRenderBoundary {
  _SlotBox() : super(false, null);
  int order = 0;
  double gap = 0;
  int count = 0;
  bool inFlow = false;
  double local = 0;
  double start = 0;

  @override
  void markNeedsLayout() {
    if (parent case final _RenderVirtualViewport viewport) viewport._dirty.add(this);
    super.markNeedsLayout();
  }

  VirtualSegment? get segment => child is VirtualSegment ? child as VirtualSegment : null;
  bool get participates => segment?.participates ?? true;

  @override
  set child(RenderBox? value) {
    if (!identical(child, value) && parent is _RenderVirtualViewport) {
      (parent! as _RenderVirtualViewport)._changed = true;
    }
    super.child = value;
    final repaint = segment == null;
    if (repaintBoundary != repaint) {
      repaintBoundary = repaint;
      markNeedsCompositingBitsUpdate();
      markNeedsPaint();
    }
  }
}

class _RenderVirtualViewport extends _RenderBoxViewport<VirtualViewport> {
  _RenderVirtualViewport(super.view, this._textDirection);
  TextDirection? _textDirection;
  final _slots = <_SlotBox>[];
  final _dirty = <_SlotBox>{};
  final _active = <_SlotBox>{};
  SegmentIndex _index = SegmentIndex(0);
  bool _changed = true;
  double _zero = 0;
  int _business = 0;
  @override
  int get _businessCount => position.semanticChildCount ?? _business;
  double? _width, _limit;
  double get _x => _zero + offset.pixels - _gap;

  @override
  void insert(RenderBox child, {RenderBox? after}) {
    _changed = true;
    super.insert(child, after: after);
  }

  @override
  void move(RenderBox child, {RenderBox? after}) {
    _changed = true;
    super.move(child, after: after);
  }

  @override
  void remove(RenderBox child) {
    _changed = true;
    _dirty.remove(child);
    _active.remove(child);
    super.remove(child);
  }

  double _cache = 0;

  void _watch(bool enable) {
    final h = _view.horizontal;
    final widths = _view.widthListenable;
    if (enable) {
      h?.addListener(_pan);
      widths?.addListener(_widthChanged);
    } else {
      h?.removeListener(_pan);
      widths?.removeListener(_widthChanged);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _watch(true);
  }

  @override
  void detach() {
    _watch(false);
    super.detach();
  }

  @override
  void update(VirtualViewport view) {
    if (attached) _watch(false);
    _changed |=
        _view.padding != view.padding ||
        _view.spacing != view.spacing ||
        _view.centerIndex != view.centerIndex ||
        _view.hasCenter != view.hasCenter ||
        _view.axisDirection != view.axisDirection ||
        _view.offset != view.offset;
    super.update(view);
    if (attached) _watch(true);
    markNeedsLayout();
  }

  /// 只反查一次，随后沿前缀游标行进。反向遍历从右界所在段倒退。
  bool _walk(String phase, double cache, bool reverse, bool Function(_SlotBox, double) visit) {
    if (_slots.isEmpty || !hasSize || size.isEmpty) return false;
    final left = _x - cache - _leading;
    final right = left + _extent + 2 * cache;
    var (i, cursor) = _index.locate(reverse ? right : left);
    if (reverse && i == _slots.length) cursor -= _index.span(--i);
    while (i >= 0 && i < _slots.length) {
      assert(ViewportProbe.visit(phase));
      final start = cursor + _index.gap(i);
      final end = cursor + _index.span(i);
      if (reverse ? end <= left : start >= right) break;
      if (start < right && end > left && end > start && visit(_slots[i], start + _leading)) return true;
      if (!reverse) {
        cursor = end;
        i++;
      } else if (--i >= 0) {
        cursor -= _index.span(i);
      }
    }
    return false;
  }

  double _local(_SlotBox slot, double start) =>
      slot.order < _view.centerIndex ? start + _index.extent(slot.order) - _x - _extent : _x - start;

  @override
  void _onScroll() {
    var seen = 0;
    final missed =
        _changed ||
        _selectionObserver != null ||
        _walk('scroll', _cache, false, (slot, start) {
          final segment = slot.segment;
          if (segment == null) return false;
          seen++;
          return !_active.contains(slot) || !segment.canPan(_local(slot, start) - slot.local);
        });
    if (missed || seen != _active.length) markNeedsLayout();
    super._onScroll();
  }

  void _pan() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  double _cross(Size size) => _vertical ? size.width : size.height;
  EdgeInsets get _padding => _view.padding;
  double get _leading => switch (axisDirection) {
    .down => _padding.top,
    .up => _padding.bottom,
    .right => _padding.left,
    .left => _padding.right,
  };

  BoxConstraints _ordinary(double cross) => _vertical ? .tightForFinite(width: cross) : .tightForFinite(height: cross);

  double _widest = 0;
  @override
  Size _measure(BoxConstraints constraints, {required bool dry}) {
    final limit = _main(constraints.biggest);
    final width = _cross(constraints.biggest);
    final insets = _padding.collapsedSize;
    var main = _contentExtent + _gap;
    var cross = _widest;
    if (dry && (!constraints.isTight || _view.shrinkWrap)) {
      final inner = _ordinary(_cross(constraints.deflate(_padding).biggest));
      main = _main(insets);
      cross = 0;
      var started = false;
      for (var box = firstChild; box is _SlotBox; box = childAfter(box)) {
        if (!box.participates) continue;
        // dry layout 不进入 builder，已布局的虚拟段沿用尺寸。
        final measured = box.segment == null
            ? box.getDryLayout(inner)
            : box.hasSize
            ? box.size
            : Size.zero;
        main += _main(measured) + (started ? _view.spacing : 0);
        cross = math.max(cross, _cross(measured));
        started = true;
      }
    }
    if (limit.isFinite && !_view.shrinkWrap) main = limit;
    cross = width.isFinite ? width : cross + _cross(insets);
    return constraints.constrain(_vertical ? .new(cross, main) : .new(main, cross));
  }

  /// 局部坐标以本段的生长方向为正；反向只在投影时翻转一次。
  void _layoutSlot(_SlotBox slot, double cross, double extent, double local, double preceding) {
    final segment = slot.segment;
    if (segment == null) {
      slot.layout(_ordinary(cross), parentUsesSize: true);
      return;
    }
    if (!cross.isFinite || segment.lazy && !extent.isFinite) {
      throw FlutterError('虚拟段需要有限的交叉轴；按需构建还需要有限的主轴窗口。');
    }
    slot.local = local;
    slot.layout(
      VirtualConstraints(
        position: position,
        axisDirection: slot.order < _view.centerIndex ? flipAxisDirection(axisDirection) : axisDirection,
        crossAxisDirection: !_vertical
            ? .down
            : _textDirection == .rtl
            ? .left
            : .right,
        crossAxisExtent: cross,
        localPixels: local,
        viewportMainAxisExtent: extent,
        cache: _cache,
        precedingScrollExtent: preceding,
      ),
      parentUsesSize: true,
    );
  }

  bool _inLayout = false, _pendingWidth = false;

  /// 行测量会同步改变内容宽度，不允许子节点直接污染正在布局的祖先。
  void _widthChanged() {
    if (_inLayout || _pendingWidth) return;
    if (SchedulerBinding.instance.schedulerPhase != .persistentCallbacks) {
      markNeedsLayout();
      return;
    }
    _pendingWidth = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _pendingWidth = false;
      if (attached) markNeedsLayout();
    });
  }

  @override
  void performLayout() {
    _inLayout = true;
    try {
      _layoutSegments();
    } finally {
      _inLayout = false;
    }
  }

  double _oldLeading = 0;
  int _oldCenter = 0, _paintedCommand = -1;

  /// 记录上次实测的段坐标而非绝对像素。惯性在两帧之间消费的位移不能被覆盖。
  /// 重排时以槽身份跟随；锚被移除先找后继，其次前驱。
  (_SlotBox, double)? _readingAnchor() {
    if (!hasSize ||
        _slots.isEmpty ||
        !position.preserveAnchor ||
        _paintedCommand != position.command ||
        offset.pixels <= position.minScrollExtent + precisionErrorTolerance) {
      return null;
    }
    final first = _index.locate(_x - _oldLeading).$1;
    var i = first;
    while (i < _slots.length && _slots[i].parent != this) {
      i++;
    }
    if (i == _slots.length) {
      i = first - 1;
      while (i >= 0 && _slots[i].parent != this) {
        i--;
      }
    }
    if (i < 0) return null;
    final back = i < _oldCenter;
    return (_slots[i], _oldLeading + _index.start(i) - _zero + (back ? _index.extent(i) - _extent : 0));
  }

  void _layoutSegments() {
    final reading = _readingAnchor();
    var reference = reading?.$2 ?? 0;
    final limit = _vertical ? constraints.maxHeight : constraints.maxWidth;
    final width = _cross(constraints.deflate(_padding).biggest);
    final h = _view.horizontal;
    double resolveWidth() => h == null ? width : math.max(width, _view.contentWidth!(width));
    var cross = resolveWidth();
    final refresh = _refresh;
    final gap = refresh?.gap ?? 0;
    if (gap != _gap && offset.pixels > 0) offset.correctBy(math.max(-offset.pixels, gap - _gap));
    _gap = gap;
    final settings = _view.scrollCacheExtent;
    _cache = settings == null
        ? 250
        : settings.style == .pixel
        ? settings.value
        : limit.isFinite
        ? limit * settings.value
        : 0;
    _changed |=
        _width != cross ||
        _limit != limit ||
        !width.isFinite && _dirty.isNotEmpty ||
        _dirty.any((slot) => slot.inFlow != slot.participates || slot.count != (slot.segment?.businessCount ?? 1));
    var extent = limit;
    // 区段实测纠偏、尾部收缩与选区变化在同一帧收敛，不发送额外滚动事件。
    var pass = 0;
    while (true) {
      if (++pass > 32) {
        throw StateError('虚拟段 ${reading?.$1.order} 未收敛：offset=${offset.pixels} viewport=$extent 总长=$_contentExtent');
      }
      final anchor = _view.anchor == 0 ? 0.0 : extent * _view.anchor;
      final reset = _changed;
      _width = cross;
      _limit = limit;
      if (reset) {
        _reset(cross, extent, anchor);
      }
      _contentExtent = _index.total + _main(_padding.collapsedSize);
      size = _measure(constraints, dry: false);
      if (extent != _extent) {
        extent = _extent;
        continue;
      }
      _zero = (_view.hasCenter ? _leading + _index.start(_view.centerIndex) : 0) - anchor;
      if (reading != null) {
        final i = reading.$1.order;
        final point = _leading + _index.start(i) - _zero + (i < _view.centerIndex ? _index.extent(i) - extent : 0);
        if ((point - reference).abs() > precisionErrorTolerance) offset.correctBy(point - reference);
        reference = point;
      }
      if (_updateWindow(cross, extent, reset)) continue;
      if (h != null) {
        final next = resolveWidth();
        if ((next - cross).abs() > precisionErrorTolerance && pass < 4) {
          _changed = true;
          cross = next;
          continue;
        }
        h.applyDimensions(viewport: width, max: cross - width);
      }
      refresh?.layout(BoxConstraints.tight(size));
      if (!offset.applyDimensions(
        viewport: extent,
        min: math.min(0.0, -_zero),
        max: math.max(0.0, _contentExtent + gap - _zero - extent),
      )) {
        continue;
      }
      _oldLeading = _leading;
      _oldCenter = _view.centerIndex;
      if (!_syncSelection()) break;
    }
  }

  /// 仅结构和约束换代重建目录。中心两侧从近到远首测，远端懒段只报估值。
  void _reset(double cross, double extent, double anchor) {
    _slots.clear();
    _active.clear();
    _widest = 0;
    final centerIndex = _view.centerIndex;
    var started = false, order = 0, business = 0;
    for (var slot = firstChild; slot is _SlotBox; slot = childAfter(slot)) {
      slot.order = order++;
      _slots.add(slot);
      slot.count = slot.segment?.businessCount ?? 1;
      slot.inFlow = slot.participates;
      slot.gap = started && slot.participates ? _view.spacing : 0;
      started |= slot.participates;
      slot.index = slot.segment == null ? business : null;
      slot.segment?.semanticBase = business;
      business += slot.segment?.businessCount ?? 1;
    }
    if (_business != business) markNeedsSemanticsUpdate();
    _business = business;
    for (var side = centerIndex > 0 ? 0 : 1; side < 2; side++) {
      final back = side == 0;
      var start = back ? _slots[centerIndex].gap : _gap + (_view.hasCenter ? 0 : _leading);
      for (var i = back ? centerIndex - 1 : centerIndex; i >= 0 && i < _slots.length; i += back ? -1 : 1) {
        final slot = _slots[i];
        if (!back && i != centerIndex) start += slot.gap;
        final local = back ? anchor - extent - offset.pixels - start : offset.pixels - anchor - start;
        _layoutSlot(slot, cross, extent, local, start);
        _widest = math.max(_widest, _cross(slot.size));
        if (slot.segment != null) _active.add(slot);
        start += _main(slot.size) + (back ? slot.gap : 0);
      }
    }
    _index = SegmentIndex(_slots.length)..reset((i) => _main(_slots[i].size), (i) => _slots[i].gap);
    _changed = false;
    _dirty.clear();
  }

  /// 工作集只有上轮退出、本轮进入/补窗及被内容或显露请求唤醒的槽。
  bool _updateWindow(double cross, double extent, bool reset) {
    final work = {..._dirty, ..._active};
    _dirty.clear();
    _active.clear();
    _walk('layout', _cache, false, (slot, start) {
      if (slot.segment != null) {
        _active.add(slot);
        work.add(slot);
        slot.start = start;
      }
      return false;
    });
    var changed = false;
    var adjust = 0.0;
    for (final slot in work) {
      final i = slot.order;
      if (reset && !_active.contains(slot) && slot.segment?.correction == 0) continue;
      final start = _active.contains(slot) ? slot.start : _leading + _index.start(i);
      final local = _local(slot, start);
      final preceding = i < _view.centerIndex
          ? _zero + _view.anchor * extent - start - _index.extent(i)
          : start - _zero - _view.anchor * extent + _gap;
      if (!reset || slot.local != local) _layoutSlot(slot, cross, extent, local, preceding);
      final length = _main(slot.size);
      if (length != _index.extent(i)) {
        _index.update(i, length, slot.gap);
        changed = true;
      }
      final delta = slot.segment?.correction ?? 0;
      if (delta.abs() > precisionErrorTolerance) adjust = i < _view.centerIndex ? -delta : delta;
    }
    if (adjust != 0) offset.correctBy(adjust);
    return changed || adjust != 0;
  }

  Offset _origin(_SlotBox child, double start) {
    final main = position.reversed ? _extent + _x - start - _index.extent(child.order) : start - _x;
    final h = _view.horizontal;
    final dx = h == null
        ? 0.0
        : h.reversed
        ? h.pixels - h.maxScrollExtent
        : -h.pixels;
    return _vertical ? .new(_padding.left + dx, main) : .new(main, _padding.top);
  }

  bool get _firstOnTop => _view.paintOrder == .firstIsTop;

  @override
  void _paintBody(PaintingContext context, Offset offset) {
    _paintedCommand = position.command;
    _walk('paint', 0, _firstOnTop, (slot, start) {
      if (!slot.size.isEmpty) {
        assert(ViewportProbe.visit('draw'));
        context.paintChild(slot, offset + _origin(slot, start));
      }
      return false;
    });
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) => _walk(
    'hit',
    0,
    !_firstOnTop,
    (slot, start) => result.addWithPaintOffset(
      offset: _origin(slot, start),
      position: position,
      hitTest: (result, local) => slot.hitTest(result, position: local),
    ),
  );

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (child is! _SlotBox) return;
    final origin = _origin(child, _leading + _index.start(child.order));
    transform.translateByDouble(origin.dx, origin.dy, 0, 1);
  }

  @override
  bool paintsChild(RenderBox child) => child is _SlotBox
      ? !child.size.isEmpty &&
            (Offset.zero & size).overlaps(_origin(child, _leading + _index.start(child.order)) & child.size)
      : _refresh?.active ?? false;

  @override
  Rect describeSemanticsClip(RenderObject? child) => (Offset.zero & size).inflate(_cache);

  @override
  void _visitBody(RenderObjectVisitor visitor) {
    _walk('semantics', _cache, false, (slot, _) {
      if (!slot.size.isEmpty) visitor(slot);
      return false;
    });
  }
}
