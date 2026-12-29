import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../../position.dart';
import 'child_source.dart';
import 'layout.dart';
import 'rows.dart' show RowSpec;

/// 条目共享的重绘和语义边界，停放时解除图层挂接。
class ItemRenderBoundary extends RenderRepaintBoundary {
  ItemRenderBoundary(this.repaintBoundary, this._index);

  int? _index;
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

  bool repaintBoundary;
  bool _visible = false;

  @override
  bool get isRepaintBoundary => repaintBoundary;

  set visible(bool value) {
    if (_visible == value) return;
    _visible = value;
    // 取消离屏边界的旧图层挂接，避免脏子树在 flushPaint 中独立重画。
    if (!value) layer?.remove();
  }
}

class _Reveal {
  _Reveal(this.index, this.alignment);

  // 保留业务行号，真正布局时才换算为带分隔项的槽位。
  int index;
  final double alignment;
  final completer = Completer<bool>();

  void complete(bool value) {
    if (!completer.isCompleted) completer.complete(value);
  }
}

/// 只为实测溢出的懒条目分配数值页。行变窄时只重查本页，离窗的次宽行仍可接管行程。
class _CrossExtents {
  static const _size = 64;
  final _pages = <int, Float64List>{};
  // 同一宽度可能是多页的峰值，计数归零才移除。
  final _peaks = SplayTreeMap<double, int>();

  double get peak => _peaks.lastKey() ?? 0;

  void record(int index, double extent) {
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
    if (next < previous) {
      for (var i = 0; i < _size; i++) {
        next = math.max(next, page[i]);
        if (next == previous) return;
      }
    }
    if (previous > 0) {
      final count = _peaks[previous]!;
      if (count == 1) {
        _peaks.remove(previous);
      } else {
        _peaks[previous] = count - 1;
      }
    }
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

  int? lazyCount;
  @override
  int get businessCount => lazyCount ?? source.childCount;
  @override
  bool get lazy => !source.mountsAll;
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
    final c = constraints;
    if (c.position.isDirectDrag) return math.max(0, c.cache - c.viewportMainAxisExtent / 8);
    return c.position.isFlinging || c.position.isWheeling ? c.cache / 2 : 0;
  }

  double _start(double pixels) => math.max(0, pixels - constraints.cache + _bias);
  double _end(double pixels) =>
      pixels + constraints.viewportMainAxisExtent + math.min(0.0, constraints.localPixels) + constraints.cache + _bias;

  @override
  bool canPan(double delta) {
    if (!hasSize) return false;
    _paintStart = constraints.localPixels + delta;
    if (_contentDirty || _selectionObservers?.isNotEmpty == true || correction != 0) return false;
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
    if (isRepaintBoundary) markNeedsPaint();
    return true;
  }

  bool _unmeasured = true;
  AxisDirection? _mountedCrossAxisDirection;
  int _semanticsGeneration = -1;

  /// 对应 VirtualList 自身的 key，不是条目的 key 或外围留白的 key。
  Key? listKey;
  int rowStride = 1;
  bool get isLazyList => lazy && _spec is RowSpec && (_spec as RowSpec).tracks == null;
  _Reveal? _reveal;
  // 上次布局后的条目增删，按通知顺序记录 (起点, 增量)。
  final List<(int, int)> _shifts = [];
  Set<VirtualSelectionObserver>? _selectionObservers;

  void addSelectionObserver(VirtualSelectionObserver observer) => (_selectionObservers ??= {}).add(observer);

  void removeSelectionObserver(VirtualSelectionObserver observer) => _selectionObservers?.remove(observer);

  void unbindSelectionItem(RenderBox item) {
    for (final observer in _selectionObservers ?? const <VirtualSelectionObserver>{}) {
      observer.selectionItemWillUnbind(item);
    }
  }

  /// 活跃窗口按业务序号遍历，回收池的子树仍挂载，不能用物理子链推断文档序。
  void visitSelectionItems(void Function(int index, RenderBox child) visit) {
    for (final index in _window) {
      if (source.childAt(index) case final child?) visit(index, child);
    }
  }

  @override
  void detach() {
    super.detach();
    _notifySelectionLayout();
  }

