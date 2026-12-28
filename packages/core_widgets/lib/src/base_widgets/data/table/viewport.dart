part of 'table.dart';

// 表格唯一的视口。
//
// 纵向：视口按纵向偏移只挂载可见的行。每一行都是一个视口宽的子项（行 Div 承载
// 行样式、悬停与事件，里面是一条行线 _TableLine）。
// 横向：行线按横向偏移只挂载可见的列。左右固定列始终挂载并钉在视口两侧，中间列
// 随横向偏移平移并裁到固定列之间。
//
// 两层用的是同一套「布局期按下标对齐挂载集」的机制（_LazyHost / _LazyElement /
// _RenderLazyBox），列几何由 _TableGrid 统一解析，所有行线共享。

// ───────────────────────────── 按下标惰性挂载 ─────────────────────────────

/// 子项按整数下标惰性挂载的宿主：渲染对象在布局期声明需要哪些下标。
abstract class _LazyHost extends RenderObjectWidget {
  const _LazyHost();

  /// 构建 [index] 处的子项；返回 null 表示该下标不挂载。
  Widget? buildSlot(BuildContext context, int index);

  @override
  _LazyElement createElement() => _LazyElement(this);
}

class _LazyElement extends RenderObjectElement {
  _LazyElement(_LazyHost super.widget);

  final SplayTreeMap<int, Element> _children = SplayTreeMap<int, Element>();

  /// 宿主配置更新后，已挂载的子项要在下一次布局时用新配置重建。
  bool _stale = true;

  @override
  _RenderLazyBox get renderObject => super.renderObject as _RenderLazyBox;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    renderObject._host = this;
  }

  @override
  void unmount() {
    renderObject._host = null;
    super.unmount();
  }

  @override
  void update(_LazyHost newWidget) {
    super.update(newWidget);
    _invalidate();
  }

  @override
  void performRebuild() {
    super.performRebuild();
    _invalidate();
  }

  void _invalidate() {
    _stale = true;
    renderObject.markNeedsLayout();
  }

  /// 把挂载集对齐到 [wanted]。同一业务 Key 在新挂载集里移位时复用原元素，
  /// 排序、固定行和列重排不会把仍可见的编辑器当成另一个下标重新挂载。
  void sync(Set<int> wanted) {
    owner!.buildScope(this, () {
      final host = widget as _LazyHost;
      // 单纯滚动不需要按 Key 重排或逐项调用 updateChild，只处理进出窗口的单元格。
      if (!_stale || _children.isEmpty) {
        _stale = false;
        _children.removeWhere((i, child) {
          if (wanted.contains(i)) return false;
          updateChild(child, null, i);
          return true;
        });
        for (final i in wanted) {
          if (_children.containsKey(i)) continue;
          final child = host.buildSlot(this, i);
          if (child != null) _children[i] = updateChild(null, child, i)!;
        }
        return;
      }
      final previous = Map<int, Element>.of(_children);
      final keyed = <Key, Element>{
        for (final child in previous.values)
          if (child.widget.key != null) child.widget.key!: child,
      };
      final claimed = <Element>{};
      final pending = <int, (Element?, Widget)>{};
      for (final index in wanted) {
        final child = host.buildSlot(this, index);
        if (child == null) continue;
        final candidate = child.key == null ? previous[index] : keyed[child.key];
        final current = candidate != null && Widget.canUpdate(candidate.widget, child) && claimed.add(candidate)
            ? candidate
            : null;
        pending[index] = (current, child);
      }
      for (final entry in previous.entries) {
        if (!claimed.contains(entry.value)) updateChild(entry.value, null, entry.key);
      }
      _children.clear();
      for (final entry in pending.entries) {
        final index = entry.key;
        final (current, child) = entry.value;
        final next = updateChild(current, child, index);
        if (next == null) {
          _children.remove(index);
        } else {
          _children[index] = next;
        }
      }
      _stale = false;
    });
  }

  @override
  void visitChildren(ElementVisitor visitor) => _children.values.toList().forEach(visitor);

  @override
  void forgetChild(Element child) {
    _children.remove(child.slot);
    super.forgetChild(child);
  }

  @override
  void insertRenderObjectChild(RenderBox child, int slot) => renderObject._insert(slot, child);

  @override
  void moveRenderObjectChild(RenderBox child, int oldSlot, int newSlot) => renderObject._move(child, oldSlot, newSlot);

  @override
  void removeRenderObjectChild(RenderBox child, int slot) => renderObject._remove(slot, child);
}

class _SlotData extends BoxParentData {
  int slot = 0;
}

/// 按下标持有子项的渲染对象；子项的位置由子类在绘制与命中时给出。
abstract class _RenderLazyBox extends RenderBox {
  _LazyElement? _host;

  final SplayTreeMap<int, RenderBox> _slots = SplayTreeMap<int, RenderBox>();

  /// 在布局回调里对齐挂载集；[before] 在同一个回调里先执行，可以标脏后代。
  void syncSlots(Set<int> wanted, [VoidCallback? before]) {
    invokeLayoutCallback<BoxConstraints>((_) {
      before?.call();
      _host?.sync(wanted);
    });
  }

  /// 子项在本对象坐标系里的绘制位置。
  Offset slotOffset(int slot, RenderBox child);

  void _insert(int slot, RenderBox child) {
    _slots[slot] = child;
    adoptChild(child);
    (child.parentData! as _SlotData).slot = slot;
  }

  void _move(RenderBox child, int oldSlot, int newSlot) {
    if (identical(_slots[oldSlot], child)) _slots.remove(oldSlot);
    _slots[newSlot] = child;
    (child.parentData! as _SlotData).slot = newSlot;
    markNeedsLayout();
  }

