import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import '../../../official_widgets.dart';

import '../internal/sliver/builder.dart';
import '../internal/sliver/eager.dart';
import '../internal/sliver/extent_index.dart';
import '../internal/sliver/layout.dart';
import '../internal/sliver/recycler.dart';

/// 沿最短列排列自然尺寸条目的瀑布流。
///
/// 列数四选一：[crossAxisCount] 固定数量，[itemWidth]、[minCrossAxisExtent]、
/// [maxCrossAxisExtent] 按可用宽度自适应。
abstract class ElSliverMasonry extends Widget {
  /// 全量挂载并测量，仅绘制可见条目。
  const factory ElSliverMasonry({
    Key? key,
    required List<Widget> children,
    int? crossAxisCount,
    double? itemWidth,
    double? minCrossAxisExtent,
    double? maxCrossAxisExtent,
    double? spacing,
    double? mainAxisSpacing,
    double? crossAxisSpacing,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _EagerMasonry;

  /// 按缓存窗口构建和销毁子项，保留实测尺寸索引。
  factory ElSliverMasonry.builder({
    Key? key,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    int? crossAxisCount,
    double? itemWidth,
    double? minCrossAxisExtent,
    double? maxCrossAxisExtent,
    double? spacing,
    double? mainAxisSpacing,
    double? crossAxisSpacing,
    ChildIndexGetter? findChildIndexCallback,
    bool addAutomaticKeepAlives,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _BuilderMasonry;

  /// 按类型复用子树，使用活索引更新内容。
  const factory ElSliverMasonry.recycler({
    Key? key,
    required int itemCount,
    required Widget Function(BuildContext, ValueListenable<int>) itemBuilder,
    int? crossAxisCount,
    double? itemWidth,
    double? minCrossAxisExtent,
    double? maxCrossAxisExtent,
    double? spacing,
    double? mainAxisSpacing,
    double? crossAxisSpacing,
    Object? Function(int)? itemType,
    int maxRecycledItems,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _RecyclerMasonry;

  /// 是否为每个条目隔离重绘，默认 true。
  bool get addRepaintBoundaries;

  /// 是否为条目提供业务语义索引，默认 true。
  bool get addSemanticIndexes;

  /// 当前条目数量。
  int get itemCount;

  /// 固定的交叉轴格数：纵向为列数，横向为行数。
  int? get crossAxisCount;

  /// 预估格宽：按可用宽度向下取列数，再扣除间距均分剩余空间，容器变窄时至少保留一列。
  ///
  /// 例如可用宽度 400、itemWidth 为 150 时排 2 列，无间距时每格宽 200。
  /// 横向滚动时作为预估格高按可用高度取行数。
  double? get itemWidth;

  /// 自适应列数时单格交叉轴尺寸的下限：在不小于它的前提下排尽量多的列。
  double? get minCrossAxisExtent;

  /// 自适应列数时单格交叉轴尺寸的上限：在不超过它的前提下排尽量少的列。
  double? get maxCrossAxisExtent;

  /// 主轴上相邻条目的间距，未指定时取构造参数 spacing，再缺省为零。
  double get mainAxisSpacing;

  /// 相邻列的间距，未指定时取构造参数 spacing，再缺省为零。
  double get crossAxisSpacing;
}

// 三种生命周期共用的参数到规格的转换；参数校验集中在规格的构造断言里。
mixin _MasonryConfig {
  int? get crossAxisCount;
  double? get itemWidth;
  double? get minCrossAxisExtent;
  double? get maxCrossAxisExtent;
  double get mainAxisSpacing;
  double get crossAxisSpacing;

  SliverLayoutSpec get spec => _MasonrySpec(
    SliverTracks(
      count: crossAxisCount,
      itemExtent: itemWidth,
      minExtent: minCrossAxisExtent,
      maxExtent: maxCrossAxisExtent,
      spacing: crossAxisSpacing,
    ),
    mainAxisSpacing,
  );
}

class _EagerMasonry extends EagerSliver with _MasonryConfig implements ElSliverMasonry {
  const _EagerMasonry({
    super.key,
    required super.children,
    this.crossAxisCount,
    this.itemWidth,
    this.minCrossAxisExtent,
    this.maxCrossAxisExtent,
    double? spacing,
    double? mainAxisSpacing,
    double? crossAxisSpacing,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  }) : mainAxisSpacing = mainAxisSpacing ?? spacing ?? 0,
       crossAxisSpacing = crossAxisSpacing ?? spacing ?? 0;

  @override
  final int? crossAxisCount;
  @override
  final double? itemWidth;
  @override
  final double? minCrossAxisExtent;
  @override
  final double? maxCrossAxisExtent;
  @override
  final double mainAxisSpacing;
  @override
  final double crossAxisSpacing;
}

class _BuilderMasonry extends BuilderSliver with _MasonryConfig implements ElSliverMasonry {
  _BuilderMasonry({
    super.key,
    required this.itemCount,
    required IndexedWidgetBuilder itemBuilder,
    this.crossAxisCount,
    this.itemWidth,
    this.minCrossAxisExtent,
    this.maxCrossAxisExtent,
    double? spacing,
    double? mainAxisSpacing,
    double? crossAxisSpacing,
    ChildIndexGetter? findChildIndexCallback,
    bool addAutomaticKeepAlives = true,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
  }) : assert(itemCount >= 0),
       mainAxisSpacing = mainAxisSpacing ?? spacing ?? 0,
       crossAxisSpacing = crossAxisSpacing ?? spacing ?? 0,
       super(
         childCount: itemCount,
         delegate: SliverChildBuilderDelegate(
           itemBuilder,
           childCount: itemCount,
           findChildIndexCallback: findChildIndexCallback,
           addAutomaticKeepAlives: addAutomaticKeepAlives,
           addRepaintBoundaries: addRepaintBoundaries,
           addSemanticIndexes: addSemanticIndexes,
         ),
       );

  @override
  final int itemCount;
  @override
  final bool addRepaintBoundaries;
  @override
  final bool addSemanticIndexes;
  @override
  final int? crossAxisCount;
  @override
  final double? itemWidth;
  @override
  final double? minCrossAxisExtent;
  @override
  final double? maxCrossAxisExtent;
  @override
  final double mainAxisSpacing;
  @override
  final double crossAxisSpacing;
}

class _RecyclerMasonry extends RecyclerSliver with _MasonryConfig implements ElSliverMasonry {
  const _RecyclerMasonry({
    super.key,
    required super.itemCount,
    required super.itemBuilder,
    this.crossAxisCount,
    this.itemWidth,
    this.minCrossAxisExtent,
    this.maxCrossAxisExtent,
    double? spacing,
    double? mainAxisSpacing,
    double? crossAxisSpacing,
    super.itemType,
    super.maxRecycledItems,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  }) : mainAxisSpacing = mainAxisSpacing ?? spacing ?? 0,
       crossAxisSpacing = crossAxisSpacing ?? spacing ?? 0;

  @override
  final int? crossAxisCount;
  @override
  final double? itemWidth;
  @override
  final double? minCrossAxisExtent;
  @override
  final double? maxCrossAxisExtent;
  @override
  final double mainAxisSpacing;
  @override
  final double crossAxisSpacing;
}

class _MasonrySpec extends SliverLayoutSpec {
  const _MasonrySpec(this.tracks, this.mainAxisSpacing)
    : assert(mainAxisSpacing >= 0 && mainAxisSpacing < double.infinity);

  final SliverTracks tracks;
  final double mainAxisSpacing;

  @override
  SliverLayout createLayout() => _MasonryLayout(this);

  @override
  bool operator ==(Object other) =>
      other is _MasonrySpec && tracks == other.tracks && mainAxisSpacing == other.mainAxisSpacing;

  @override
  int get hashCode => Object.hash(tracks, mainAxisSpacing);
}

class _MasonryTile {
  _MasonryTile(this.index, this.lane, this.start, this.end, {this.prepended = false});

  final int index;
  final int lane;
  final bool prepended;
  double start;
  double end;

  void shift(double delta) {
    start += delta;
    end += delta;
  }
}

// 只为当前连续片段建立几何：向下接最短列，向上接最高列头，未知前缀不充当已承诺的位置。
class _MasonryLayout extends SliverLayout {
  _MasonryLayout(this.spec);

  final _MasonrySpec spec;
  late ExtentIndex _extents;
  int _columns = 1;
  double _cell = 0;
  final _tiles = <int, _MasonryTile>{};
  final _measured = <int>{};
  List<ListQueue<int>> _lanes = const [];
  List<double> _heads = const [];
  List<double> _tails = const [];
  List<int?> _visibleFirst = const [];
  var _first = 0;
  var _last = -1;
  double _viewportStart = 0;
  double _rangeBias = 0;
  bool _packOrigin = false;

  double get _spacing => spec.mainAxisSpacing;

  @override
  bool sync(int count, List<Object?>? types, SliverConstraints constraints, {bool force = false}) {
    _viewportStart = constraints.scrollOffset;
    return super.sync(count, types, constraints, force: force);
  }

  @override
  void rebuild(int count, List<Object?> types, SliverConstraints constraints) {
    _columns = spec.tracks.resolve(constraints.crossAxisExtent);
    _cell = spec.tracks.extentOf(constraints.crossAxisExtent, _columns);
    _extents = ExtentIndex(extentGroups(count, types));
    _measured.clear();
    _rangeBias = 0;
    _reset(0, 0);
  }

  @override
  BoxConstraints childConstraints(SliverConstraints constraints) =>
      constraints.asBoxConstraints(crossAxisExtent: _cell);

  @override
  double get total {
    if (count == 0) return 0;
    final knownEnd = _tiles.isEmpty ? 0.0 : math.max(0.0, _tails.reduce(math.max) - _spacing);
    if (_last == count - 1) return knownEnd;
    final gaps = math.max(0.0, (count - _columns) / _columns);
    return math.max(knownEnd, _extents.total / _columns + gaps * _spacing + _rangeBias);
  }

  void _reset(int first, double origin) {
    _tiles.clear();
    _first = first;
    _last = first - 1;
    _packOrigin = false;
    _lanes = List.generate(_columns, (_) => ListQueue<int>());
    _heads = List.filled(_columns, origin);
    _tails = List.filled(_columns, origin);
    _visibleFirst = List.filled(_columns, null);
  }

  int _edgeLane(List<double> lines, {bool greatest = false}) {
    var lane = 0;
    for (var next = 1; next < _columns; next++) {
      if (greatest ? lines[next] > lines[lane] : lines[next] < lines[lane]) lane = next;
    }
    return lane;
  }

  void _append() {
    final index = ++_last;
    final lane = _edgeLane(_tails);
    final start = _tails[lane];
    final end = start + _extents.extentAt(index);
    _tiles[index] = _MasonryTile(index, lane, start, end);
    if (_lanes[lane].isEmpty) _heads[lane] = start;
    _lanes[lane].addLast(index);
    _tails[lane] = end + _spacing;
  }

  void _prepend() {
    final index = --_first;
    final lane = _edgeLane(_heads, greatest: true);
    final end = _heads[lane] - _spacing;
    final start = end - _extents.extentAt(index);
    _tiles[index] = _MasonryTile(index, lane, start, end, prepended: true);
    _lanes[lane].addFirst(index);
    _heads[lane] = start;
    if (index == 0) _packOrigin = true;
  }

  // 估值只负责找候选；未测尾部随真实列尾重新分列，不能提前固定最短列选择。
  void _repackTail() {
    final last = _last;
    while (_last >= _first && !_measured.contains(_last)) {
      final tile = _tiles.remove(_last)!;
      final lane = _lanes[tile.lane]..removeLast();
      _tails[tile.lane] = lane.isEmpty ? tile.start : _tiles[lane.last]!.end + _spacing;
      if (lane.isEmpty) _heads[tile.lane] = tile.start;
      _last--;
    }
    while (_last < last) {
      _append();
    }
  }

  // 片段均值与全局前缀估值的差只影响未访问区间，不反向推移已经显示的片段。
  void _syncRange() {
    if (_tiles.isEmpty) return;
    final tailMean = _tails.fold(0.0, (sum, value) => sum + value) / _columns;
    _rangeBias = tailMean - (_extents.prefix(_last + 1) + (_last + 1) * _spacing) / _columns;
  }

  void _seed(double pixels) {
    final weighted = math.max(0.0, (pixels - _rangeBias) * _columns);
    var index = _extents.indexAt(weighted, spacing: _spacing);
    index -= index % _columns;
    if (pixels <= precisionErrorTolerance || index == 0) {
      _rangeBias = 0;
      _reset(0, 0);
    } else {
      final origin = (_extents.prefix(index) + index * _spacing) / _columns + _rangeBias;
      _reset(index, math.max(0.0, origin));
    }
  }

  void _ensure(int index) {
    if (_tiles.isEmpty) {
      final origin = (_extents.prefix(index) + index * _spacing) / _columns + _rangeBias;
      _reset(index, math.max(0.0, origin));
      _append();
    }
    while (index < _first) {
      _prepend();
    }
    while (index > _last) {
      _append();
    }
  }

  @override
  double startOf(int index) {
    if (index >= count) return total;
    _ensure(index);
    return _tiles[index]!.start;
  }

  @override
  double crossOf(int index, Size childSize, SliverConstraints constraints) {
    _ensure(index);
    return spec.tracks.offsetOf(_tiles[index]!.lane, _cell, constraints);
  }

  @override
  List<int> indicesIn(double start, double end) {
    if (count == 0 || end <= start) return const [];
    if (_tiles.isEmpty ||
        end <= _heads.reduce(math.min) ||
        start >= _tails.reduce(math.max) ||
        (_viewportStart <= precisionErrorTolerance && _first > 0)) {
      _seed(start);
    }
    while (_first > 0 && _heads.any((line) => line > start)) {
      _prepend();
    }
    while (_last < count - 1 && _tails.any((line) => line < end)) {
      _append();
    }
    _syncRange();
    final result = <int>[];
    for (final lane in _lanes) {
      var low = 0, high = lane.length;
      while (low < high) {
        final middle = (low + high) ~/ 2;
        final item = _tiles[lane.elementAt(middle)]!;
        final itemEnd = item.end;
        // 保留窗口起点的零高条目，使局部更新仍能重新测量并展开。
        if (itemEnd < start || (itemEnd == start && item.start < start)) {
          low = middle + 1;
        } else {
          high = middle;
        }
      }
      for (var offset = low; offset < lane.length; offset++) {
        final index = lane.elementAt(offset);
        if (_tiles[index]!.start >= end) break;
        result.add(index);
      }
    }
    return result..sort();
  }

  @override
  bool measure(int index, double extent) {
    final wasMeasured = _measured.contains(index);
    final changed = _extents.measure(index, extent);
    _measured.add(index);
    final tile = _tiles[index];
    if (tile == null) return changed;
    final delta = extent - (tile.end - tile.start);
    if (delta != 0) {
      final firstVisible = _visibleFirst[tile.lane];
      final beforeVisible = firstVisible == null ? tile.prepended : index < firstVisible;
      if (!wasMeasured && beforeVisible) {
        // 首次补测列头，固定它与原有后继的接缝，不能把另一列已见内容挤走。
        for (final preceding in _lanes[tile.lane]) {
          if (preceding >= index) break;
          _tiles[preceding]!.shift(-delta);
        }
        tile.start -= delta;
      } else {
        // 已测内容实际变高继续正常推移后继，保留动态图片和正文展开的布局语义。
        tile.end += delta;
        final lane = _lanes[tile.lane];
        for (var offset = lane.length - 1; offset >= 0; offset--) {
          final following = lane.elementAt(offset);
          if (following <= index) break;
          _tiles[following]!.shift(delta);
        }
      }
      final lane = _lanes[tile.lane];
      _heads[tile.lane] = _tiles[lane.first]!.start;
      _tails[tile.lane] = _tiles[lane.last]!.end + _spacing;
    }
    var moved = delta != 0;
    if (_packOrigin &&
        (_viewportStart <= precisionErrorTolerance ||
            _heads.any((line) => line > _viewportStart + precisionErrorTolerance))) {
      // 缓存提前触顶不能重排列；真实视口到列头时只重建顶部窗口，离屏后缀仍保留尺寸缓存。
      _rangeBias = 0;
      _reset(0, 0);
      do {
        _append();
      } while (_last < index);
      moved = true;
    } else if (moved || changed) {
      _repackTail();
    }
    _syncRange();
    return moved || changed;
  }

  @override
  void beginRetain() => _visibleFirst.fillRange(0, _visibleFirst.length, null);

  @override
  void retain(int index) {
    _ensure(index);
    final lane = _tiles[index]!.lane;
    _visibleFirst[lane] ??= index;
  }
}
