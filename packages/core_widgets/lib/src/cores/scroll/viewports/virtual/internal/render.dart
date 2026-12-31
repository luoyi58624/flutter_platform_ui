import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../../scroll.dart' show ScrollState, ScrollLayout;
import 'child_source.dart';
import 'layout.dart';
import 'rows.dart' show RowSpec;

/// 条目共享的重绘和语义边界，停放时解除图层挂接。
class ItemRenderBoundary(var bool _repaintBoundary, var int? _index) extends RenderRepaintBoundary {
  int? get index => _index;
  set index(int? value) {
    if (_index == value) return;
    _index = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    if (_index case final index?) {
      final owner = parent;
      config.indexInParent = index + (owner is RenderVirtualItems ? owner.semanticBase : 0);
    }
  }

  set repaintBoundary(bool value) {
    if (value == _repaintBoundary) return;
    _repaintBoundary = value;
    markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  bool _visible = false;

  @override
  bool get isRepaintBoundary => _repaintBoundary;

  set visible(bool value) {
    if (_visible == value) return;
    _visible = value;
    // 取消离屏边界的旧图层挂接，避免脏子树在 flushPaint 中独立重画。
    if (!value) layer?.remove();
  }
}

/// 保留业务行号，真正布局时才换算为带分隔项的槽位。
class _Reveal(var int index, final double alignment, final ScrollState owner) {
  final completer = Completer<bool>();

  void complete(bool value) {
    if (!completer.isCompleted) completer.complete(value);
  }
}

/// 只为实测溢出的懒条目分配数值页。行变窄时只重查本页，离窗的次宽行仍可接管行程。
class _CrossExtents {
  static const _size = 64;
  final _pages = <int, Float64List>{};
  // 只为可反查的溢出项记住业务身份，不持有子树或为每行预分配对象。
  Map<int, Key>? _keys;
  Map<Key, int>? _indices;
  // 同一宽度可能是多页的峰值，计数归零才移除。
  final _peaks = SplayTreeMap<double, int>();

  double get peak => _peaks.lastKey() ?? 0;

  /// 只迁移有溢出记录的数值页。分隔列表删尾时，末项之后的分隔符也不再有效。
  _CrossExtents remap(int count, int? Function(int, Key?) move) {
    final next = _CrossExtents();
    for (final entry in _pages.entries) {
      for (var slot = 0; slot < _size; slot++) {
        final extent = entry.value[slot];
        if (extent == 0) continue;
        final old = entry.key * _size + slot;
        final key = _keys?[old];
        final index = move(old, key);
        if (index != null && index < count) next._record(index, extent, key);
      }
    }
    return next;
  }

  /// 两个离窗条目互换不会触发已挂载槽位的重排。再次实测时，先撤销同一 Key 的旧测量，
  /// 若占用了另一条目的旧槽，只沿冲突链安置被挤出的宽度，不回查其余离窗项。
  void measure(int index, double extent, VirtualSource source) {
    var key = extent > 0 || _keys?.isNotEmpty == true ? source.keyAt(index) : null;
    final previous = _indices?[key];
    if (previous != null && previous != index) _record(previous, 0);
    final origin = index;
    // 即使业务回调返回相互矛盾的序号，也不无限追逐冲突。
    var remaining = _keys?.length ?? 0;
    while (true) {
      final displaced = _keys?[index];
      if (displaced == null || displaced == key) break;
      final width = _pages[index ~/ _size]![index % _size];
      _record(index, extent, key);
      final target = source.slotForKey(displaced);
      if (target == null || target == origin || target == index || remaining-- == 0) return;
      index = target;
      key = displaced;
      extent = width;
    }
    _record(index, extent, key);
  }