  void _remove(int slot, RenderBox child) {
    if (identical(_slots[slot], child)) _slots.remove(slot);
    dropChild(child);
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SlotData) child.parentData = _SlotData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (final child in _slots.values) {
      child.attach(owner);
    }
  }

  @override
  void detach() {
    super.detach();
    for (final child in _slots.values) {
      child.detach();
    }
  }

  @override
  void redepthChildren() => _slots.values.forEach(redepthChild);

  @override
  void visitChildren(RenderObjectVisitor visitor) => _slots.values.toList().forEach(visitor);

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final offset = slotOffset((child.parentData! as _SlotData).slot, child);
    transform.translateByDouble(offset.dx, offset.dy, 0, 1);
  }

  bool _hitSlot(BoxHitTestResult result, Offset position, int slot, RenderBox child) => result.addWithPaintOffset(
    offset: slotOffset(slot, child),
    position: position,
    hitTest: (result, position) => child.hitTest(result, position: position),
  );

  @override
  List<DiagnosticsNode> debugDescribeChildren() => [
    for (final entry in _slots.entries) entry.value.toDiagnosticsNode(name: 'slot ${entry.key}'),
  ];
}

// ───────────────────────────────── 列几何 ─────────────────────────────────

/// 一列的宽度输入。
@immutable
class _TableColumnSpec {
  const _TableColumnSpec({this.width, required this.minWidth, this.flex = 1});

  /// 定宽；null 表示在表格比视口窄时按 [flex] 分配剩余宽度。
  final double? width;

  /// 未定宽时的最小宽度，表格溢出视口时就取这个值。
  final double minWidth;

  /// 分配剩余宽度的权重。
  final double flex;

  @override
  bool operator ==(Object other) =>
      other is _TableColumnSpec && other.width == width && other.minWidth == minWidth && other.flex == flex;

  @override
  int get hashCode => Object.hash(width, minWidth, flex);
}

/// 全表共享的列几何与横向状态：列宽、固定带、横向偏移、拖拽中的列宽与换序位移。
///
/// 列按显示顺序排列：左固定列、中间列、右固定列。坐标一律是视口坐标系里的 x。
class _TableGrid {
  List<_TableColumnSpec> _columns = const [];
  Float64List _prefixes = Float64List(1);
  bool _widthsDirty = true;
  double _lastPan = .nan;
  (int, int) _middle = (0, 0);
  Set<int>? _visibleColumns;

  /// 普通数据行共享同一组可见列。列边界没跨过时，不为每行重复建集合。
  Set<int> visibleColumns((int, int) middle) => _visibleColumns ??= {
    for (var i = 0; i < leftCount; i++) i,
    for (var i = middle.$1; i < middle.$2; i++) i,
    for (var i = middleEnd; i < columnCount; i++) i,
  };

  /// 左固定列数。
  int leftCount = 0;

  /// 右固定列数。
  int rightCount = 0;

  /// 视口宽度。
  double viewportWidth = 0;

  /// 列几何每变化一次递增，行线据此判断是否需要重新布局。
  int generation = 0;

  /// 横向滚动偏移。
  ScrollHostPosition? horizontal;

  /// 当前挂载的视口。
  _RenderTableViewport? viewport;

  /// 当前挂载的全部行线。
  final Set<_RenderTableLine> lines = HashSet<_RenderTableLine>.identity();

  /// 拖拽调宽过程中的列宽，下标是显示列号；提交后清空。
  final Map<int, double> liveWidths = <int, double>{};

  /// 固定列内缘分隔线颜色。
  Color? dividerColor;

  /// 固定列内缘分隔线宽度。
  double dividerWidth = 1;

  /// 固定列在遮挡一侧的阴影。
  List<BoxShadow>? shadow;

  int get columnCount => _columns.length;

  /// 右固定列的起始列号，也是中间列的结束列号。
  int get middleEnd => columnCount - rightCount;

  double get totalWidth => _prefixes[columnCount];

  double get leftWidth => _prefixes[leftCount];

  double get rightWidth => totalWidth - _prefixes[middleEnd];

  /// 右固定带的左缘：表格比视口宽时贴在视口右侧。
  double get rightBandX => math.min(viewportWidth, totalWidth) - rightWidth;

  double get maxPan => math.max(0, totalWidth - viewportWidth);

  double get pan => horizontal?.pixels ?? 0;

  bool get banded => leftCount > 0 || rightCount > 0;

  /// 列宽都取定宽或最小宽度时的总宽，表格在无界宽度下就按它排版。
  double get naturalWidth {
    var result = 0.0;
    for (var index = 0; index < _columns.length; index++) {
      result += liveWidths[index] ?? _columns[index].width ?? _columns[index].minWidth;
    }
    return result;
  }

  double widthOf(int start, [int? end]) => _prefixes[end ?? start + 1] - _prefixes[start];

  /// 未平移时列在内容里的左缘。
  double contentX(int column) => _prefixes[column];

  /// 列在视口里的左缘。
  double x(int column) {
    if (column < leftCount) return _prefixes[column];
    if (column >= middleEnd) return rightBandX + _prefixes[column] - _prefixes[middleEnd];
    return _prefixes[column] - pan;
  }

  /// 更新列配置；内容没变时不触发布局。
  void configure(List<_TableColumnSpec> columns, {required int leftCount, required int rightCount}) {
    if (this.leftCount == leftCount && this.rightCount == rightCount && listEquals(_columns, columns)) return;
    _columns = columns;
    this.leftCount = leftCount;
    this.rightCount = rightCount;
    liveWidths.clear();
    clearReorder();
    // 前缀和先按新列数占位，新一轮布局解析之前读取列几何不会越界。
    _prefixes = Float64List(columns.length + 1);
    _widthsDirty = true;
    _visibleColumns = null;
    _lastPan = .nan;
    generation++;
    viewport?.markNeedsLayout();
  }

  /// 更新固定带的分隔线与阴影。
  void decorate({Color? dividerColor, required double dividerWidth, List<BoxShadow>? shadow}) {
    if (this.dividerColor == dividerColor && this.dividerWidth == dividerWidth && identical(this.shadow, shadow)) {
      return;
    }
    this.dividerColor = dividerColor;
    this.dividerWidth = dividerWidth;
    this.shadow = shadow;
    _repaintLines();
  }

