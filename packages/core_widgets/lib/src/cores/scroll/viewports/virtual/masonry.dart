import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../../../flutter_widgets.dart';
import '../../../../foundation/extent_index.dart' show ExtentIndex;
import 'internal/items.dart';
import 'internal/layout.dart';

/// 沿最短列排列自然尺寸条目的瀑布流。
///
/// 列数四选一：[crossAxisCount] 固定数量，[itemWidth]、[minCrossAxisExtent]、
/// [maxCrossAxisExtent] 按可用宽度自适应。
class VirtualMasonry extends TiledItems {
  /// 一次挂载全部子项，滚动时只绘制可见项。
  const VirtualMasonry({
    super.key,
    super.padding,
    required super.children,
    super.crossAxisCount,
    super.itemWidth,
    super.minCrossAxisExtent,
    super.maxCrossAxisExtent,
    super.spacing,
    super.mainAxisSpacing,
    super.crossAxisSpacing,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  });

  /// 按需构建。离开缓存区时销毁未请求保活的子树。
  /// `scrollCacheExtent` 独立控制本段前后预取，默认各 250px，也可按实际视口长度指定倍数。
  const VirtualMasonry.builder({
    super.key,
    super.padding,
    required int super.itemCount,
    super.scrollCacheExtent,
    required IndexedWidgetBuilder super.itemBuilder,
    super.findChildIndexCallback,
    super.addAutomaticKeepAlives = true,
    super.crossAxisCount,
    super.itemWidth,
    super.minCrossAxisExtent,
    super.maxCrossAxisExtent,
    super.spacing,
    super.mainAxisSpacing,
    super.crossAxisSpacing,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  });

  /// 按类型复用子树。订阅构建器收到的活索引，换绑时只更新依赖索引的内容。
  /// `scrollCacheExtent` 独立控制本段前后预取，默认各 250px，也可按实际视口长度指定倍数。
  const VirtualMasonry.recycler({
    super.key,
    super.padding,
    required int super.itemCount,
    super.scrollCacheExtent,
    required Widget Function(BuildContext, ValueListenable<int>) itemBuilder,
    super.itemType,
    super.maxRecycledItems = 32,
    super.crossAxisCount,
    super.itemWidth,
    super.minCrossAxisExtent,
    super.maxCrossAxisExtent,
    super.spacing,
    super.mainAxisSpacing,
    super.crossAxisSpacing,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  }) : super(recycler: itemBuilder);

  /// 传递列宽、列数和间距给虚拟布局器。业务层直接设置构造参数。
  @internal
  @override
  VirtualLayoutSpec get spec => _MasonrySpec(tracks, mainAxisSpacing);
}

class const _MasonrySpec(final VirtualTracks tracks, final double mainAxisSpacing) extends VirtualLayoutSpec {
  this : assert(mainAxisSpacing >= 0 && mainAxisSpacing < double.infinity);

  @override
  VirtualLayout createLayout() => _MasonryLayout(this);

  @override
  bool operator ==(Object other) =>
      other is _MasonrySpec && tracks == other.tracks && mainAxisSpacing == other.mainAxisSpacing;

  @override
  int get hashCode => Object.hash(tracks, mainAxisSpacing);
}

class _MasonryTile(final int index, final _Lane lane, var double start, var double end, final bool prepended) {
  void shift(double delta) {
    start += delta;
    end += delta;
  }
}

/// 列与连续目录共享同一份几何，补测后直接从两端读边界，不再维护独立的列头、列尾数组。
class _Lane(final int number, var double origin, final double spacing) {
  final tiles = ListQueue<_MasonryTile>();
  int? visibleFirst;
  double get head => tiles.isEmpty ? origin : tiles.first.start;
  double get tail => tiles.isEmpty ? origin : tiles.last.end + spacing;

  /// 二分首个相交条目；保留起点的零高条目，使局部更新仍能重新测量并展开。
  void collect(double start, double end, List<int> result) {
    var low = 0, high = tiles.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      final tile = tiles.elementAt(middle);
      if (tile.end < start || tile.end == start && tile.start < start) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    for (var i = low; i < tiles.length; i++) {
      final tile = tiles.elementAt(i);
      if (tile.start >= end) break;
      result.add(tile.index);
    }
  }
}

// 只为当前连续片段建立几何：向下接最短列，向上接最高列头，未知前缀不充当已承诺的位置。
class _MasonryLayout(final _MasonrySpec spec) extends VirtualLayout {
  late ExtentIndex _extents;
  late BoxConstraints _box;
  late double _cell;
  final _tiles = ListQueue<_MasonryTile>();
  final _measured = <int>{};
  late List<_Lane> _lanes;
  int _first = 0;
  int get _last => _first + _tiles.length - 1;
  int get _columns => _lanes.length;
  double _viewportStart = 0, _rangeBias = 0;
  bool _packOrigin = false;
  double get _spacing => spec.mainAxisSpacing;

  @override
  bool sync(int count, VirtualConstraints constraints, {bool force = false}) {
    _viewportStart = constraints.scrollOffset;
    return super.sync(count, constraints, force: force);
  }

  @override
  void rebuild(int count, VirtualConstraints constraints) {
    final width = constraints.crossAxisExtent;
    final columns = spec.tracks.resolve(width);
    _cell = spec.tracks.extentOf(width, columns);
    _box = constraints.asBoxConstraints(crossAxisExtent: _cell);
    _extents = ExtentIndex(count);
    _measured.clear();
    _lanes = .generate(columns, (i) => .new(i, 0, _spacing));
    _reset(0);
  }