  void _record(int index, double extent, [Key? key]) {
    // 即使宽度没变，同一个槽位也可能换了业务条目。
    if (extent == 0) key = null;
    final oldKey = _keys?[index];
    if (oldKey != key) {
      if (oldKey != null) _indices!.remove(oldKey);
      if (key == null) {
        _keys!.remove(index);
      } else {
        (_keys ??= {})[index] = key;
        (_indices ??= {})[key] = index;
      }
    }
    final id = index ~/ _size;
    if (extent == 0 && !_pages.containsKey(id)) return;
    // 末格存页峰值，不为每行创建对象。
    final page = _pages[id] ??= Float64List(_size + 1);
    final slot = index % _size;
    final old = page[slot];
    if (old == extent) return;
    page[slot] = extent;
    final previous = page.last;
    if (extent <= previous && old < previous) return;
    var next = extent;
    for (var i = 0; i < _size && next < previous; i++) {
      next = math.max(next, page[i]);
    }
    if (next == previous) return;
    if (previous > 0 && _peaks.update(previous, (count) => count - 1) == 0) _peaks.remove(previous);
    if (next == 0) {
      _pages.remove(id);
    } else {
      page.last = next;
      _peaks[next] = (_peaks[next] ?? 0) + 1;
    }
  }
}

/// 只在子树参与文档选区时接入，供选区在序号或内容换绑前保存原条目。
abstract interface class VirtualSelectionObserver {
  void selectionItemWillUnbind(RenderBox item);
  void selectionItemsWillShift(RenderVirtualItems segment, List<(int, int)> shifts);
  void selectionSegmentDidLayout(RenderVirtualItems segment);
}

/// 组合布局算法与子项来源的自然尺寸区段：一套布局循环、绘制、命中和语义覆盖全部组合。
class RenderVirtualItems extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, VirtualItemParentData>,
        VirtualSegment,
        RenderObjectWithLayoutCallbackMixin {
  RenderVirtualItems(this.source, VirtualLayoutSpec spec) : _spec = spec, _layout = spec.createLayout();

  final VirtualSource source;
  @override
  set semanticBase(int value) {
    if (value == semanticBase) return;
    super.semanticBase = value;
    for (final index in _window) {
      source.childAt(index)?.markNeedsSemanticsUpdate();
    }
  }

  @override
  int get businessCount => source.businessCount;
  @override
  bool get lazy => !source.mountsAll;

  EdgeInsets _padding = .zero;
  ValueListenable<EdgeInsets>? _paddingListenable;

  @override
  EdgeInsets get insets => _paddingListenable?.value ?? _padding;

  /// 静态留白随 Widget 更新；排版期变化的留白只使段布局失效，换来源时解除旧绑定。
  void updateInsets(EdgeInsets padding, [ValueListenable<EdgeInsets>? listenable]) {
    if (_padding == padding && _paddingListenable == listenable) return;
    if (attached) _paddingListenable?.removeListener(markNeedsLayout);
    _padding = padding;
    _paddingListenable = listenable;
    if (attached) _paddingListenable?.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  /// 配置更新已请求布局；预取预算只影响窗口，不重置行高、离窗宽度、槽位或回收池。
  @override
  ScrollCacheExtent? get cacheExtent => source.cacheExtent;

  VirtualLayoutSpec _spec;
  VirtualLayout _layout;
  // 本轮缓存窗口内的条目，升序；绘制、命中与语义都只遍历它。
  List<int> _window = const [];
  bool _contentDirty = true;
  double _paintStart = 0;
  double _previousPixels = 0;
  double _panMin = 0, _panMax = 0;
  double _bias = 0;

  // 在既定预算内留住刚离开的行。拖动时至少预留 1/8 屏前向空间，
  // 惯性与滚轮至少预留半份缓存；程序定位和小缓存仍按原始边界处理。
  double get _slack {
    // 文档全选按实际可见范围收集条目。只复用已覆盖的窗口，不挪用前后预取量。
    if (_selectionObservers?.isNotEmpty == true) return 0;
    final c = constraints;
    if (c.state.isDirectDrag) return math.max(0, c.cache - c.viewportMainAxisExtent / 8);
    return c.state.isFlinging || c.state.isWheeling ? c.cache / 2 : 0;
  }

  double _start(double pixels) => math.max(0, pixels - constraints.cache + _bias);
  double _end(double pixels) =>
      pixels + constraints.viewportMainAxisExtent + math.min(0.0, constraints.localPixels) + constraints.cache + _bias;

  @override
  bool canPan(double delta) {
    if (!hasSize) return false;
    _paintStart = constraints.localPixels + delta;
    if (_contentDirty || correction != 0) return false;
    if (_window.isEmpty) {
      // 这个区段还在预取区外，无需因为前一个区段滚动而反复布局。
      final c = constraints;
      return _layout.count == 0 ||
          _paintStart >= _layout.total + c.cache ||
          _paintStart + c.viewportMainAxisExtent + c.cache <= 0;
    }
    if (constraints.cache == 0) return false;
    final slack = _slack;
    if (delta < _panMin - slack || delta > _panMax + slack) return false;
    // 拖动耗尽单侧预取余量后，趁前缘无需补窗的帧回收已整体离开缓存的尾行。
    if (delta * _bias < 0 && _bias.abs() == slack && _layout.orderedPositions && constraints.state.isDirectDrag) {
      if (delta > 0 && _start(_paintStart) >= _layout.startOf(_layout.unitOf(_window.first).$2)) return false;
      if (delta < 0 && _end(_paintStart) <= _layout.startOf(_layout.unitOf(_window.last).$1)) return false;
    }
    if (isRepaintBoundary) markNeedsPaint();
    return true;
  }

  bool _unmeasured = true;
  AxisDirection? _mountedCrossAxisDirection;
  int _semanticsGeneration = -1;

  /// 对应 VirtualList 自身的 key，不是条目的 key。
  Key? get listKey => source.listKey;
  int get rowStride => source.rowStride;
  bool get isLazyList => lazy && _spec is RowSpec && (_spec as RowSpec).tracks == null;
  _Reveal? _reveal;
  (int, double)? _rowAnchor;

  /// 定位期间保留槽号和目标相对位置。前段和本段同时补测时，按最新行前缀合成段内目标。
  double? get rowTarget {
    final anchor = _rowAnchor;
    if (anchor == null) return null;
    return VirtualSegment.leading(insets, constraints.axisDirection) + _layout.startOf(anchor.$1) - anchor.$2;
  }

  // 上次布局后的条目增删，按通知顺序记录 (起点, 增量)。
  final List<(int, int)> _shifts = [];
  Set<VirtualSelectionObserver>? _selectionObservers;

  void addSelectionObserver(VirtualSelectionObserver observer) => (_selectionObservers ??= {}).add(observer);

  void removeSelectionObserver(VirtualSelectionObserver observer) => _selectionObservers?.remove(observer);

  void unbindSelectionItem(RenderBox item) => _selectionObservers?.forEach((o) => o.selectionItemWillUnbind(item));

  /// 活跃窗口按业务序号遍历，回收池的子树仍挂载，不能用物理子链推断文档序。
  void visitSelectionItems(void Function(int index, RenderBox child) visit) {
    for (final index in _window) {
      if (source.childAt(index) case final child?) visit(index, child);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _paddingListenable?.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _paddingListenable?.removeListener(markNeedsLayout);
    super.detach();
    _notifySelectionLayout();
  }

  void _notifySelectionLayout() => _selectionObservers?.forEach((o) => o.selectionSegmentDidLayout(this));

  set spec(VirtualLayoutSpec value) {
    if (_spec == value) return;
    _spec = value;
    _layout = value.createLayout();
    markNeedsLayout();
  }

  // 常驻内容滚动时不重排子项，独立图层让滚动只移动合成结果。
  @override
  bool get isRepaintBoundary => source.mountsAll;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! VirtualItemParentData) child.parentData = VirtualItemParentData();
  }

  @override
  void scheduleLayoutCallback() {
    // 独立 BuildScope 的依赖更新不经过 markNeedsLayout，不能误判为只有滚动位移。
    _contentDirty = true;
    super.scheduleLayoutCallback();
  }

  @override
  void markNeedsLayout() {
    // 子项尺寸与结构变化经过这里；视口滚动只传入新约束，常驻模式据此跳过子项布局。
    _contentDirty = true;
    super.markNeedsLayout();
  }

  @override
  void dispose() {
    _cancelReveal();
    super.dispose();
  }

  // ---- 由所属 ScrollState 发送的行命令 ----

  /// 段已挂载但可能尚未布局或刚刚移接，直接由发令的宿主登记，不读取旧约束。
  Future<bool> revealIndex(ScrollState owner, int index, double alignment) {
    // 新请求覆盖尚未执行的旧请求，旧请求按未完成返回。
    _cancelReveal();
    if (businessCount == 0 || !owner.beginRowJump(_cancelReveal)) return .value(false);
    final request = _reveal = _Reveal(index.clamp(0, businessCount - 1), alignment, owner);
    scheduleLayoutCallback();
    return request.completer.future;
  }

  void _cancelReveal() {
    final request = _reveal;
    if (request == null) return;
    _reveal = null;
    _rowAnchor = null;
    request.owner.endRowJump(_cancelReveal);
    request.complete(false);
  }

  /// 记录增删对布局槽位的影响，统一在下一轮布局中恢复锚点。
  void shift(int index, int delta) {
    if (_reveal case final request? when request.index >= index) {
      if (delta < 0 && request.index < index - delta) {
        _cancelReveal();
      } else {
        request.index += delta;
      }
    }
    _shifts.add((index * rowStride, delta * rowStride));
    scheduleLayoutCallback();
  }

  /// 被删的锚点跟随下一项，但被删条目的尺寸不能转交给下一项。
  int? shiftedIndex(int index, {bool followNext = false}) {
    for (final (start, delta) in _shifts) {
      if (delta > 0) {
        if (index >= start) index += delta;
      } else if (index >= start - delta) {
        index += delta;
      } else if (index >= start) {
        if (!followNext) return null;
        index = start;
      }
    }
    return index;
  }

  /// 两轴共用增删判定。仅纯尾增可直接延长索引；换序时宽度优先按业务 Key 迁移。
  bool _shiftMeasurements(int count, {required bool reordered}) {
    if (count == 0 || !_layout.matchesCrossConstraints(constraints)) {
      _lazyCross = null;
      return false;
    }
    var expected = _layout.count;
    var appendOnly = true;
    for (final (start, delta) in _shifts) {
      if (start < expected || delta < 0) appendOnly = false;
      expected += delta;
    }
    if (!reordered && expected == count && appendOnly) return _layout.shiftRows(count, null);
    _lazyCross = _lazyCross?.remap(count, (index, key) {
      if (key != null) return source.slotForKey(key);
      // 分隔项属于间隔槽，不参与业务 Key 换序。增删按槽位迁移或丢弃，回窗后由新实测覆盖。
      final gap = rowStride == 2 && index.isOdd;
      return expected == count && (gap || !reordered) ? shiftedIndex(index) : null;
    });
    return !reordered && expected == count && _layout.shiftRows(count, shiftedIndex);
  }

  // ---- 布局 ----

  // 常驻条目或共享宽度的行只需读取本轮布局，独立宽度的懒项则保留离窗测量。
  bool get _measureWindowOnly => source.mountsAll || (_spec is RowSpec && (_spec as RowSpec).sharedCrossExtent);
  double _mountedCross = 0;
  _CrossExtents? _lazyCross;

  double _mainOf(RenderBox child) => constraints.axis == .vertical ? child.size.height : child.size.width;

  /// 上一轮已定位、仍与视口相交的首个条目：(序号, 相对视口起点的位置)。
  (int, double)? _visibleAnchor(int count) {
    if (constraints.remainingPaintExtent <= 0) return null;
    final start = constraints.scrollOffset;
    final end = start + constraints.remainingPaintExtent;
    (int, double)? result;
    for (final slot in source.activeSlots) {
      if (slot.index >= count) continue;
      final data = slot.box!.parentData! as VirtualItemParentData;
      if (data.extent <= 0 || data.layoutOffset + data.extent <= start || data.layoutOffset >= end) continue;
      if (result == null || slot.index < result.$1) result = (slot.index, data.layoutOffset - start);
    }
    return result;
  }

  @override
  void performLayout() {
    correction = 0;
    _paintStart = constraints.localPixels;
    runLayoutCallback();
    _previousPixels = constraints.localPixels;
    _contentDirty = false;
  }

  void _resize() {
    final total = _layout.total;
    final cross = math.max(constraints.crossAxisExtent, _lazyCross?.peak ?? _mountedCross);
    size = insets.inflateSize(constraints.axis == .vertical ? .new(cross, total) : .new(total, cross));
  }

  @override
  void layoutCallback() {
    if (source.mountsAll) return _layoutMounted();
    // 槽位重排会先改序号，再更新几何。只能在 beginLayout 前用旧序号和旧位置选取阅读锚。
    final preparing = _shifts.isNotEmpty || _semanticsGeneration != source.generation;
    final before = preparing ? _visibleAnchor(_layout.count) : null;
    final key = before == null ? null : source.keyAt(before.$1);
    if (_shifts.isNotEmpty) {
      _selectionObservers?.forEach((observer) => observer.selectionItemsWillShift(this, _shifts));
    }
    final reordered = source.beginLayout();
    final count = source.childCount;
    final layout = _layout;
    final migrate = _shifts.isNotEmpty || reordered;
    final sliding =
        !migrate &&
        _reveal == null &&
        // 远跳的校准帧要先确定目标锚点，不能让滑窗快路先改动它之前的估值。
        !constraints.state.hasRowRequest &&
        _semanticsGeneration == source.generation &&
        _mountedCrossAxisDirection == constraints.crossAxisDirection;
    final steady = sliding && !_contentDirty;
    final forward = constraints.localPixels >= _previousPixels;
    final shifted = migrate && before != null && count > 0;
    var anchor = before;
    if (shifted) {
      // 在原可见区内换位则跟随 Key。锚被移出阅读区或删除时，由原槽的后继接续，
      // 不因一条离窗项调入就滚走整屏；明确通知的增删仍按位移折算。
      final index = reordered && key != null ? source.slotForKey(key) : null;
      final visible =
          index != null &&
          index >= before.$1 &&
          index < layout.count &&
          layout.startOf(index) < constraints.scrollOffset + constraints.remainingPaintExtent;
      anchor = (visible ? index : shiftedIndex(before.$1, followNext: true)!.clamp(0, count - 1), before.$2);
    } else if (anchor == null || anchor.$1 >= count) {
      anchor = steady && layout.orderedPositions && (!layout.usesEstimates || forward) ? null : _visibleAnchor(count);
    }
    // 选锚必须读取旧前缀。即使总数没变，等量替换也须剔除已删除行的实测。
    final migrated = migrate && _shiftMeasurements(count, reordered: reordered);
    if (_shifts.isNotEmpty) _shifts.clear();
    final reset = !migrated && layout.sync(count, constraints, force: reordered);
    // 重建和按行定位也会置 _contentDirty，不能因此丢掉未重新进入窗口的测量。
    if (reset) {
      _mountedCross = 0;
      if (!migrate) _lazyCross = null;
      _unmeasured = true;
    }
    final slack = sliding && !reset && _window.isNotEmpty ? _slack : 0.0;
    _bias = slack == 0 ? 0 : (_bias + _previousPixels - constraints.localPixels).clamp(-slack, slack);
    // 紧邻窗口的自然段只首测一个单元以校准总行程；最终挂载仍由本段的预取范围决定。
    final probe =
        constraints.viewportMainAxisExtent > 0 &&
        _unmeasured &&
        layout.usesEstimates &&
        constraints.localPixels + 2 * constraints.viewportMainAxisExtent > 0 &&
        constraints.localPixels < layout.total + constraints.viewportMainAxisExtent;
    if (count == 0 ||
        !probe &&
            _reveal == null &&
            !shifted &&
            (constraints.viewportMainAxisExtent == 0 ||
                constraints.remainingCacheExtent <= 0 ||
                layout.total > 0 && constraints.localPixels >= layout.total + constraints.cache)) {
      // 离窗时仅交还活跃槽；未经测量的自然段保留估值，不能提前构建第 0 行。
      _setWindow(const []);
      _resize();
      if (count == 0) _cancelReveal();
      _notifySelectionLayout();
      return;
    }
    _mountedCrossAxisDirection = constraints.crossAxisDirection;
    if (reset || !steady || !layout.orderedPositions || !_advance()) {
      _layoutWindow(anchor, anchorShifted: shifted, reuse: steady && !reset && forward);
    }
    _notifySelectionLayout();
  }

  void _layoutMounted() {
    final layout = _layout;
    final count = source.childCount;
    final measure = layout.sync(count, constraints) || _contentDirty;
    if (measure) {
      _mountedCross = 0;
      final childConstraints = layout.childConstraints(constraints);
      for (var index = 0; index < count; index++) {
        layout.measure(index, _mainOf(source.layoutChild(index, childConstraints)));
      }
    }
    // 方向不改变尺寸；常驻离屏项也要更新物理坐标，供 ensureVisible 与语义变换使用。
    if (measure || _mountedCrossAxisDirection != constraints.crossAxisDirection) {
      for (var index = 0; index < count; index++) {
        _place(index);
      }
      _mountedCrossAxisDirection = constraints.crossAxisDirection;
    }
    final start = constraints.scrollOffset + constraints.cacheOrigin;
    final length = constraints.remainingCacheExtent;
    _setWindow(length > 0 ? layout.indicesIn(start, start + length) : const []);
    _finish(constraints.scrollOffset);
  }

  /// 仅滑动、规格与内容均未变化时，不重新测量重叠区；尺寸估计失准才完整校准。
  bool _advance() {
    final layout = _layout, c = constraints;
    if (_window.isEmpty || c.remainingCacheExtent <= 0) return false;
    final start = _start(c.scrollOffset);
    if (start >= layout.total) return false;
    final end = _end(c.scrollOffset);
    var next = layout.indicesIn(start, end);
    if (next.isEmpty) return false;
    final first = _window.first, last = _window.last;
    // 空闲边最多提前回收一步，只动偏置保留区；继续同向滑动时不把它们重新挂回。
    final step = c.localPixels - _previousPixels;
    if (c.state.isDirectDrag && step * _bias < 0) {
      if (step > 0 && next.last >= last) {
        if (next.last == last) next = layout.indicesIn(_start(c.scrollOffset + math.min(step, -_bias)), end);
        if (next.isEmpty) return false;
        if (next.first < first) next = IndexSpan(first, next.last + 1);
      } else if (step < 0 && next.first <= first) {
        if (next.first == first) next = layout.indicesIn(start, _end(c.scrollOffset + math.max(step, -_bias)));
        if (next.isEmpty) return false;
        if (next.last > last) next = IndexSpan(next.first, last + 1);
      }
    }
    if (first == next.first && last == next.last) {
      _finish(c.scrollOffset);
      return true;
    }
    source.prepareWindow(next, sliding: true);
    final box = layout.childConstraints(c);
    var limit = next.last + 1;
    var resized = false;
    for (var i = next.first; i < limit; i++) {
      if (i >= first && i <= last) {
        i = last; // 重叠区已定位。
        continue;
      }
      final child = source.layoutChild(i, box);
      if (layout.usesEstimates && layout.measure(i, _mainOf(child))) {
        // 前缀变高、变矮或远跳时，必须按真实可见锚点重新校准。
        if (i < first || next.first > last) return false;
        resized = true;
      }
      _place(i, child);
      // 尾部变化不影响已有条目的位置。按实测边界停下或再补一整行，不回扫窗口。
      final after = i + 1;
      if (resized && after < layout.count) {
        if (layout.startOf(after) >= end - precisionErrorTolerance) {
          limit = after;
          break;
        }
        if (after == limit) limit = layout.unitOf(after).$2;
      }
    }
    if (limit != next.last + 1) next = IndexSpan(next.first, limit);
    _setWindow(next, sliding: true);
    _finish(c.scrollOffset);
    return true;
  }

  void _layoutWindow((int, double)? anchor, {required bool anchorShifted, required bool reuse}) {
    if (_measureWindowOnly) _mountedCross = 0;
    final layout = _layout;
    final count = source.childCount;
    final childConstraints = layout.childConstraints(constraints);
    var pixels = constraints.scrollOffset;
    // 起点没有待保留的离屏内容；零高首项展开应自然露出，而非被锚点修正滚走。
    if (pixels <= precisionErrorTolerance) anchor = (0, 0);
    late final visited = <int>{};
    double? rowCorrection;

    void keepAnchor() {
      if ((_rowAnchor ?? anchor) case (final index, final relative)) {
        final local = layout.startOf(index) - relative;
        pixels = math.max(0.0, local);
        // 窗口从本段第 0 项起查，但目标靠近起边时，视口起点可以落在前一个段里。
        if (_rowAnchor != null) {
          rowCorrection = math.max(-constraints.precedingScrollExtent, local) - constraints.localPixels;
        }
      }
    }

    bool measureUnit(int index) {
      final (first, end) = layout.unitOf(index);
      var changed = false;
      for (var i = first; i < end; i++) {
        // 绑定通知必须先完成 build，再读取新条目的真实尺寸。
        changed |= layout.measure(i, _mainOf(source.layoutChild(i, childConstraints)));
        visited.add(i);
      }
      if (changed) keepAnchor();
      return changed;
    }

    final initial = _unmeasured;
    if (_unmeasured) {
      _unmeasured = false;
      if (layout.usesEstimates) {
        // 先测真实条目再定窗口，等高内容无需调用方提供任何尺寸提示。
        measureUnit(anchor?.$1 ?? 0);
        keepAnchor();
      }
    }
    if (anchorShifted) {
      // 同帧增删可保持总数量和类型序列不变，先按新序号定位窗口。
      keepAnchor();
    }

    // 缩短列表时不能改跳末行；GlobalKey 跨宿主移接也不能把旧命令带过去。
    final owner = constraints.state;
    if (_reveal case final request? when request.index >= businessCount || request.owner != owner) {
      _cancelReveal();
    }
    if (_reveal case final reveal? when _rowAnchor == null) {
      final before = owner.offset;
      final index = reveal.index * rowStride;
      measureUnit(index);
      if (_reveal != reveal) {
        // 构建目标时另一条命令已接管；收回临时测量项，不发布旧目标。
        _setWindow(_window);
        _resize();
        return;
      }
      final viewportExtent = constraints.viewportMainAxisExtent;
      // 末行之后还可能有别的段，最大行程由整个视口在实测后统一裁定。
      final relative = reveal.alignment * (viewportExtent - _mainOf(source.childAt(index)!));
      _rowAnchor = (index, relative);
      final local = layout.startOf(index) - relative;
      final target = math.max(-constraints.precedingScrollExtent, local);
      final current = constraints.localPixels;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (_reveal != reveal) return;
        _reveal = null;
        _rowAnchor = null;
        bool reached() {
          if (!attached || !owner.hasDimensions || constraints.state != owner || constraints.axis != owner.axis) {
            return false;
          }
          final position = constraints.precedingScrollExtent + layout.startOf(index) - relative;
          final goal = position.clamp(owner.minScrollExtent, owner.maxScrollExtent);
          return (owner.offset - goal).abs() <= precisionErrorTolerance * math.max(1, goal.abs());
        }

        final success = reached();
        owner.endRowJump(_cancelReveal, success ? before : null);
        reveal.complete(success);
      });
      if ((target - current).abs() > precisionErrorTolerance) {
        final window = [index];
        _setWindow(window);
        _place(index);
        correction = target - current;
        _resize();
        return;
      }
    }

