part of 'table.dart';

// Scroll 负责输入和滚动位置，表格在自己的正文视口内按行列布局、投影。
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

  _RenderTableFrame? frame;
  _RenderTableRows? body;

  /// 只在数据重排时沿焦点祖先查找，不为单元格分别创建焦点监听器。
  _RowKey? get focusedRow {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context is! Element || !context.mounted || context.renderObject?.attached != true) return null;
    _RowKey? row;
    context.visitAncestorElements((ancestor) {
      final key = ancestor.widget.key;
      if (key is _RowKey && identical(key.grid, this)) row = key;
      return row == null;
    });
    return row;
  }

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

  double get pan => frame?.scroll.offset2D.dx ?? 0;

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

  /// 正文与上下固定带共用横向窗口；只有中列随偏移移动，行详情、空态和固定列留在原位。
  RevealedOffset revealColumn(RenderObject target, Rect bounds, double alignment) {
    final width = rightBandX - leftWidth;
    final delta = width > 0 && _movesHorizontally(target)
        ? bounds.left - leftWidth - (width - bounds.width) * alignment
        : 0.0;
    return .new(offset: pan + delta, rect: bounds.shift(.new(-delta, 0)));
  }

  bool _movesHorizontally(RenderObject target) {
    var child = target;
    while (child != frame) {
      final parent = child.parent;
      if (parent == null) break;
      if (parent is _RenderTableLine && identical(parent._grid, this)) {
        final (start, end) = parent._span((child.parentData! as _SlotData).slot);
        return parent._inMiddle(start, end);
      }
      child = parent;
    }
    return false;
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
    frame?.markNeedsLayout();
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
    frame?.markNeedsLayout();
  }

  /// 结束拖拽调宽并清空过程中的列宽。
  void endResize() {
    if (liveWidths.isEmpty) return;
    liveWidths.clear();
    _widthsDirty = true;
    frame?.markNeedsLayout();
  }

  /// 当前横向偏移下与中间可见区域相交的中间列范围，半开区间。
  (int, int) get visibleMiddle {
    // 表头、固定行与所有数据行共用这一次二分结果。
    final x = pan.clamp(0.0, maxPan);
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
  bool _autoRowHeight = false;
  Map<int, double> _given = const {};
  final _measured = <int, double>{};
  ExtentIndex? _cache;

  /// 实测变化只更新一条树状数组路径，不再排序、重算所有变高行的前缀和。
  void configure({
    required int count,
    required double base,
    required bool autoRowHeight,
    required Map<int, double> given,
  }) {
    final changed = _autoRowHeight != autoRowHeight || _base != base;
    if (!changed && _cache?.length == count && mapEquals(_given, given)) return;
    // 切换行高规则时，离窗行也不能沿用旧实测；单行调高只使对应的实测失效。
    if (changed) {
      _measured.clear();
    } else {
      _measured.removeWhere((i, _) => i >= count || _given[i] != given[i]);
    }
    _given = given;
    _base = base;
    _autoRowHeight = autoRowHeight;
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

// ───────────────────────── 固定区与正文 ─────────────────────────

/// 跨固定区和正文搬迁同一行，保留编辑器与焦点。下标只用作定位提示，不参与身份比较。
class _RowKey extends GlobalKey {
  const _RowKey(this.grid, this.value, this.index) : super.constructor();
  final _TableGrid grid;
  final Object value;
  final int index;

  @override
  bool operator ==(Object other) => other is _RowKey && identical(grid, other.grid) && value == other.value;

  @override
  int get hashCode => Object.hash(grid, value);
}

/// 上下固定行占用真实空间。中间的子项就是 Scroll 交给 builder 的视口，轨道也只覆盖它。
class _TableFrame extends MultiChildRenderObjectWidget {
  const _TableFrame({
    required this.grid,
    required this.scroll,
    required this.fill,
    required this.topCount,
    required super.children,
  });

  final _TableGrid grid;
  final ScrollState scroll;
  final bool fill;
  final int topCount;

  @override
  _RenderTableFrame createRenderObject(BuildContext context) => _RenderTableFrame(grid, scroll)..update(this);

  @override
  void updateRenderObject(BuildContext context, _RenderTableFrame renderObject) => renderObject.update(this);
}

class _FrameData extends ContainerBoxParentData<RenderBox> {}

class _RenderTableFrame extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _FrameData>, RenderBoxContainerDefaultsMixin<RenderBox, _FrameData>
    implements RenderAbstractViewport {
  _RenderTableFrame(this.grid, this.scroll);

  final _TableGrid grid;
  ScrollState scroll;
  bool _fill = false;
  int _topCount = 0;
  double _lastX = 0;

  void update(_TableFrame widget) {
    if (!identical(scroll, widget.scroll)) {
      if (attached) scroll.offset2DListenable.removeListener(_pan);
      scroll = widget.scroll;
      if (attached) scroll.offset2DListenable.addListener(_pan);
      _pan();
    }
    _fill = widget.fill;
    _topCount = widget.topCount;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _FrameData) child.parentData = _FrameData();
  }

  @override
  void attach(PipelineOwner owner) {
    grid.frame = this;
    super.attach(owner);
    _lastX = scroll.offset2D.dx;
    scroll.offset2DListenable.addListener(_pan);
  }

  @override
  void detach() {
    scroll.offset2DListenable.removeListener(_pan);
    if (identical(grid.frame, this)) grid.frame = null;
    super.detach();
  }

  void _pan() {
    final x = scroll.offset2D.dx;
    if (_lastX == x) return;
    _lastX = x;
    grid.panned();
  }

  /// 表头、固定行和合计位于正文视口之外，显露这些区域时不能改变正文的纵向位置。
  @override
  RevealedOffset getOffsetToReveal(RenderObject target, double alignment, {Rect? rect, Axis? axis}) {
    final bounds = MatrixUtils.transformRect(target.getTransformTo(this), rect ?? target.paintBounds);
    if (axis == .horizontal) return grid.revealColumn(target, bounds, alignment);
    return .new(offset: scroll.offset, rect: bounds);
  }

  /// 固定带内的焦点请求只移动横轴，再把显露后的矩形交给外层。
  @override
  void showOnScreen({RenderObject? descendant, Rect? rect, Duration duration = .zero, Curve curve = Curves.ease}) {
    if (descendant != null && scroll.hasDimensions) {
      final reveal = RevealedOffset.clampOffset(
        leadingEdgeOffset: getOffsetToReveal(descendant, 0, rect: rect, axis: .horizontal),
        trailingEdgeOffset: getOffsetToReveal(descendant, 1, rect: rect, axis: .horizontal),
        currentOffset: grid.pan,
      );
      if (reveal != null) {
        unawaited(scroll.scrollTo(x: reveal.offset, duration: duration, curve: curve));
        super.showOnScreen(rect: reveal.rect, duration: duration, curve: curve);
        return;
      }
    }
    super.showOnScreen(descendant: descendant, rect: rect, duration: duration, curve: curve);
  }

  @override
  double computeMinIntrinsicWidth(double height) => grid.naturalWidth;

  @override
  double computeMaxIntrinsicWidth(double height) => grid.naturalWidth;

  @override
  bool get isRepaintBoundary => true;

  @override
  void performLayout() {
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : constraints.constrainWidth(grid.naturalWidth);
    final generation = grid.generation;
    grid.resolve(width);
    if (generation != grid.generation) {
      invokeLayoutCallback<BoxConstraints>((_) {
        grid.invalidateStaleLines();
        grid.body?.markNeedsLayout();
      });
    }
    final line = BoxConstraints.tightFor(width: width);
    var body = firstChild!;
    var top = 0.0;
    for (var i = 0; i < _topCount; i++) {
      body.layout(line, parentUsesSize: true);
      (body.parentData! as _FrameData).offset = .new(0, top);
      top += body.size.height;
      body = childAfter(body)!;
    }
    final footer = childAfter(body);
    footer?.layout(line, parentUsesSize: true);
    final bottom = footer?.size.height ?? 0;
    final limit = math.max(0.0, constraints.maxHeight - top - bottom);
    body.layout(
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        minHeight: _fill && limit.isFinite ? limit : math.max(0.0, constraints.minHeight - top - bottom),
        maxHeight: limit,
      ),
      parentUsesSize: true,
    );
    (body.parentData! as _FrameData).offset = .new(0, top);
    size = constraints.constrain(.new(width, top + body.size.height + bottom));
    if (footer != null) (footer.parentData! as _FrameData).offset = .new(0, size.height - bottom);
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// 正文视口自身只占固定带之间的空间，另向 Scroll 提交全表宽度与正文总高度。
class _TableRows extends _LazyHost {
  const _TableRows({
    required this.grid,
    required this.scroll,
    required this.count,
    required this.rowExtent,
    required this.autoRowHeight,
    required this.given,
    required this.revision,
    required this.focusIndex,
    required this.placeholder,
    required this.builder,
  });

  final _TableGrid grid;
  final ScrollState scroll;
  final int count, focusIndex;
  final (int, int) revision;
  final double rowExtent;
  final bool autoRowHeight;
  final Map<int, double> given;
  final Widget? placeholder;
  final IndexedWidgetBuilder builder;

  @override
  Widget buildSlot(BuildContext context, int index) => placeholder ?? builder(context, index);

  @override
  _RenderTableRows createRenderObject(BuildContext context) => .new(grid, scroll)..update(this);

  @override
  void updateRenderObject(BuildContext context, _RenderTableRows renderObject) => renderObject.update(this);
}

class _RenderTableRows extends _RenderLazyBox implements RenderAbstractViewport {
  _RenderTableRows(this.grid, this.scroll);
  final _TableGrid grid;
  ScrollState scroll;
  final _extents = _RowExtents();
  (int, int)? revision;
  int _revealIndex = -1, _count = 0, _anchor = 0;
  bool _placeholder = false;
  (int, int) _range = (0, 0);

  void update(_TableRows widget) {
    if (!identical(scroll, widget.scroll)) {
      if (attached) scroll.offsetListenable.removeListener(_scrolled);
      scroll = widget.scroll;
      if (attached) scroll.offsetListenable.addListener(_scrolled);
    }
    _count = widget.count;
    _placeholder = widget.placeholder != null;
    if (revision != widget.revision) {
      revision = widget.revision;
      _revealIndex = widget.focusIndex;
      _extents.forget();
      _anchor = 0;
    }
    _extents.configure(count: _count, base: widget.rowExtent, autoRowHeight: widget.autoRowHeight, given: widget.given);
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    grid.body = this;
    scroll.offsetListenable.addListener(_scrolled);
  }

  @override
  void detach() {
    scroll.offsetListenable.removeListener(_scrolled);
    if (identical(grid.body, this)) grid.body = null;
    super.detach();
  }

  @override
  bool get isRepaintBoundary => true;

  /// 提交新边界前也按本次窗口选行，避免删行或扩高后先挂载旧窗口。
  (int, int) _window(double height) {
    if (height >= _extents.total) return (0, _count);
    final start = scroll.offset.clamp(0.0, _extents.total - height);
    return _extents.range(start, start + height);
  }

  void _scrolled() {
    // 键盘预定位后若用户或新命令已移动视口，不再回写旧目标。
    _revealIndex = -1;
    if (!hasSize || _window(size.height) != _range) {
      markNeedsLayout();
      return;
    }
    // 仍是同一批行时，只更新行图层和语义的实际位置。
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  /// 正文窗口已扣除表头、固定行和汇总区。按实际可见行数翻页，保留一行重叠。
  int get pageStep => math.max(1, _range.$2 - _range.$1 - 1);

  bool reveal(int index, {required bool nearest}) {
    if (index < 0 || index >= _count || !hasSize) return false;
    _revealIndex = -1;
    if (!nearest) _anchor = index;
    final target = _targetOffset(
      index,
      scroll.offset,
      nearest: nearest,
    ).clamp(scroll.minScrollExtent, scroll.maxScrollExtent);
    if (target != scroll.offset) scroll.jumpTo(target);
    // 离窗行只能先按估值开窗。与焦点保留共用本轮实测，首次测到变高的行也要完整显露。
    if (nearest && scroll.offset == target) {
      _revealIndex = index;
      markNeedsLayout();
    }
    return true;
  }

  double _targetOffset(int index, double origin, {required bool nearest}) {
    final top = _extents.offsetOf(index);
    if (!nearest || top < origin) return top;
    final height = _extents.extentOf(index);
    return height > size.height ? top : math.max(origin, top + height - size.height);
  }

  /// 以冻结带之间的可见窗口而非整张表的宽度计算横向显露距离。
  @override
  RevealedOffset getOffsetToReveal(RenderObject target, double alignment, {Rect? rect, Axis? axis}) {
    final bounds = MatrixUtils.transformRect(target.getTransformTo(this), rect ?? target.paintBounds);
    if (axis == .horizontal) return grid.revealColumn(target, bounds, alignment);
    final delta = bounds.top - (size.height - bounds.height) * alignment;
    return .new(offset: scroll.offset + delta, rect: bounds.shift(.new(0, -delta)));
  }

  @override
  void performLayout() {
    final width = constraints.constrainWidth(grid.viewportWidth);
    final line = BoxConstraints.tightFor(width: width);
    final focused = _revealIndex;
    _revealIndex = -1;
    final preserve = focused >= 0 && focused < _count && constraints.hasBoundedHeight && constraints.maxHeight > 0;
    var range = _window(constraints.constrainHeight(_extents.total));
    // 回跳到不相交的窗口时，目标行自身和后继行的增高都不是前缀变化。
    final anchor = _anchor >= range.$1 && _anchor < range.$2 ? _anchor : range.$1;
    const maxRetries = 8;
    var retries = 0, first = range.$1, end = range.$2;
    while (true) {
      syncSlots({if (_placeholder) 0, for (var i = range.$1; i < range.$2; i++) i, if (preserve) focused});
      final before = scroll.offset;
      var origin = before;
      for (final entry in _slots.entries) {
        entry.value.layout(line, parentUsesSize: true);
        if (_placeholder) continue;
        final delta = _extents.measure(entry.key, entry.value.size.height);
        if (entry.key < anchor) origin += delta;
      }
      final height = _placeholder ? _slots[0]!.size.height : _extents.total;
      size = .new(width, constraints.constrainHeight(height));
      // 锚点之前的实测增量先移入候选位置，再求焦点行的最短显露，合并提交一次。
      if (preserve) origin = _targetOffset(focused, origin, nearest: true);
      final stable = scroll.applyDimensions(
        viewportSize: size,
        contentSize: .new(math.max(grid.totalWidth, width), height),
        correction: .new(0, origin - before),
      );
      final next = _window(size.height);
      _range = range;
      if (stable && next == range) {
        _anchor = range.$1;
        return;
      }
      // 自动行内容缩短后，可能每次才露出一个待测行。只限制反复测量同一段的次数。
      if (next.$1 < first || next.$2 > end) {
        first = math.min(first, next.$1);
        end = math.max(end, next.$2);
        retries = 0;
      } else if (++retries == maxRetries) {
        throw FlutterError(
          '表格正文连续 $maxRetries 次重排未测到新行且仍未收敛：窗口 $size，内容 ${grid.totalWidth}×$height，'
          '偏移 ${scroll.offset2D}，已挂载行窗 $range，目标行窗 $next，位置稳定：$stable。',
        );
      }
      range = next;
    }
  }

  /// 正文只平移行的纵坐标；横移由行线分别投影中间列和固定列。
  @override
  Offset slotOffset(int slot, RenderBox child) =>
      .new(0, (_placeholder ? 0.0 : _extents.offsetOf(slot)) - scroll.offset);

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final entry in _slots.entries) {
      context.paintChild(entry.value, offset + slotOffset(entry.key, entry.value));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final slot in _slots.keys.toList().reversed) {
      if (_hitSlot(result, position, slot, _slots[slot]!)) return true;
    }
    return false;
  }
}