  /// 按视口宽度解析列宽。
  ///
  /// 总宽不小于视口时每列取定宽或最小宽度，由横向滚动承接溢出；
  /// 小于视口时未定宽的列按权重分配剩余宽度，分到的宽度低于最小宽度的列钉在最小宽度上。
  void resolve(double width) {
    // 纵向滑动不改变列宽。不要在每次换行时扫描全部列、重建前缀和。
    if (!_widthsDirty && width == viewportWidth) return;
    _widthsDirty = false;
    _lastPan = .nan;
    final count = _columns.length;
    final widths = Float64List(count);
    if (!width.isFinite || naturalWidth >= width) {
      for (var index = 0; index < count; index++) {
        widths[index] = liveWidths[index] ?? _columns[index].width ?? _columns[index].minWidth;
      }
    } else {
      var pool = width;
      var poolFlex = 0.0;
      final pending = <int>[];
      for (var index = 0; index < count; index++) {
        final fixed = liveWidths[index] ?? _columns[index].width;
        if (fixed != null) {
          widths[index] = fixed;
          pool -= fixed;
        } else {
          pending.add(index);
          poolFlex += _columns[index].flex;
        }
      }
      var changed = true;
      while (changed && pending.isNotEmpty) {
        changed = false;
        for (var cursor = pending.length - 1; cursor >= 0; cursor--) {
          final column = _columns[pending[cursor]];
          if (pool * column.flex / poolFlex >= column.minWidth) continue;
          widths[pending[cursor]] = column.minWidth;
          pool = math.max(pool - column.minWidth, 0);
          poolFlex -= column.flex;
          pending.removeAt(cursor);
          changed = true;
        }
      }
      for (final index in pending) {
        widths[index] = pool * _columns[index].flex / poolFlex;
      }
    }
    final prefixes = Float64List(count + 1);
    var same = viewportWidth == width && prefixes.length == _prefixes.length;
    for (var index = 0; index < count; index++) {
      prefixes[index + 1] = prefixes[index] + widths[index];
      if (same && prefixes[index + 1] != _prefixes[index + 1]) same = false;
    }
    if (same) return;
    viewportWidth = width;
    _prefixes = prefixes;
    generation++;
  }

  /// 开始拖拽调宽，返回该列当前宽度。
  ///
  /// 表格没有溢出视口时，其余未定宽的列先钉在当前宽度上，拖动过程中它们不会跟着重新分配。
  double beginResize(int column) {
    if (naturalWidth < viewportWidth) {
      for (var index = 0; index < _columns.length; index++) {
        if (_columns[index].width == null) liveWidths.putIfAbsent(index, () => widthOf(index));
      }
    }
    return widthOf(column);
  }

  /// 拖拽过程中更新列宽。
  void resize(int column, double width) {
    if (liveWidths[column] == width) return;
    liveWidths[column] = width;
    _widthsDirty = true;
    viewport?.markNeedsLayout();
  }

  /// 结束拖拽调宽并清空过程中的列宽。
  void endResize() {
    if (liveWidths.isEmpty) return;
    liveWidths.clear();
    _widthsDirty = true;
    viewport?.markNeedsLayout();
  }

  /// 当前横向偏移下与中间可见区域相交的中间列范围，半开区间。
  (int, int) get visibleMiddle {
    // 表头、固定行与所有数据行共用这一次二分结果。
    final x = pan;
    if (_lastPan == x) return _middle;
    _lastPan = x;
    final x0 = x + leftWidth;
    final x1 = x + rightBandX;
    var low = leftCount;
    var high = middleEnd;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (_prefixes[middle + 1] > x0) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    final start = low;
    high = middleEnd;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (_prefixes[middle] >= x1) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    final next = (start, low);
    if (_middle != next) _visibleColumns = null;
    return _middle = next;
  }

  /// 横向偏移变化：可见列变了的行线重新布局，其余只重绘。
  void panned() {
    for (final line in lines) {
      if (line.stale) {
        line.markNeedsLayout();
      } else {
        line
          ..markNeedsPaint()
          ..markNeedsSemanticsUpdate();
      }
    }
  }

  /// 把列几何或可见列已经变化的行线标脏；只在视口的布局回调里调用。
  void invalidateStaleLines() {
    for (final line in lines) {
      if (line.stale) line.markNeedsLayout();
    }
  }

  void _repaintLines() {
    for (final line in lines) {
      line
        ..markNeedsPaint()
        ..markNeedsSemanticsUpdate();
    }
  }

  // ── 表头换序：拖动的列组跟手位移，被越过的列动画让位 ──

  static const Duration _reorderDuration = Duration(milliseconds: 130);

  int _sourceStart = -1;
  int _sourceEnd = -1;
  int _targetStart = -1;
  int _targetEnd = -1;
  double _sourceShift = 0;
  double _sourceFrom = 0;
  double _sourceTo = 0;
  bool _animateSource = false;
  Map<int, double> _shifts = const <int, double>{};
  Map<int, double> _shiftsFrom = const <int, double>{};
  Map<int, double> _shiftsTo = const <int, double>{};
  Ticker? _ticker;
  VoidCallback? _settled;

  bool get reordering => _sourceStart >= 0;

  /// 开始拖动显示列范围 [start, end)。
  void beginReorder(int start, int end) {
    clearReorder();
    _sourceStart = _targetStart = start;
    _sourceEnd = _targetEnd = end;
    _repaintLines();
  }

  /// 更新跟手位移与当前落点列组。
  void updateReorder({required double shift, required int targetStart, required int targetEnd}) {
    if (!reordering) return;
    _sourceShift = shift;
    if (_targetStart == targetStart && _targetEnd == targetEnd) {
      _repaintLines();
      return;
    }
    _targetStart = targetStart;
    _targetEnd = targetEnd;
    _animate(_reorderEnd().shifts, animateSource: false);
  }

  /// 松手后把拖动的列组吸附到落点，动画结束后回调。
  void settleReorder(VoidCallback onSettled) {
    if (!reordering) return onSettled();
    final end = _reorderEnd();
    _animate(end.shifts, sourceTo: end.source, animateSource: true, onSettled: onSettled);
  }