    if (anchor == null && pixels < layout.total && constraints.remainingPaintExtent > 0) {
      if (layout.anchorAt(pixels) case final index?) anchor = (index, layout.startOf(index) - pixels);
    }

    var window = const <int>[];
    // 两种布局都先预告候选窗口。连续单元一次向两端推进，瀑布流只在实测改变列位置时重查。
    search:
    while (constraints.remainingCacheExtent > 0) {
      final start = _start(pixels);
      if (start >= layout.total && layout.total > 0) break;
      final candidates = layout.indicesIn(start, _end(pixels));
      source.prepareWindow(candidates);
      if (candidates.isEmpty) break;
      // 定高行的位置不受子项测量影响。显式行定位仍需处理已先行测量的目标。
      if (!layout.usesEstimates && _reveal == null) {
        for (final index in candidates) {
          source.layoutChild(index, childConstraints);
        }
        window = candidates;
        break;
      }
      if (!layout.orderedPositions) {
        for (final index in candidates) {
          // 向前平移只测新卡片；向上补列头时仍需校准各列的起点。
          if ((reuse || visited.contains(index)) && source.childAt(index) != null) continue;
          if (measureUnit(index)) continue search;
        }
        window = candidates;
        break;
      }

      // 一个缓存窗口足以容纳短段估值时从头校准。长段远跳仍从候选首行开始，不遍历前缀。
      var first = initial && layout.total <= constraints.remainingCacheExtent ? 0 : layout.unitOf(candidates.first).$1;
      var next = first;
      while (true) {
        if (first > 0 && layout.startOf(first) > _start(pixels) + precisionErrorTolerance) {
          first = layout.unitOf(first - 1).$1;
          measureUnit(first);
          continue;
        }
        if (next >= count || next > first && layout.startOf(next) >= _end(pixels) - precisionErrorTolerance) break;
        if (!visited.contains(next) || source.childAt(next) == null) measureUnit(next);
        next = layout.unitOf(next).$2;
      }
      window = layout.indicesIn(_start(pixels), _end(pixels));
      break;
    }
    _setWindow(window);
    for (final index in window) {
      _place(index);
    }
    _finish(pixels, rowCorrection: rowCorrection);
  }

  void _setWindow(List<int> window, {bool sliding = false}) {
    source.endLayout(window, sliding: sliding);
    final previous = _window;
    final changed = previous is IndexSpan && window is IndexSpan
        ? previous.start != window.start || previous.end != window.end
        : !listEquals(previous, window);
    if (changed) _window = window;
    if (changed || _semanticsGeneration != source.generation) markNeedsSemanticsUpdate();
    _semanticsGeneration = source.generation;
  }

  void _place(int index, [RenderBox? child]) {
    child ??= source.childAt(index)!;
    if (constraints.allowCrossOverflow) {
      final cross = constraints.axis == .vertical ? child.size.width : child.size.height;
      if (_measureWindowOnly) {
        _mountedCross = math.max(_mountedCross, cross);
      } else if (cross > constraints.crossAxisExtent) {
        (_lazyCross ??= _CrossExtents()).measure(index, cross, source);
      } else {
        _lazyCross?.measure(index, 0, source);
      }
    }
    (child.parentData! as VirtualItemParentData)
      ..layoutOffset = _layout.startOf(index)
      ..extent = _mainOf(child)
      ..crossAxisOffset = _layout.crossOf(index, child.size, constraints);
  }

  void _finish(double pixels, {double? rowCorrection}) {
    correction = rowCorrection ?? pixels - constraints.scrollOffset;
    _resize();
    if (correction.abs() > precisionErrorTolerance) return;
    if (_layout.orderedPositions && _window.isNotEmpty) {
      final c = constraints;
      final first = _window.first;
      final next = _window.last + 1;
      _panMin = first == 0 ? double.negativeInfinity : _layout.startOf(first) + c.cache - c.localPixels;
      _panMax = next == _layout.count
          ? double.infinity
          : _layout.startOf(next) - c.viewportMainAxisExtent - c.cache - c.localPixels;

      return;
    }
    // 瀑布流各列起点不一致，只承诺本轮补测过的像素范围。
    _panMin = _panMax = _bias;
    _layout.beginRetain();
    for (final index in _window) {
      final child = source.childAt(index)!;
      final painted = paintsChild(child);
      if (child is ItemRenderBoundary) child.visible = painted;
      if (painted) _layout.retain(index);
    }
  }

  // ---- 定位、绘制、命中、语义 ----

  double? childScrollOffset(RenderObject child) {
    final data = child.parentData! as VirtualItemParentData;
    return data.active ? VirtualSegment.leading(insets, constraints.axisDirection) + data.layoutOffset : null;
  }

  // 位置按当前约束即时换算，滚动不需要逐项改写 parentData。
  Offset _paintOffsetOf(RenderBox child) {
    final data = child.parentData! as VirtualItemParentData;
    final logical = data.layoutOffset;
    final main = axisDirectionIsReversed(constraints.axisDirection) ? _layout.total - logical - data.extent : logical;
    // 跨窗测到更宽的行时，只调整绘制、命中与语义投影，不逐行重排。
    final vertical = constraints.axis == .vertical;
    final padding = insets;
    var cross = data.crossAxisOffset;
    final spec = _spec;
    if (constraints.allowCrossOverflow &&
        spec is RowSpec &&
        spec.tracks == null &&
        (spec.center || constraints.crossAxisDirection == .left)) {
      final extent = vertical ? size.width - padding.horizontal : size.height - padding.vertical;
      final item = vertical ? child.size.width : child.size.height;
      final extra = extent - math.max(constraints.crossAxisExtent, item);
      cross += spec.center ? extra / 2 : extra;
    }
    return vertical ? .new(padding.left + cross, padding.top + main) : .new(padding.left + main, padding.top + cross);
  }

  @override
  bool paintsChild(RenderObject child) {
    final data = child.parentData! as VirtualItemParentData;
    return data.active &&
        data.extent > 0 &&
        data.layoutOffset < _paintStart + constraints.viewportMainAxisExtent &&
        data.layoutOffset + data.extent > _paintStart;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final index in _window) {
      final child = source.childAt(index);
      if (child == null) continue;
      final visible = paintsChild(child);
      if (child is ItemRenderBoundary) child.visible = visible;
      if (visible) {
        context.paintChild(child, offset + _paintOffsetOf(child));
      }
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (var i = _window.length - 1; i >= 0; i--) {
      final child = source.childAt(_window[i]);
      if (child != null &&
          paintsChild(child) &&
          result.addWithPaintOffset(
            offset: _paintOffsetOf(child),
            position: position,
            hitTest: (result, point) => child.hitTest(result, position: point),
          )) {
        return true;
      }
    }
    return false;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final data = child.parentData! as VirtualItemParentData;
    // 常驻和活跃子项保留真实变换，离屏时 ensureVisible 与选区自动滚动仍需要它；停放子项不参与坐标换算。
    if (data.active && hasSize) {
      final offset = _paintOffsetOf(child);
      transform.translateByDouble(offset.dx, offset.dy, 0, 1);
    } else {
      transform.setZero();
    }
  }

  @override
  void visitChildrenForSemantics(RenderObjectVisitor visitor) {
    // 语义覆盖整个缓存窗口，读屏才能顺序滑到视口外的下一项；裁剪交给视口。
    for (final index in _window) {
      if (source.childAt(index) case final child?) visitor(child);
    }
  }
}