  void _notifySelectionLayout() {
    for (final observer in _selectionObservers ?? const <VirtualSelectionObserver>{}) {
      observer.selectionSegmentDidLayout(this);
    }
  }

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

  ScrollHostPosition? get _position => hasSize ? constraints.position : null;

  /// 按业务行号定位，跳过 separated 的分隔项。
  Future<bool> revealIndex(int index, double alignment) {
    // 新请求覆盖尚未执行的旧请求，旧请求按未完成返回。
    _cancelReveal();
    final position = _position;
    position?.stop();
    if (businessCount == 0) return .value(false);
    final request = _reveal = _Reveal(index.clamp(0, businessCount - 1), alignment);
    // 定位是一次跳转：先停下惯性、平滑滚轮等进行中的活动。
    position?.cancelRowRequest = _cancelReveal;
    scheduleLayoutCallback();
    return request.completer.future;
  }

  void _cancelReveal() {
    _reveal?.complete(false);
    _reveal = null;
    if (_position?.cancelRowRequest == _cancelReveal) _position?.cancelRowRequest = null;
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

  int _shifted(int index) {
    for (final (start, delta) in _shifts) {
      if (delta > 0) {
        if (index >= start) index += delta;
      } else if (index >= start - delta) {
        index += delta;
      } else if (index >= start) {
        index = start;
      }
    }
    return index;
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

  void _resize(double total) {
    final cross = math.max(constraints.crossAxisExtent, _lazyCross?.peak ?? _mountedCross);
    size = constraints.axis == .vertical ? Size(cross, total) : Size(total, cross);
  }

  @override
  void layoutCallback() {
    // 插入后旧序号处可能换了类型，先记下 recycler 的可见条目再让来源回收槽位。
    final beforeShift = _shifts.isEmpty ? null : _visibleAnchor(_layout.count);
    if (_shifts.isNotEmpty) {
      for (final observer in _selectionObservers ?? const <VirtualSelectionObserver>{}) {
        observer.selectionItemsWillShift(this, _shifts);
      }
    }
    final reordered = source.beginLayout();
    final count = source.childCount;
    final layout = _layout;
    final sliding =
        _shifts.isEmpty &&
        _reveal == null &&
        // 远跳的校准帧要先确定目标锚点，不能让滑窗快路先改动它之前的估值。
        constraints.position.cancelRowRequest == null &&
        !source.mountsAll &&
        !reordered &&
        _semanticsGeneration == source.generation &&
        _mountedCrossAxisDirection == constraints.crossAxisDirection;
    final steady = sliding && !_contentDirty;
    final forward = constraints.localPixels >= _previousPixels;
    var anchor = source.mountsAll || (steady && layout.orderedPositions && (!layout.usesEstimates || forward))
        ? null
        : _visibleAnchor(count);
    if (_shifts.isNotEmpty) {
      // 同帧增删后总数可能未变，但序号不再代表原来的条目。
      _lazyCross = null;
      if (beforeShift != null && count > 0) {
        anchor = (_shifted(beforeShift.$1).clamp(0, count - 1), beforeShift.$2);
      }
      _shifts.clear();
    }
    final reset = layout.sync(count, constraints, force: reordered);
    // 重建和按行定位也会置 _contentDirty，不能因此丢掉未重新进入窗口的测量。
    if (reset) {
      _mountedCross = 0;
      _lazyCross = null;
      _unmeasured = true;
    }
    _bias = sliding && !reset && _window.isNotEmpty && _selectionObservers?.isNotEmpty != true
        ? (_bias + _previousPixels - constraints.localPixels).clamp(-_slack, _slack)
        : 0;
    if (count == 0) {
      source.endLayout(const []);
      _setWindow(const []);
      _contentDirty = false;
      _resize(0);
      _cancelReveal();
      _notifySelectionLayout();
      return;
    }
    // 紧邻视口的自然段首测一个单元以稳定短列表范围，远端段不逐一探测。
    final probe =
        _unmeasured &&
        layout.usesEstimates &&
        constraints.localPixels + 2 * constraints.viewportMainAxisExtent > 0 &&
        constraints.localPixels < layout.total + constraints.viewportMainAxisExtent;
    if (!source.mountsAll &&
        !probe &&
        _reveal == null &&
        beforeShift == null &&
        (constraints.remainingCacheExtent <= 0 ||
            layout.total > 0 && constraints.localPixels >= layout.total + constraints.cache)) {
      // 离窗时仅交还活跃槽；未经测量的自然段保留估值，不能提前构建第 0 行。
      source.endLayout(const []);
      _setWindow(const []);
      _resize(layout.total);
      _notifySelectionLayout();
      return;
    }
    if (source.mountsAll) {
      _layoutMounted(reset);
    } else {
      _mountedCrossAxisDirection = constraints.crossAxisDirection;
      if (reset || !steady || !layout.orderedPositions || !_advance()) {
        _layoutWindow(anchor, anchorShifted: beforeShift != null, reuse: steady && !reset && forward);
      }
      _notifySelectionLayout();
    }
  }

  void _layoutMounted(bool reset) {
    final layout = _layout;
    if (_contentDirty || reset) {
      _mountedCross = 0;
      final count = source.childCount;
      final childConstraints = layout.childConstraints(constraints);
      for (var index = 0; index < count; index++) {
        layout.measure(index, _mainOf(source.layoutChild(index, childConstraints)));
      }
      for (var index = 0; index < count; index++) {
        _place(index);
      }
      _contentDirty = false;
      _unmeasured = false;
    } else if (_mountedCrossAxisDirection != constraints.crossAxisDirection) {
      // 方向不改变尺寸；常驻离屏项也要更新物理坐标，供 ensureVisible 与语义变换使用。
      for (var index = 0; index < source.childCount; index++) {
        final child = source.childAt(index)!;
        (child.parentData! as VirtualItemParentData).crossAxisOffset = layout.crossOf(index, child.size, constraints);
      }
    }
    _mountedCrossAxisDirection = constraints.crossAxisDirection;
    final start = math.max(0.0, constraints.scrollOffset + constraints.cacheOrigin);
    _setWindow(
      constraints.remainingCacheExtent > 0
          ? layout.indicesIn(start, start + constraints.remainingCacheExtent)
          : const [],
    );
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
      _place(i);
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
    source.endLayout(next, sliding: true);
    _setWindow(next);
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
    final visited = <int>{};

    void keepAnchor() {
      if (anchor case (final index, final relative)) pixels = math.max(0.0, layout.startOf(index) - relative);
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

    // 未显式通知删除但列表已缩短时，不得把原目标悄悄换成新的末行。
    if (_reveal case final request? when request.index >= businessCount) _cancelReveal();
    if (_reveal case final reveal?) {
      _reveal = null;
      final owner = constraints.position;
      final before = owner.pixels;
      void cancel() {
        if (owner.cancelRowRequest == cancel) owner.cancelRowRequest = null;
        reveal.complete(false);
      }

      owner.cancelRowRequest = cancel;
      final index = reveal.index * rowStride;
      measureUnit(index);
      final viewportExtent = constraints.viewportMainAxisExtent;
      // 末行之后还可能有别的段，最大行程由整个视口在实测后统一裁定。
      final target = math.max(
        -constraints.precedingScrollExtent,
        layout.startOf(index) - reveal.alignment * (viewportExtent - _mainOf(source.childAt(index)!)),
      );
      final current = constraints.localPixels;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (owner.cancelRowRequest != cancel) return;
        owner.cancelRowRequest = null;
        final success = attached && owner.alive;
        if (success) owner.commitRowJump(before);
        reveal.complete(success);
      });
      if ((target - current).abs() > precisionErrorTolerance) {
        final window = [index];
        source.endLayout(window);
        _setWindow(window);
        _place(index);
        correction = target - current;
        _resize(layout.total);
        return;
      }
    }

    if (anchor == null && pixels < layout.total && constraints.remainingPaintExtent > 0) {
      if (layout.anchorAt(pixels) case final index?) anchor = (index, layout.startOf(index) - pixels);
    }

    var window = const <int>[];
    if (constraints.remainingCacheExtent > 0) {
      double cacheStart() => _start(pixels);
      double cacheEnd() => _end(pixels);

      if (layout.orderedPositions) {
        final start = cacheStart();
        if (start < layout.total || layout.total == 0) {
          final candidates = layout.indicesIn(start, cacheEnd());
          source.prepareWindow(candidates);
          if (candidates.isNotEmpty) {
            // 从中间打开短段时，若一个缓存窗口足以容纳整段的估值，就从头校准。
            // 长段仍从候选首行开始，远跳不遍历前缀。
            var first = initial && layout.total <= constraints.remainingCacheExtent
                ? 0
                : layout.unitOf(candidates.first).$1;
            var next = first;
            // 连续单元只推进一次；尺寸变化时检查新边界，不重新分配和扫描已测前缀。
            while (true) {
              if (first > 0 && layout.startOf(first) > cacheStart() + precisionErrorTolerance) {
                first = layout.unitOf(first - 1).$1;
                measureUnit(first);
                continue;
              }
              if (next >= count || (next > first && layout.startOf(next) >= cacheEnd() - precisionErrorTolerance)) {
                break;
              }
              if (!visited.contains(next) || source.childAt(next) == null) measureUnit(next);
              next = layout.unitOf(next).$2;
            }
            window = layout.indicesIn(cacheStart(), cacheEnd());
          }
        }
      } else {
        // 瀑布流的候选不连续，实测后必须重新按各列查询，避免构建已被推到窗口外的条目。
        while (true) {
          final start = cacheStart();
          if (start >= layout.total && layout.total > 0) break;
          final candidates = layout.indicesIn(start, cacheEnd());
          source.prepareWindow(candidates);
          var changed = false;
          for (final index in candidates) {
            // 向前平移时只测新卡片；向上补列头时仍需校准各列的起点。
            if ((reuse || visited.contains(index)) && source.childAt(index) != null) continue;
            if (measureUnit(index)) {
              changed = true;
              break;
            }
          }
          if (!changed) {
            window = candidates;
            break;
          }
        }
      }
    }
    source.endLayout(window);
    _setWindow(window);
    for (final index in window) {
      _place(index);
    }
    _finish(pixels);
  }

  void _setWindow(List<int> window) {
    final previous = _window;
    final changed = previous is IndexSpan && window is IndexSpan
        ? previous.start != window.start || previous.end != window.end
        : !listEquals(previous, window);
    if (changed) _window = window;
    if (changed || _semanticsGeneration != source.generation) markNeedsSemanticsUpdate();
    _semanticsGeneration = source.generation;
  }

  void _place(int index) {
    final child = source.childAt(index)!;
    if (constraints.allowCrossOverflow) {
      final cross = constraints.axis == .vertical ? child.size.width : child.size.height;
      if (_measureWindowOnly) {
        _mountedCross = math.max(_mountedCross, cross);
      } else if (cross > constraints.crossAxisExtent) {
        (_lazyCross ??= _CrossExtents()).record(index, cross);
      } else {
        _lazyCross?.record(index, 0);
      }
    }
    (child.parentData! as VirtualItemParentData)
      ..layoutOffset = _layout.startOf(index)
      ..extent = _mainOf(child)
      ..crossAxisOffset = _layout.crossOf(index, child.size, constraints);
  }

  void _finish(double pixels) {
    correction = pixels - constraints.scrollOffset;
    _resize(_layout.total);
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
    return data.active ? data.layoutOffset : null;
  }

  // 位置按当前约束即时换算，滚动不需要逐项改写 parentData。
  Offset _paintOffsetOf(RenderBox child) {
    final data = child.parentData! as VirtualItemParentData;
    final logical = data.layoutOffset;
    final main = axisDirectionIsReversed(constraints.axisDirection) ? _layout.total - logical - data.extent : logical;
    // 跨窗测到更宽的行时，只调整绘制、命中与语义投影，不逐行重排。
    final vertical = constraints.axis == .vertical;
    var cross = data.crossAxisOffset;
    final spec = _spec;
    if (constraints.allowCrossOverflow &&
        spec is RowSpec &&
        spec.tracks == null &&
        (spec.center || constraints.crossAxisDirection == .left)) {
      final extent = vertical ? size.width : size.height;
      final item = vertical ? child.size.width : child.size.height;
      final extra = extent - math.max(constraints.crossAxisExtent, item);
      cross += spec.center ? extra / 2 : extra;
    }
    return vertical ? .new(cross, main) : .new(main, cross);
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
