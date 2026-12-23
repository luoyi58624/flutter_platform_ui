import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import '../../../official_widgets.dart';

import '../internal/sliver/builder.dart';
import '../internal/sliver/eager.dart';
import '../internal/sliver/extent_index.dart';
import '../internal/sliver/layout.dart';
import '../internal/sliver/recycler.dart';

/// 自然尺寸网格：默认每行以最高条目确定行高，指定 [mainAxisExtent] 或 [aspectRatio] 后改为固定格尺寸。
///
/// 列数四选一：[crossAxisCount] 固定数量，[itemWidth]、[minCrossAxisExtent]、
/// [maxCrossAxisExtent] 按可用宽度自适应。
abstract class ElSliverGrid extends Widget {
  /// 全量挂载并测量，仅绘制可见条目。
  const factory ElSliverGrid({
    Key? key,
    required List<Widget> children,
    int? crossAxisCount,
    double? itemWidth,
    double? minCrossAxisExtent,
    double? maxCrossAxisExtent,
    double? mainAxisExtent,
    double? aspectRatio,
    double? spacing,
    double? mainAxisSpacing,
    double? crossAxisSpacing,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _EagerGrid;

  /// 按缓存窗口构建和销毁子项，保留实测尺寸索引。
  factory ElSliverGrid.builder({
    Key? key,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    int? crossAxisCount,
    double? itemWidth,
    double? minCrossAxisExtent,
    double? maxCrossAxisExtent,
    double? mainAxisExtent,
    double? aspectRatio,
    double? spacing,
    double? mainAxisSpacing,
    double? crossAxisSpacing,
    ChildIndexGetter? findChildIndexCallback,
    bool addAutomaticKeepAlives,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _BuilderGrid;

  /// 按类型复用子树，使用活索引更新内容。
  const factory ElSliverGrid.recycler({
    Key? key,
    required int itemCount,
    required Widget Function(BuildContext, ValueListenable<int>) itemBuilder,
    int? crossAxisCount,
    double? itemWidth,
    double? minCrossAxisExtent,
    double? maxCrossAxisExtent,
    double? mainAxisExtent,
    double? aspectRatio,
    double? spacing,
    double? mainAxisSpacing,
    double? crossAxisSpacing,
    Object? Function(int)? itemType,
    int maxRecycledItems,
    bool addRepaintBoundaries,
    bool addSemanticIndexes,
  }) = _RecyclerGrid;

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
  /// 横向滚动时先按 [aspectRatio] 换算成格高，再按可用高度取行数。
  double? get itemWidth;

  /// 自适应列数时单格交叉轴尺寸的下限：在不小于它的前提下排尽量多的列。
  double? get minCrossAxisExtent;

  /// 自适应列数时单格交叉轴尺寸的上限：在不超过它的前提下排尽量少的列。
  double? get maxCrossAxisExtent;

  /// 固定主轴格尺寸：纵向为格高，横向为格宽；指定后条目不再按内容测量。
  double? get mainAxisExtent;

  /// 格子的物理宽高比，仅未指定 [mainAxisExtent] 时用于推导主轴尺寸；两者都省略时按内容自然测量。
  double? get aspectRatio;

  /// 主轴上相邻行的间距，未指定时取构造参数 spacing，再缺省为零。
  double get mainAxisSpacing;

  /// 相邻列的间距，未指定时取构造参数 spacing，再缺省为零。
  double get crossAxisSpacing;
}

// 三种生命周期共用的参数到规格的转换；参数校验集中在规格的构造断言里。
mixin _GridConfig {
  int? get crossAxisCount;
  double? get itemWidth;
  double? get minCrossAxisExtent;
  double? get maxCrossAxisExtent;
  double? get mainAxisExtent;
  double? get aspectRatio;
  double get mainAxisSpacing;
  double get crossAxisSpacing;

  SliverLayoutSpec get spec => _GridSpec(
    SliverTracks(
      count: crossAxisCount,
      itemExtent: itemWidth,
      minExtent: minCrossAxisExtent,
      maxExtent: maxCrossAxisExtent,
      spacing: crossAxisSpacing,
    ),
    mainAxisSpacing,
    mainAxisExtent,
    aspectRatio,
  );
}

class _EagerGrid extends EagerSliver with _GridConfig implements ElSliverGrid {
  const _EagerGrid({
    super.key,
    required super.children,
    this.crossAxisCount,
    this.itemWidth,
    this.minCrossAxisExtent,
    this.maxCrossAxisExtent,
    this.mainAxisExtent,
    this.aspectRatio,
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
  final double? mainAxisExtent;
  @override
  final double? aspectRatio;
  @override
  final double mainAxisSpacing;
  @override
  final double crossAxisSpacing;
}

class _BuilderGrid extends BuilderSliver with _GridConfig implements ElSliverGrid {
  _BuilderGrid({
    super.key,
    required this.itemCount,
    required IndexedWidgetBuilder itemBuilder,
    this.crossAxisCount,
    this.itemWidth,
    this.minCrossAxisExtent,
    this.maxCrossAxisExtent,
    this.mainAxisExtent,
    this.aspectRatio,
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
  final double? mainAxisExtent;
  @override
  final double? aspectRatio;
  @override
  final double mainAxisSpacing;
  @override
  final double crossAxisSpacing;
}

class _RecyclerGrid extends RecyclerSliver with _GridConfig implements ElSliverGrid {
  const _RecyclerGrid({
    super.key,
    required super.itemCount,
    required super.itemBuilder,
    this.crossAxisCount,
    this.itemWidth,
    this.minCrossAxisExtent,
    this.maxCrossAxisExtent,
    this.mainAxisExtent,
    this.aspectRatio,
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
  final double? mainAxisExtent;
  @override
  final double? aspectRatio;
  @override
  final double mainAxisSpacing;
  @override
  final double crossAxisSpacing;
}

class _GridSpec extends SliverLayoutSpec {
  const _GridSpec(this.tracks, this.mainAxisSpacing, this.mainAxisExtent, this.aspectRatio)
    : assert(mainAxisSpacing >= 0 && mainAxisSpacing < double.infinity),
      assert(mainAxisExtent == null || mainAxisExtent >= 0 && mainAxisExtent < double.infinity),
      assert(aspectRatio == null || aspectRatio > 0 && aspectRatio < double.infinity);

  final SliverTracks tracks;
  final double mainAxisSpacing;
  final double? mainAxisExtent;
  final double? aspectRatio;

  @override
  SliverLayout createLayout() =>
      mainAxisExtent == null && aspectRatio == null ? _NaturalGridLayout(this) : _FixedGridLayout(this);

  @override
  bool operator ==(Object other) =>
      other is _GridSpec &&
      tracks == other.tracks &&
      mainAxisSpacing == other.mainAxisSpacing &&
      mainAxisExtent == other.mainAxisExtent &&
      aspectRatio == other.aspectRatio;

  @override
  int get hashCode => Object.hash(tracks, mainAxisSpacing, mainAxisExtent, aspectRatio);
}

abstract class _GridLayout extends SliverLayout {
  _GridLayout(this.spec);

  final _GridSpec spec;
  int _columns = 1;
  double _cell = 0;

  @override
  bool get orderedPositions => true;

  int get rowCount => (count + _columns - 1) ~/ _columns;

  double rowStart(int row);

  void _resolveTracks(SliverConstraints constraints) {
    // itemWidth 是物理宽度：横向滚动时交叉轴是高度，按宽高比换算后再取行数。
    final target = switch (spec.tracks.itemExtent) {
      final width? when constraints.axis == Axis.horizontal => width / (spec.aspectRatio ?? 1),
      final width => width,
    };
    _columns = spec.tracks.resolve(constraints.crossAxisExtent, itemExtent: target);
    _cell = spec.tracks.extentOf(constraints.crossAxisExtent, _columns);
  }

  @override
  double startOf(int index) => index >= count ? total : rowStart(index ~/ _columns);

  @override
  double crossOf(int index, Size childSize, SliverConstraints constraints) =>
      spec.tracks.offsetOf(index % _columns, _cell, constraints);

  @override
  (int, int) unitOf(int index) {
    final first = index - index % _columns;
    return (first, math.min(count, first + _columns));
  }

  List<int> _rows(int first, int last) {
    final start = first * _columns;
    final end = math.min(count, (last + 1) * _columns);
    return List<int>.generate(math.max(0, end - start), (offset) => start + offset, growable: false);
  }
}

// 每行以最高条目定行高：条目按列宽紧约束自然测量，行高进入尺寸索引。
class _NaturalGridLayout extends _GridLayout {
  _NaturalGridLayout(super.spec);

  late ExtentIndex _rowExtents;
  // 每个条目最近一次实测，负值表示未测。
  late Float64List _sizes;

  @override
  void rebuild(int count, List<Object?> types, SliverConstraints constraints) {
    _resolveTracks(constraints);
    _sizes = Float64List(count)..fillRange(0, count, -1);
    final rows = rowCount;
    if (types.isEmpty) {
      _rowExtents = ExtentIndex(List<int>.filled(rows, 0));
      return;
    }
    // 行的估值按所含条目类型的组合分组；整数键与次序无关，碰撞只影响估值。
    final items = extentGroups(count, types);
    final groups = <int, int>{};
    _rowExtents = ExtentIndex(
      List<int>.generate(rows, (row) {
        var sum = 0;
        var squares = 0;
        final end = math.min(count, (row + 1) * _columns);
        for (var index = row * _columns; index < end; index++) {
          final group = items[index] + 1;
          sum += group;
          squares += group * group;
        }
        return groups.putIfAbsent(sum * 1000003 + squares, () => groups.length);
      }, growable: false),
    );
  }

  @override
  BoxConstraints childConstraints(SliverConstraints constraints) =>
      constraints.asBoxConstraints(crossAxisExtent: _cell);

  @override
  double get total => rowCount == 0 ? 0 : _rowExtents.total + (rowCount - 1) * spec.mainAxisSpacing;

  @override
  double rowStart(int row) => _rowExtents.prefix(row) + row * spec.mainAxisSpacing;

  @override
  List<int> indicesIn(double start, double end) {
    if (count == 0) return const [];
    // 同一起点优先保留最早的零高行，使局部通知仍能让该行展开。
    final first = start <= 0 ? 0 : _rowExtents.indexAt(start, spacing: spec.mainAxisSpacing, preferFirst: true);
    final last = _rowExtents.indexAt(end - precisionErrorTolerance, spacing: spec.mainAxisSpacing);
    return _rows(first, math.max(first, last));
  }

  @override
  bool measure(int index, double extent) {
    _sizes[index] = extent;
    final (first, end) = unitOf(index);
    // 行内条目按序测量，到行尾才提交行高，半行状态不会触发锚点修正。
    if (index != end - 1) return false;
    var row = 0.0;
    for (var i = first; i < end; i++) {
      row = math.max(row, _sizes[i]);
    }
    return _rowExtents.measure(first ~/ _columns, row);
  }
}

// 格尺寸由 mainAxisExtent 或 aspectRatio 直接给出：位置是纯算术，不测量、不保存任何逐项数据。
class _FixedGridLayout extends _GridLayout {
  _FixedGridLayout(super.spec);

  double _main = 0;

  double get _stride => _main + spec.mainAxisSpacing;

  @override
  bool get usesEstimates => false;

  @override
  void rebuild(int count, List<Object?> types, SliverConstraints constraints) {
    _resolveTracks(constraints);
    _main =
        spec.mainAxisExtent ??
        (constraints.axis == Axis.vertical ? _cell / spec.aspectRatio! : _cell * spec.aspectRatio!);
  }

  @override
  BoxConstraints childConstraints(SliverConstraints constraints) =>
      BoxConstraints.tight(constraints.axis == Axis.vertical ? Size(_cell, _main) : Size(_main, _cell));

  @override
  double get total => rowCount == 0 ? 0 : rowCount * _main + (rowCount - 1) * spec.mainAxisSpacing;

  @override
  double rowStart(int row) => row * _stride;

  @override
  List<int> indicesIn(double start, double end) {
    if (count == 0) return const [];
    final last = rowCount - 1;
    if (_stride <= 0) return _rows(0, last);
    final first = (start / _stride).floor().clamp(0, last);
    return _rows(first, ((end - precisionErrorTolerance) / _stride).floor().clamp(first, last));
  }

  @override
  bool measure(int index, double extent) => false;
}
