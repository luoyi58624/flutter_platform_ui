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
      allowCrossOverflow: c.allowCrossOverflow,
      localPixels: c.localPixels - before,
      viewportMainAxisExtent: c.viewportMainAxisExtent,
      cache: c.cache,
      precedingScrollExtent: c.precedingScrollExtent + before,
    );
    item.layout(item is VirtualSegment ? inner : inner.asBoxConstraints(), parentUsesSize: true);
    correction = item is VirtualSegment ? item.correction : 0;
    (item.parentData! as BoxParentData).offset = Offset(p.left, p.top);
    size = vertical
        ? .new(math.max(c.crossAxisExtent, item.size.width + p.horizontal), item.size.height + p.vertical)
        : .new(item.size.width + p.horizontal, math.max(c.crossAxisExtent, item.size.height + p.vertical));
  }
}

/// 普通盒与虚拟区段共用一份主轴位置。交叉轴平移走绘制路径。
class VirtualViewport extends _BoxViewport {
  /// 只在发出行命令时查本层的直接段。允许穿透虚拟留白，不能进入普通子树或嵌套滚动。
  static RenderVirtualItems? findList(RenderObject? root, Key? key) {
    if (root is! _RenderVirtualViewport || !root.attached) return null;
    RenderVirtualItems? result;
    for (final slot in root._slots) {
      RenderBox? item = slot.child;
      while (item is _RenderVirtualPadding) {
        item = item.child;
      }
      if (item is! RenderVirtualItems || !item.attached || !item.isLazyList) continue;
      if (key != null && key != item.listKey) continue;
      if (result != null) return null;
      result = item;
    }
    return result;
  }

  VirtualViewport({
    super.key,
    required super.axisDirection,
    required super.offset,
    required super.dragDevices,
    required List<Widget> segments,
    this.padding = .zero,
    this.spacing = 0,
    this.crossOffset,
    super.clipBehavior = .hardEdge,
    super.hitTestBehavior = .opaque,
    Widget? refresh,
    this.scrollCacheExtent,
    this.paintOrder = .firstIsTop,
  }) : assert(padding.isNonNegative && padding.horizontal.isFinite && padding.vertical.isFinite),
       assert(spacing.isFinite && spacing >= 0),
       super(children: [for (final item in segments) _SegmentSlot(item), ?refresh]);

  /// 全部区段共享的内容内边距，已按阅读方向解析。
  final EdgeInsets padding;
  final double spacing;
  final ScrollHostPosition? crossOffset;
  final ScrollCacheExtent? scrollCacheExtent;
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
  int _business = 0;
  @override
  int get _businessCount => position.semanticChildCount ?? _business;
  double? _width, _limit;
  // 段目录不含首尾留白。所有窗口查询和坐标变换都从第一个段的起点算起。
  double _leading = 0;
  double get _start => _gap + _leading;
  double get _x => offset.pixels - _start;
  EdgeInsets get _padding => _view.padding;
  double get _mainPadding => _vertical ? _padding.vertical : _padding.horizontal;
  double get _crossPadding => _vertical ? _padding.horizontal : _padding.vertical;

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
    final cross = _view.crossOffset;
    if (enable) {
      cross?.addListener(_pan);
    } else {
      cross?.removeListener(_pan);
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
        _view.crossOffset != view.crossOffset ||
        _view.padding != view.padding ||
        _view.spacing != view.spacing ||
        _view.axisDirection != view.axisDirection ||
        _view.offset != view.offset;
    super.update(view);
    if (attached) _watch(true);
    markNeedsLayout();
  }