  @override
  BoxConstraints childConstraints(VirtualConstraints constraints) => _box;

  @override
  double get total {
    if (count == 0) return 0;
    final knownEnd = _lanes.fold(0.0, (end, lane) => math.max(end, lane.tail - _spacing));
    if (_last == count - 1) return knownEnd;
    final gaps = math.max(0.0, (count - _columns) / _columns);
    return math.max(knownEnd, _extents.total / _columns + gaps * _spacing + _rangeBias);
  }

  double _estimate(int index) => (_extents.prefix(index) + index * _spacing) / _columns;

  void _reset(int first) {
    _tiles.clear();
    _first = first;
    _packOrigin = false;
    if (first == 0) _rangeBias = 0;
    final origin = math.max(0.0, _estimate(first) + _rangeBias);
    for (final lane in _lanes) {
      lane.tiles.clear();
      lane.visibleFirst = null;
      lane.origin = origin;
    }
  }

  void _extend({bool before = false}) {
    var lane = _lanes.first;
    for (var i = 1; i < _columns; i++) {
      final other = _lanes[i];
      if (before ? other.head > lane.head : other.tail < lane.tail) lane = other;
    }
    final index = before ? --_first : _last + 1;
    final extent = _extents.extentAt(index);
    final edge = before ? lane.head - _spacing : lane.tail;
    final tile = _MasonryTile(index, lane, before ? edge - extent : edge, before ? edge : edge + extent, before);
    if (before) {
      lane.tiles.addFirst(tile);
      _tiles.addFirst(tile);
      if (index == 0) _packOrigin = true;
    } else {
      lane.tiles.addLast(tile);
      _tiles.addLast(tile);
    }
  }

  // 估值只负责找候选；未测尾部随真实列尾重新分列，不能提前固定最短列选择。
  void _repackTail() {
    final last = _last;
    while (_tiles.isNotEmpty && !_measured.contains(_last)) {
      final tile = _tiles.removeLast();
      tile.lane.tiles.removeLast();
      if (tile.lane.tiles.isEmpty) tile.lane.origin = tile.start;
    }
    while (_last < last) {
      _extend();
    }
  }

  // 片段均值与全局前缀估值的差只影响未访问区间，不反向推移已经显示的片段。
  void _syncRange() {
    if (_tiles.isEmpty) return;
    _rangeBias = _lanes.fold(0.0, (sum, lane) => sum + lane.tail) / _columns - _estimate(_last + 1);
  }

  _MasonryTile _tile(int index) {
    if (_tiles.isEmpty) _reset(index);
    while (index < _first) {
      _extend(before: true);
    }
    while (index > _last) {
      _extend();
    }
    return _tiles.elementAt(index - _first);
  }

  @override
  double startOf(int index) => index >= count ? total : _tile(index).start;

  @override
  double crossOf(int index, Size childSize, VirtualConstraints constraints) =>
      spec.tracks.offsetOf(_tile(index).lane.number, _cell, constraints);

  @override
  List<int> indicesIn(double start, double end) {
    if (count == 0 || end <= start) return const [];
    if (_tiles.isEmpty ||
        _lanes.every((lane) => end <= lane.head) ||
        _lanes.every((lane) => start >= lane.tail) ||
        (_viewportStart <= precisionErrorTolerance && _first > 0)) {
      final weighted = math.max(0.0, (start - _rangeBias) * _columns);
      final index = _extents.indexAt(weighted, spacing: _spacing);
      _reset(start <= precisionErrorTolerance ? 0 : index - index % _columns);
    }
    while (_first > 0 && _lanes.any((lane) => lane.head > start)) {
      _extend(before: true);
    }
    while (_last < count - 1 && _lanes.any((lane) => lane.tail < end)) {
      _extend();
    }
    _syncRange();
    final result = <int>[];
    for (final lane in _lanes) {
      lane.collect(start, end, result);
    }
    return result..sort();
  }

  @override
  bool measure(int index, double extent) {
    final changed = _extents.measure(index, extent);
    final fresh = _measured.add(index);
    if (index < _first || index > _last) return changed;
    final tile = _tiles.elementAt(index - _first);
    final delta = extent - (tile.end - tile.start);
    if (delta != 0) {
      final lane = tile.lane;
      final first = lane.visibleFirst;
      // 首测列头固定原有后继的接缝；已测内容变高时正常推移后继，保留动态图片展开语义。
      final before = fresh && (first == null ? tile.prepended : index < first);
      if (before) {
        tile.start -= delta;
      } else {
        tile.end += delta;
      }
      for (var i = before ? 0 : lane.tiles.length - 1; ; i += before ? 1 : -1) {
        final neighbor = lane.tiles.elementAt(i);
        if (neighbor == tile) break;
        neighbor.shift(before ? -delta : delta);
      }
    }
    if (_packOrigin &&
        (_viewportStart <= precisionErrorTolerance ||
            _lanes.any((lane) => lane.head > _viewportStart + precisionErrorTolerance))) {
      // 缓存提前触顶不能重排列；真实视口到列头时只重建顶部窗口，离屏后缀仍保留尺寸缓存。
      _reset(0);
      while (_last < index) {
        _extend();
      }
    } else if (changed || delta != 0) {
      _repackTail();
    } else {
      return false;
    }
    _syncRange();
    return true;
  }

  @override
  void beginRetain() {
    for (final lane in _lanes) {
      lane.visibleFirst = null;
    }
  }

  @override
  void retain(int index) => _tile(index).lane.visibleFirst ??= index;
}