  /// 取消换序，全部列回到原位后回调。
  void cancelReorder(VoidCallback onSettled) {
    if (!reordering) return onSettled();
    _animate(const <int, double>{}, sourceTo: 0, animateSource: true, onSettled: onSettled);
  }

  /// 立即清除换序位移。
  void clearReorder() {
    final active = reordering;
    _ticker?.stop();
    _settled = null;
    _sourceStart = _sourceEnd = _targetStart = _targetEnd = -1;
    _sourceShift = _sourceFrom = _sourceTo = 0;
    _animateSource = false;
    _shifts = _shiftsFrom = _shiftsTo = const <int, double>{};
    if (active) _repaintLines();
  }

  /// 落到当前目标后每列的最终位移。
  ({Map<int, double> shifts, double source}) _reorderEnd() {
    final sourceWidth = widthOf(_sourceStart, _sourceEnd);
    if (_targetStart > _sourceStart) {
      return (
        shifts: {for (var index = _sourceEnd; index < _targetEnd; index++) index: -sourceWidth},
        source: _prefixes[_targetEnd] - _prefixes[_sourceEnd],
      );
    }
    if (_targetStart < _sourceStart) {
      return (
        shifts: {for (var index = _targetStart; index < _sourceStart; index++) index: sourceWidth},
        source: _prefixes[_targetStart] - _prefixes[_sourceStart],
      );
    }
    return (shifts: const <int, double>{}, source: 0);
  }

  void _animate(Map<int, double> to, {double? sourceTo, required bool animateSource, VoidCallback? onSettled}) {
    _ticker?.stop();
    _shiftsFrom = _shifts;
    _shiftsTo = to;
    _sourceFrom = _sourceShift;
    _sourceTo = sourceTo ?? _sourceShift;
    _animateSource = animateSource;
    _settled = onSettled;
    (_ticker ??= Ticker(_tick)).start();
  }

  void _tick(Duration elapsed) {
    final progress = elapsed.inMicroseconds / _reorderDuration.inMicroseconds;
    final t = Curves.easeOutCubic.transform(progress.clamp(0.0, 1.0));
    _shifts = {
      for (final index in {..._shiftsFrom.keys, ..._shiftsTo.keys})
        index: ui.lerpDouble(_shiftsFrom[index] ?? 0, _shiftsTo[index] ?? 0, t)!,
    };
    if (_animateSource) _sourceShift = ui.lerpDouble(_sourceFrom, _sourceTo, t)!;
    _repaintLines();
    if (progress < 1) return;
    _ticker?.stop();
    final settled = _settled;
    _settled = null;
    settled?.call();
  }

  /// 覆盖列范围 [start, end) 的单元格是否属于正在拖动的列组。
  bool lifted(int start, int end) => reordering && start >= _sourceStart && end <= _sourceEnd;

  /// 覆盖列范围 [start, end) 的单元格的换序位移；跨越位移不一致的列时不动。
  double shiftOf(int start, int end) {
    if (!reordering) return 0;
    if (lifted(start, end)) return _sourceShift;
    final first = _shifts[start] ?? 0;
    for (var index = start + 1; index < end; index++) {
      if (((_shifts[index] ?? 0) - first).abs() > precisionErrorTolerance) return 0;
    }
    return first;
  }

  void dispose() {
    _ticker?.dispose();
    _ticker = null;
    _settled = null;
  }
}

// ───────────────────────────────── 行线 ─────────────────────────────────

/// 一行单元格：按共享列几何摆放，横向只挂载固定列与可见的中间列。
class _TableLine extends _LazyHost {
  const _TableLine({
    required this.grid,
    required this.height,
    this.minHeight = 0,
    required this.count,
    this.spans,
    required this.builder,
  });

  final _TableGrid grid;

  /// 行高；null 表示按内容实测，此时全部列都要挂载，行高取最高的单元格。
  final double? height;

  /// 按内容实测时的最小行高。
  final double minHeight;

  /// 单元格数量。
  final int count;

  /// 每个单元格覆盖的显示列范围（半开区间）；null 表示第 n 个单元格就是第 n 列。
  final List<(int, int)>? spans;

  /// 构建第 n 个单元格。
  final IndexedWidgetBuilder builder;

  @override
  Widget? buildSlot(BuildContext context, int index) => builder(context, index);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTableLine(grid)
    ..height = height
    ..minHeight = minHeight
    ..count = count
    ..spans = spans;

  @override
  void updateRenderObject(BuildContext context, _RenderTableLine renderObject) {
    renderObject
      ..grid = grid
      ..height = height
      ..minHeight = minHeight
      ..count = count
      ..spans = spans;
  }
}

class _RenderTableLine extends _RenderLazyBox {
  _RenderTableLine(this._grid);

  _TableGrid _grid;

  set grid(_TableGrid value) {
    if (identical(_grid, value)) return;
    if (attached) {
      _grid.lines.remove(this);
      value.lines.add(this);
    }
    _grid = value;
    markNeedsLayout();
  }

  double? _height;

  set height(double? value) {
    if (_height == value) return;
    _height = value;
    markNeedsLayout();
  }

  double _minHeight = 0;

  set minHeight(double value) {
    if (_minHeight == value) return;
    _minHeight = value;
    markNeedsLayout();
  }

  int _count = 0;

  set count(int value) {
    if (_count == value) return;
    _count = value;
    markNeedsLayout();
  }

  List<(int, int)>? _spans;

  set spans(List<(int, int)>? value) {
    if (identical(_spans, value)) return;
    _spans = value;
    markNeedsLayout();
  }

  int _laidGeneration = -1;
  (int, int) _laidMiddle = (0, 0);
  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  (int, int) _span(int cell) => _spans?[cell] ?? (cell, cell + 1);

  bool _inMiddle(int start, int end) => start >= _grid.leftCount && end <= _grid.middleEnd;