  /// 只反查一次，随后沿前缀游标行进。反向遍历从右界所在段倒退。
  bool _walk(String phase, double cache, bool reverse, bool Function(_SlotBox, double) visit) {
    if (_slots.isEmpty || !hasSize || size.isEmpty) return false;
    final left = _x - cache;
    final right = left + _extent + 2 * cache;
    var (i, cursor) = _index.locate(reverse ? right : left);
    if (reverse && i == _slots.length) cursor -= _index.span(--i);
    while (i >= 0 && i < _slots.length) {
      assert(ViewportProbe.visit(phase));
      final start = cursor + _index.gap(i);
      final end = cursor + _index.span(i);
      if (reverse ? end <= left : start >= right) break;
      if (start < right && end > left && end > start && visit(_slots[i], start)) return true;
      if (!reverse) {
        cursor = end;
        i++;
      } else if (--i >= 0) {
        cursor -= _index.span(i);
      }
    }
    return false;
  }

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
          return !_active.contains(slot) || !segment.canPan(_x - start - slot.local);
        });
    if (missed || seen != _active.length) markNeedsLayout();
    super._onScroll();
  }

  void _pan() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  double _cross(Size size) => _vertical ? size.width : size.height;
  // 普通项继承受限交叉轴的最小值和最大值；溢出时两轴都按自然尺寸排版。
  BoxConstraints _ordinary(BoxConstraints parent) {
    if (_view.crossOffset != null) return const .new();
    final inner = _inner(parent);
    return _vertical ? inner.widthConstraints() : inner.heightConstraints();
  }

  BoxConstraints _inner(BoxConstraints parent) => _padding == .zero ? parent : parent.deflate(_padding);

  /// 固有尺寸只询问普通项，不为回答尺寸查询挂载虚拟行。
  double _intrinsic(Axis direction, double limit, double Function(RenderBox, double) measure) {
    final horizontal = direction == .horizontal;
    final inner = math.max(0.0, limit - (horizontal ? _padding.vertical : _padding.horizontal));
    var extent = 0.0;
    var started = false;
    for (var box = firstChild; box is _SlotBox; box = childAfter(box)) {
      if (!box.participates || box.segment != null) continue;
      final value = measure(box, inner);
      extent = direction == axis ? extent + value + (started ? _view.spacing : 0) : math.max(extent, value);
      started = true;
    }
    return extent + (horizontal ? _padding.horizontal : _padding.vertical);
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      _intrinsic(.horizontal, height, (box, h) => box.getMinIntrinsicWidth(h));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _intrinsic(.horizontal, height, (box, h) => box.getMaxIntrinsicWidth(h));

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsic(.vertical, width, (box, w) => box.getMinIntrinsicHeight(w));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsic(.vertical, width, (box, w) => box.getMaxIntrinsicHeight(w));

  @override
  bool get _needsClip =>
      super._needsClip &&
      (_refresh?.active == true ||
          offset.pixels != 0 ||
          _contentExtent > _extent ||
          _widest + _crossPadding > _cross(size) ||
          (_view.crossOffset?.pixels ?? 0) != 0);

  double _widest = 0;
  @override
  Size _measure(BoxConstraints constraints, {required bool dry}) {
    var main = _contentExtent;
    var cross = _widest;
    if (dry && !constraints.isTight) {
      final inner = _ordinary(constraints);
      main = _mainPadding;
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
    cross += _crossPadding;
    return constraints.constrain(_vertical ? .new(cross, main) : .new(main, cross));
  }

  /// 局部坐标以本段的生长方向为正；反向只在投影时翻转一次。
  void _layoutSlot(_SlotBox slot, double cross, double extent, double local, double preceding) {
    final segment = slot.segment;
    if (segment == null) {
      slot.layout(_ordinary(constraints), parentUsesSize: true);
      return;
    }
    if (!cross.isFinite || segment.lazy && !extent.isFinite) {
      throw FlutterError('虚拟段需要有限的交叉轴；按需构建还需要有限的主轴窗口。');
    }
    slot.local = local;
    slot.layout(
      VirtualConstraints(
        position: position,
        axisDirection: axisDirection,
        crossAxisDirection: !_vertical
            ? .down
            : _textDirection == .rtl
            ? .left
            : .right,
        crossAxisExtent: cross,
        allowCrossOverflow: _view.crossOffset != null,
        localPixels: local,
        viewportMainAxisExtent: extent,
        cache: _cache,
        precedingScrollExtent: preceding,
      ),
      parentUsesSize: true,
    );
  }

  @override
  void performLayout() => _layoutSegments();

  int _paintedCommand = -1;
  double? _minCross;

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
    final first = _index.locate(_x).$1;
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
    return (_slots[i], _leading + _index.start(i));
  }

  void _layoutSegments() {
    final reading = _readingAnchor();
    var reference = reading?.$2 ?? 0;
    // 先用上一轮的起边记录阅读锚点，再切换到新边距。反向只改变起边，不翻转物理边距。
    _leading = switch (axisDirection) {
      .down => _padding.top,
      .up => _padding.bottom,
      .right => _padding.left,
      .left => _padding.right,
    };
    final limit = _vertical ? constraints.maxHeight : constraints.maxWidth;
    // 轨道按视口的有限预算排版，不继承普通项放开的上限。
    final inner = _inner(constraints);
    final cross = _cross(inner.biggest);
    final minCross = _cross(inner.smallest);
    final h = _view.crossOffset;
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
        _minCross != minCross ||
        _dirty.any((slot) => slot.inFlow != slot.participates || slot.count != (slot.segment?.businessCount ?? 1));
    _minCross = minCross;
    var extent = limit;
    // 区段实测纠偏、尾部收缩与选区变化在同一帧收敛，不发送额外滚动事件。
    var pass = 0;
    while (true) {
      if (++pass > 32) {
        throw StateError('虚拟段 ${reading?.$1.order} 未收敛：offset=${offset.pixels} viewport=$extent 总长=$_contentExtent');
      }
      final reset = _changed;
      _width = cross;
      _limit = limit;
      if (reset) {
        _reset(cross, extent);
      }
      _contentExtent = _index.total + _mainPadding;
      size = _measure(constraints, dry: false);
      if (extent != _extent) {
        extent = _extent;
        continue;
      }
      if (reading != null) {
        final i = reading.$1.order;
        final point = _leading + _index.start(i);
        if ((point - reference).abs() > precisionErrorTolerance) offset.correctBy(point - reference);
        reference = point;
      }
      if (_updateWindow(cross, extent, reset)) continue;
      if (h != null) {
        h.applyDimensions(viewport: _cross(size), max: math.max(0, _widest + _crossPadding - _cross(size)));
      }
      refresh?.layout(BoxConstraints.tight(size));
      if (!offset.applyDimensions(viewport: extent, max: math.max(0.0, _contentExtent + gap - extent))) {
        continue;
      }
      if (!_syncSelection()) break;
    }
  }

  /// 仅结构和约束换代重建目录。普通项全部实测，远端懒段只报估值。
  void _reset(double cross, double extent) {
    _slots.clear();
    _active.clear();
    _widest = 0;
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
    var start = _start;
    for (final slot in _slots) {
      start += slot.gap;
      _layoutSlot(slot, cross, extent, offset.pixels - start, start);
      _widest = math.max(_widest, _cross(slot.size));
      if (slot.segment != null) _active.add(slot);
      start += _main(slot.size);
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
    var changed = false, remeasureCross = false;
    var adjust = 0.0;
    for (final slot in work) {
      final i = slot.order;
      if (reset && !_active.contains(slot) && slot.segment?.correction == 0) continue;
      final start = _active.contains(slot) ? slot.start : _index.start(i);
      final local = _x - start;
      if (!reset || slot.local != local) {
        final previous = _cross(slot.size);
        _layoutSlot(slot, cross, extent, local, start + _start);
        final next = _cross(slot.size);
        if (next > _widest) {
          _widest = next;
          changed = true;
        } else if (previous == _widest && next < previous) {
          remeasureCross = true;
        }
      }
      final length = _main(slot.size);
      if (length != _index.extent(i)) {
        _index.update(i, length, slot.gap);
        changed = true;
      }
      final delta = slot.segment?.correction ?? 0;
      if (delta.abs() > precisionErrorTolerance) adjust = delta;
    }
    // 一批旧最大项变窄也只扫描一次；纯滚动不扫描常驻项。
    if (remeasureCross) {
      _widest = _slots.fold(0.0, (value, item) => math.max(value, _cross(item.size)));
      changed = true;
    }
    if (adjust != 0) offset.correctBy(adjust);
    return changed || adjust != 0;
  }

  Offset _origin(_SlotBox child, double start) {
    final main = position.reversed ? _extent + _x - start - _index.extent(child.order) : start - _x;
    final h = _view.crossOffset;
    final cross = h != null && h.reversed
        ? h.pixels + _cross(size) - _cross(child.size) - (_vertical ? _padding.right : _padding.bottom)
        : (_vertical ? _padding.left : _padding.top) - (h?.pixels ?? 0);
    return _vertical ? .new(cross, main) : .new(main, cross);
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
    final origin = _origin(child, _index.start(child.order));
    transform.translateByDouble(origin.dx, origin.dy, 0, 1);
  }

  @override
  bool paintsChild(RenderBox child) => child is _SlotBox
      ? !child.size.isEmpty && (Offset.zero & size).overlaps(_origin(child, _index.start(child.order)) & child.size)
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