  /// 列几何或可见列是否在上次布局之后变过。
  bool get stale => _laidGeneration != _grid.generation || (_height != null && _laidMiddle != _grid.visibleMiddle);

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _grid.lines.add(this);
  }

  @override
  void detach() {
    _grid.lines.remove(this);
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  Offset slotOffset(int slot, RenderBox child) {
    final (start, end) = _span(slot);
    return Offset(_grid.x(start) + _grid.shiftOf(start, end), 0);
  }

  @override
  void performLayout() {
    final grid = _grid;
    final middle = grid.visibleMiddle;
    final measured = _height == null;
    final cells = math.min(_count, _spans?.length ?? grid.columnCount);
    if (measured) {
      // 自适应行高必须看到每个单元格。
      syncSlots({for (var i = 0; i < cells; i++) i});
    } else if (_spans == null && cells == grid.columnCount) {
      syncSlots(grid.visibleColumns(middle));
    } else {
      // 固定列和当前可见列组成至多三个连续区间；不遍历中间被裁掉的列。
      syncSlots({
        for (var cell = 0, end = _until(grid.leftCount, cells); cell < end; cell++) cell,
        for (var cell = _from(middle.$1, cells), end = _until(middle.$2, cells); cell < end; cell++) cell,
        for (var cell = _from(grid.middleEnd, cells); cell < cells; cell++) cell,
      });
    }
    _laidGeneration = grid.generation;
    _laidMiddle = middle;
    var height = _height ?? _minHeight;
    if (measured) {
      for (final entry in _slots.entries) {
        final (start, end) = _span(entry.key);
        final width = grid.widthOf(start, end);
        entry.value.layout(
          BoxConstraints(minWidth: width, maxWidth: width, minHeight: _minHeight),
          parentUsesSize: true,
        );
        height = math.max(height, entry.value.size.height);
      }
    }
    for (final entry in _slots.entries) {
      final (start, end) = _span(entry.key);
      entry.value.layout(BoxConstraints.tightFor(width: grid.widthOf(start, end), height: height));
    }
    size = constraints.constrain(Size(grid.viewportWidth, height));
  }

  // 普通单元格与列一一对应；只有多级表头需要在有序、互不相交的跨列范围里找边界。
  int _from(int column, int count) => _bound(column, count, true);
  int _until(int column, int count) => _bound(column, count, false);
  int _bound(int column, int count, bool first) {
    final spans = _spans;
    if (spans == null) return math.min(column, count);
    var low = 0, high = count;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (first ? spans[mid].$2 <= column : spans[mid].$1 < column) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _height ?? _minHeight;

  @override
  double computeMaxIntrinsicHeight(double width) => _height ?? _minHeight;

  @override
  void paint(PaintingContext context, Offset offset) {
    final grid = _grid;
    // 中间列裁到固定列之间，固定列下面不会出现中间列的内容，行背景自然透到固定列上。
    final clipped = grid.banded || grid.maxPan > 0 || grid.reordering;
    if (clipped) {
      final window = Rect.fromLTRB(grid.leftWidth, 0, math.max(grid.leftWidth, grid.rightBandX), size.height);
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        window,
        (context, offset) => _paintCells(context, offset, middle: true),
        oldLayer: _clip.layer,
      );
    } else {
      _clip.layer = null;
      _paintCells(context, offset, middle: true);
    }
    if (!grid.banded) return;
    _paintShadow(context.canvas, offset);
    _paintCells(context, offset, middle: false);
    _paintDivider(context.canvas, offset);
  }

  void _paintCells(PaintingContext context, Offset offset, {required bool middle}) {
    // 正在拖动的列组最后画，盖在让位的列上面。
    for (final lifted in const [false, true]) {
      for (final entry in _slots.entries) {
        final (start, end) = _span(entry.key);
        if (_inMiddle(start, end) != middle || _grid.lifted(start, end) != lifted) continue;
        context.paintChild(entry.value, offset + slotOffset(entry.key, entry.value));
      }
    }
  }

  /// 固定列在遮挡一侧的阴影：只落在中间区域，纵向外延后裁回本行，逐行拼成连续的一列。
  void _paintShadow(Canvas canvas, Offset offset) {
    final grid = _grid;
    final shadows = grid.shadow;
    if (shadows == null || shadows.isEmpty) return;
    final window = Rect.fromLTRB(grid.leftWidth, 0, math.max(grid.leftWidth, grid.rightBandX), size.height);
    void draw(Rect band) {
      canvas
        ..save()
        ..clipRect(window.shift(offset));
      for (final shadow in shadows) {
        final extend = shadow.blurSigma * 3 + shadow.offset.dy.abs();
        final source = band.shift(offset + shadow.offset).inflate(shadow.spreadRadius);
        canvas.drawRect(
          Rect.fromLTRB(source.left, source.top - extend, source.right, source.bottom + extend),
          shadow.toPaint(),
        );
      }
      canvas.restore();
    }

    final pan = grid.pan;
    if (grid.leftCount > 0 && pan > 0.5) draw(Rect.fromLTWH(0, 0, grid.leftWidth, size.height));
    if (grid.rightCount > 0 && pan < grid.maxPan - 0.5) {
      draw(Rect.fromLTWH(grid.rightBandX, 0, grid.rightWidth, size.height));
    }
  }

  /// 固定列内缘的分隔线，盖住中间首列自己的左边线，避免两条线并排。
  void _paintDivider(Canvas canvas, Offset offset) {
    final grid = _grid;
    final color = grid.dividerColor;
    if (color == null || grid.dividerWidth <= 0) return;
    final paint = Paint()..color = color;
    if (grid.leftCount > 0) {
      canvas.drawRect(Rect.fromLTWH(offset.dx + grid.leftWidth, offset.dy, grid.dividerWidth, size.height), paint);
    }
    if (grid.rightCount > 0) {
      canvas.drawRect(Rect.fromLTWH(offset.dx + grid.rightBandX, offset.dy, grid.dividerWidth, size.height), paint);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final grid = _grid;
    bool hit({required bool middle}) {
      for (final lifted in const [true, false]) {
        for (final slot in _slots.keys.toList().reversed) {
          final (start, end) = _span(slot);
          if (_inMiddle(start, end) != middle || grid.lifted(start, end) != lifted) continue;
          if (_hitSlot(result, position, slot, _slots[slot]!)) return true;
        }
      }
      return false;
    }

    if (grid.banded) {
      if (hit(middle: false)) return true;
      if (position.dx < grid.leftWidth || position.dx >= grid.rightBandX) return false;
    }
    return hit(middle: true);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) {
    final (start, end) = _span((child.parentData! as _SlotData).slot);
    if (!_inMiddle(start, end)) return null;
    return Rect.fromLTRB(_grid.leftWidth, 0, math.max(_grid.leftWidth, _grid.rightBandX), size.height);
  }
}

// ───────────────────────────────── 行高模型 ─────────────────────────────────

/// 数据行的纵向位置：绝大多数行等高，只记录与默认行高不同的行。
///
/// 高度不同的行有两个来源：调用方给定的行高，以及布局后实测出的行高（自动行高、展开详情）。
class _RowExtents {
  double _base = 1;
  Map<int, double> _given = const {};
  final _measured = <int, double>{};
  ExtentIndex? _cache;

  /// 实测变化只更新一条树状数组路径，不再排序、重算所有变高行的前缀和。
  void configure({required int count, required double base, required Map<int, double> given}) {
    if (_cache?.length == count && _base == base && mapEquals(_given, given)) return;
    _given = given;
    _base = base;
    final index = _cache = ExtentIndex(count, estimate: base);
    for (final source in [given, _measured]) {
      source.forEach((i, extent) {
        if (i < count) index.measure(i, extent);
      });
    }
  }

  void forget() {
    if (_measured.isEmpty) return;
    _measured.clear();
    _cache = null;
  }

  double extentOf(int i) => _cache!.extentAt(i);
  double offsetOf(int i) => _cache!.prefix(i);
  double get total => _cache!.total;

  double measure(int i, double height) {
    final delta = height - extentOf(i);
    if (delta.abs() < .01) return 0;
    if ((height - (_given[i] ?? _base)).abs() < .01) {
      _measured.remove(i);
    } else {
      _measured[i] = height;
    }
    _cache!.measure(i, height);
    return delta;
  }

  /// 半开区间：恰好落在下一行起点的下边缘不额外挂载一行。
  (int, int) range(double start, double end) {
    final index = _cache!;
    if (index.length == 0 || end <= start || end <= 0) return (0, 0);
    final first = index.indexAt(start);
    final last = index.indexAt(end);
    return (first, offsetOf(last) < end ? last + 1 : last);
  }
}

// ───────────────────────────────── 视口 ─────────────────────────────────

/// 表格视口：子项依次是顶部固定行、数据行、底部固定行和空态占位，全部与视口等宽。
///
/// 顶部固定行（表头、固定数据行）和底部固定行（合计）不随纵向滚动；数据行在两者之间滚动，
/// 只挂载与可见区域相交的那几行。高度无界时按内容高度排版，全部数据行都挂载。
class _TableViewport extends _LazyHost {
  const _TableViewport({
    required this.grid,
    required this.vertical,
    required this.horizontal,
    required this.topCount,
    required this.bodyCount,
    required this.bottomCount,
    required this.placeholder,
    required this.rowExtent,
    required this.givenExtents,
    required this.revision,
    required this.bodyIndexOf,
    required this.fill,
    required this.builder,
  });

  final _TableGrid grid;
  final ScrollHostPosition vertical;
  final ScrollHostPosition horizontal;

  /// 顶部固定行数。
  final int topCount;

  /// 数据行数。
  final int bodyCount;

  /// 底部固定行数。
  final int bottomCount;

  /// 是否在数据区域显示空态占位。
  final bool placeholder;

  /// 数据行默认高度。
  final double rowExtent;

  /// 调用方给定高度的数据行：行下标 → 高度。
  final Map<int, double> givenExtents;

  /// 数据行下标与数据的对应关系每变化一次递增，实测行高随之作废。
  final int revision;

  /// 仅在行投影变化且焦点落在数据行内时调用。固定行和已过滤的行均返回负数。
  final int Function(Object key, int oldSlot) bodyIndexOf;

  /// 高度有界时是否铺满；false 表示内容不足时按内容高度收缩。
  final bool fill;

  /// 构建第 n 个子项，下标依次覆盖顶部固定行、数据行、底部固定行、空态占位。
  final IndexedWidgetBuilder builder;

  @override
  Widget? buildSlot(BuildContext context, int index) => switch (index) {
    _RenderTableViewport._verticalBarSlot => const TwoAxisScrollbar(axis: Axis.vertical),
    _RenderTableViewport._horizontalBarSlot => const TwoAxisScrollbar(axis: Axis.horizontal),
    _ => builder(context, index),
  };

  @override
  _LazyElement createElement() => _TableViewportElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTableViewport(grid, vertical, horizontal).._apply(this);

  @override
  void updateRenderObject(BuildContext context, _RenderTableViewport renderObject) {
    renderObject
      ..vertical = vertical
      ..horizontal = horizontal
      .._apply(this);
  }
}

/// 视口内部的滚动通知经过这里时层数加一，表格的滚动条不会响应单元格里的滚动容器。
class _TableViewportElement extends _LazyElement with NotifiableElementMixin, ViewportElementMixin {
  _TableViewportElement(_TableViewport super.widget);
}

class _RenderTableViewport extends _RenderLazyBox implements WheelHoverRegion {
  _RenderTableViewport(this._grid, this._vertical, this._horizontal);

  // 行线的边界只复用单元格；行平移、裁剪和悬停底色也应止于表格，不重画整个客户区。
  @override
  bool get isRepaintBoundary => true;

  final _TableGrid _grid;
  final _RowExtents _extents = _RowExtents();

  ScrollHostPosition _vertical;

  set vertical(ScrollHostPosition value) {
    if (identical(_vertical, value)) return;
    if (attached) _vertical.removeListener(_scrolled);
    _vertical = value;
    if (attached) value.addListener(_scrolled);
    markNeedsLayout();
  }

  ScrollHostPosition _horizontal;

  set horizontal(ScrollHostPosition value) {
    if (identical(_horizontal, value)) return;
    if (attached) _horizontal.removeListener(_grid.panned);
    _horizontal = value;
    _grid.horizontal = value;
    if (attached) value.addListener(_grid.panned);
    markNeedsLayout();
  }

  int _topCount = 0;
  int _bodyCount = 0;
  int _bottomCount = 0;
  bool _placeholder = false;
  bool _fill = false;
  int _revision = -1;
  int _focusIndex = -1;

  /// 从当前焦点沿祖先链定位本视口的直接子项，不给每个单元格增加焦点节点或监听。
  ({Object key, int slot})? get focusedRow {
    final context = FocusManager.instance.primaryFocus?.context;
    if (_host == null || context is! Element || !context.mounted || context.depth <= _host!.depth) return null;
    // 同帧卸下的编辑器仍可能是 primaryFocus，Element 要到帧末才 unmount。
    // 渲染对象离树后已不属于可保留的行，不能再从停用的 Element 查询祖先。
    if (context.renderObject?.attached != true) return null;
    Element? child;
    ({Object key, int slot})? row;
    context.visitAncestorElements((ancestor) {
      if (ancestor is _TableViewportElement) {
        final key = child?.widget.key;
        if (identical(ancestor, _host) && key is ValueKey<Object>) {
          row = (key: key.value, slot: child!.slot! as int);
        }
        return false;
      }
      child = ancestor;
      return true;
    });
    return row;
  }

  void _apply(_TableViewport widget) {
    _topCount = widget.topCount;
    _bodyCount = widget.bodyCount;
    _bottomCount = widget.bottomCount;
    _placeholder = widget.placeholder;
    _fill = widget.fill;
    if (_revision != widget.revision) {
      final row = focusedRow;
      _focusIndex = row == null ? -1 : widget.bodyIndexOf(row.key, row.slot);
      _revision = widget.revision;
      _extents.forget();
      _anchor = 0;
    }
    _extents.configure(count: widget.bodyCount, base: widget.rowExtent, given: widget.givenExtents);
    markNeedsLayout();
  }

  /// 两条滚动条的固定槽位：它们只覆盖数据区，轨道不压到钉住的表头、固定行与合计行上。
  static const int _verticalBarSlot = -1;
  static const int _horizontalBarSlot = -2;

  static bool _isBar(int slot) => slot < 0;

  // 目标挂载窗口。滚动时按已有行高预判，布局后用实测结果修正。
  (int, int) _range = (0, 0);

  // 最近一次布局的结果。
  double _topHeight = 0;
  double _bottomHeight = 0;
  double _bodyViewport = 0;
  bool _bounded = false;

  /// 上一次布局时视口里的首行；它上方的行高变化要补偿到滚动位置上，画面才不会跳。
  int _anchor = 0;

  final LayerHandle<ClipRectLayer> _clip = LayerHandle<ClipRectLayer>();

  int get _bottomStart => _topCount + _bodyCount;

  double get _pixels => _bounded ? _vertical.pixels : 0;

  Rect get _bodyRect => Rect.fromLTWH(0, _topHeight, size.width, _bodyViewport);

  @override
  bool movesWithAxis(Axis axis, Offset position) => axis == .vertical
      ? _bodyRect.contains(position)
      : position.dx >= _grid.leftWidth && position.dx < _grid.rightBandX;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _grid
      ..viewport = this
      ..horizontal = _horizontal;
    _vertical.addListener(_scrolled);
    _horizontal.addListener(_grid.panned);
  }

  @override
  void detach() {
    _vertical.removeListener(_scrolled);
    _horizontal.removeListener(_grid.panned);
    if (identical(_grid.viewport, this)) _grid.viewport = null;
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  void _scrolled() {
    if (!hasSize || !_bounded) return;
    final pixels = _vertical.pixels;
    final next = _extents.range(pixels, pixels + _bodyViewport);
    if (next != _range) {
      // 首轮就按新窗口挂载，避免每次跨行先同步、测量一遍旧窗口。
      // 变高行仍由布局根据实测高度校正，锚点也只在布局完成后更新。
      _range = next;
      markNeedsLayout();
    } else {
      markNeedsPaint();
      markNeedsSemanticsUpdate();
    }
  }

  /// 把第 [index] 个数据行滚进可见区域；返回是否定位成功。
  ///
  /// [nearest] 为 false 时把该行对齐到可见区域顶部；为 true 时只移动最短距离，已经完整可见就不动。
  bool reveal(int index, {required bool nearest}) {
    if (index < 0 || index >= _bodyCount || !hasSize) return false;
    if (!_bounded) return true;
    final position = _vertical;
    final target = _targetOffset(index, nearest).clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target != position.pixels) position.jumpTo(target);
    return true;
  }

  double _targetOffset(int index, bool nearest) {
    final top = _extents.offsetOf(index);
    if (!nearest || top < _pixels) return top;
    final height = _extents.extentOf(index);
    return height > _bodyViewport ? top : math.max(_pixels, top + height - _bodyViewport);
  }

  @override
  Offset slotOffset(int slot, RenderBox child) {
    final offset = (child.parentData! as _SlotData).offset;
    final body = slot >= _topCount && slot < _bottomStart;
    return body ? Offset(0, _topHeight + offset.dy - _pixels) : offset;
  }

  @override
  void performLayout() {
    final height = _layoutLines();
    size = constraints.constrain(Size(_lineWidth, height));
    _layoutBar(_verticalBarSlot);
    _layoutBar(_horizontalBarSlot);

    // 数据行记录内容坐标（相对首行顶边），绘制时再减去滚动偏移；底部固定行贴底。
    final extents = _extents;
    for (final entry in _slots.entries) {
      final slot = entry.key;
      if (_isBar(slot)) continue;
      final data = entry.value.parentData! as _SlotData;
      if (slot >= _topCount && slot < _bottomStart) {
        data.offset = Offset(0, extents.offsetOf(slot - _topCount));
      } else if (slot >= _bottomStart + _bottomCount) {
        data.offset = Offset(0, _topHeight);
      } else if (slot >= _bottomStart) {
        data.offset = Offset(0, size.height - _bottomHeight + data.offset.dy);
      }
    }
  }

  /// 行线铺满视口，悬浮滚动条不参与测宽。
  double get _lineWidth =>
      constraints.hasBoundedWidth ? constraints.maxWidth : math.max(_grid.naturalWidth, constraints.minWidth);

  /// 滚动条覆盖数据区，纵向贴右侧，横向贴合计行上方。
  void _layoutBar(int slot) {
    final bar = _slots[slot];
    if (bar == null) return;
    bar.layout(BoxConstraints.tight(Size(_lineWidth, _bodyViewport)));
    (bar.parentData! as _SlotData).offset = Offset(0, _topHeight);
  }

  /// 排好所有行线并向两个滚动位置上报范围，返回视口高度。
  double _layoutLines() {
    final grid = _grid;
    final width = _lineWidth;
    grid.resolve(width);
    _horizontal.applyDimensions(viewport: width, max: grid.maxPan);

    final extents = _extents;
    final bounded = _bounded = constraints.hasBoundedHeight;
    final line = BoxConstraints(minWidth: width, maxWidth: width);
    final pinned = <int>[
      _verticalBarSlot,
      _horizontalBarSlot,
      for (var slot = 0; slot < _topCount; slot++) slot,
      for (var slot = _bottomStart; slot < _bottomStart + _bottomCount; slot++) slot,
      if (_placeholder) _bottomStart + _bottomCount,
    ];
    // 在末页过滤时把整个旧窗口夹到新尾端，不能先挂载空集再把同一批行重建一遍。
    var range = bounded ? _range : (0, _bodyCount);
    if (range.$2 > _bodyCount) range = (math.max(0, _bodyCount - (range.$2 - range.$1)), _bodyCount);
    final focused = bounded ? _focusIndex : -1;
    _focusIndex = -1;
    var height = 0.0;
    var placeholderHeight = 0.0;
    for (var pass = 0; pass < 8; pass++) {
      syncSlots(
        {
          ...pinned,
          for (var index = range.$1; index < range.$2; index++) _topCount + index,
          // 排序可把正在组字的行移到几千行外。只临时保住这一行，待实测固定区后再定位。
          if (focused >= 0 && (focused < range.$1 || focused >= range.$2)) _topCount + focused,
        },
        // 列几何或可见列变了的行线，在允许标脏后代的布局回调里统一标脏。
        pass == 0 ? grid.invalidateStaleLines : null,
      );
      _topHeight = _bottomHeight = placeholderHeight = 0;
      var changed = false;
      var correction = 0.0;
      for (final entry in _slots.entries) {
        final slot = entry.key;
        if (_isBar(slot)) continue;
        final child = entry.value..layout(line, parentUsesSize: true);
        final data = child.parentData! as _SlotData;
        if (slot < _topCount) {
          data.offset = Offset(0, _topHeight);
          _topHeight += child.size.height;
        } else if (slot < _bottomStart) {
          final index = slot - _topCount;
          final delta = extents.measure(index, child.size.height);
          if (delta != 0) {
            changed = true;
            if (index < _anchor) correction += delta;
          }
        } else if (slot < _bottomStart + _bottomCount) {
          data.offset = Offset(0, _bottomHeight);
          _bottomHeight += child.size.height;
        } else {
          placeholderHeight = child.size.height;
        }
      }
      final content = _topHeight + extents.total + placeholderHeight + _bottomHeight;
      height = bounded ? (_fill ? constraints.maxHeight : constraints.constrainHeight(content)) : content;
      _bodyViewport = math.max(0, height - _topHeight - _bottomHeight);
      if (!bounded) {
        _vertical.applyDimensions(viewport: _bodyViewport, max: 0);
        break;
      }
      if (correction != 0) _vertical.correctBy(correction);
      if (focused >= 0 && _bodyViewport > 0) {
        final delta = _targetOffset(focused, true).clamp(0.0, math.max(0.0, extents.total - _bodyViewport)) - _pixels;
        if (delta != 0) _vertical.correctBy(delta);
      }
      _vertical.applyDimensions(viewport: _bodyViewport, max: math.max(0, extents.total - _bodyViewport));
      final pixels = _vertical.pixels;
      final next = extents.range(pixels, pixels + _bodyViewport);
      if (next == range && !changed) break;
      range = next;
    }
    _range = range;
    _anchor = range.$1;
    return height;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _grid.naturalWidth;

  @override
  double computeMaxIntrinsicWidth(double height) => _grid.naturalWidth;

  bool _isBody(int slot) => slot >= _topCount && slot < _bottomStart;

  @override
  void paint(PaintingContext context, Offset offset) {
    void paintSlots(PaintingContext context, Offset offset, {required bool body}) {
      for (final entry in _slots.entries) {
        if (_isBar(entry.key) || _isBody(entry.key) != body) continue;
        context.paintChild(entry.value, offset + slotOffset(entry.key, entry.value));
      }
    }

    if (_bounded) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        _bodyRect,
        (context, offset) => paintSlots(context, offset, body: true),
        oldLayer: _clip.layer,
      );
    } else {
      _clip.layer = null;
      paintSlots(context, offset, body: true);
    }
    paintSlots(context, offset, body: false);
    // 滚动条画在所有行线之上。
    for (final slot in const [_horizontalBarSlot, _verticalBarSlot]) {
      final bar = _slots[slot];
      if (bar != null) context.paintChild(bar, offset + slotOffset(slot, bar));
    }
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    bool hit({required bool body}) {
      for (final slot in _slots.keys.toList().reversed) {
        if (_isBar(slot)) continue;
        if (_isBody(slot) == body && _hitSlot(result, position, slot, _slots[slot]!)) return true;
      }
      return false;
    }

    for (final slot in const [_verticalBarSlot, _horizontalBarSlot]) {
      final bar = _slots[slot];
      if (bar != null && _hitSlot(result, position, slot, bar)) return true;
    }
    if (hit(body: false)) return true;
    return (!_bounded || _bodyRect.contains(position)) && hit(body: true);
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _bounded && _isBody((child.parentData! as _SlotData).slot) ? _bodyRect : null;
}
