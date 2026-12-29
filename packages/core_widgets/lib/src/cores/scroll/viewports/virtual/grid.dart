import 'package:flutter/foundation.dart';

import 'internal/items.dart';
import 'internal/rows.dart';

/// 自然尺寸网格：默认每行以最高条目确定行高，指定 [mainAxisExtent] 或 [aspectRatio] 后改为固定格尺寸。
///
/// 列数四选一：[crossAxisCount] 固定数量，[itemWidth]、[minCrossAxisExtent]、
/// [maxCrossAxisExtent] 按可用宽度自适应。
class VirtualGrid extends VirtualItems {
  /// 一次挂载全部子项，滚动时只绘制可见项。
  const VirtualGrid({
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

  /// 按需构建。离开缓存区时销毁未请求保活的子树。
  const VirtualGrid.builder({
    super.key,
    required super.itemCount,
    required super.itemBuilder,
    super.findChildIndexCallback,
    super.addAutomaticKeepAlives,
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
       crossAxisSpacing = crossAxisSpacing ?? spacing ?? 0,
       super.builder();

  /// 按类型复用子树。订阅构建器收到的活索引，换绑时只更新依赖索引的内容。
  const VirtualGrid.recycler({
    super.key,
    required super.itemCount,
    required super.itemBuilder,
    super.itemType,
    super.maxRecycledItems,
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
       crossAxisSpacing = crossAxisSpacing ?? spacing ?? 0,
       super.recycler();

  /// 固定的交叉轴格数：纵向为列数，横向为行数。
  final int? crossAxisCount;

  /// 预估格宽：按可用宽度向下取列数，再扣除间距均分剩余空间，容器变窄时至少保留一列。
  ///
  /// 例如可用宽度 400、itemWidth 为 150 时排 2 列，无间距时每格宽 200。
  /// 横向滚动时先按 [aspectRatio] 换算成格高，再按可用高度取行数。
  final double? itemWidth;

  /// 自适应列数时单格交叉轴尺寸的下限：在不小于它的前提下排尽量多的列。
  final double? minCrossAxisExtent;

  /// 自适应列数时单格交叉轴尺寸的上限：在不超过它的前提下排尽量少的列。
  final double? maxCrossAxisExtent;

  /// 固定主轴格尺寸：纵向为格高，横向为格宽；指定后条目不再按内容测量。
  final double? mainAxisExtent;

  /// 格子的物理宽高比，仅未指定 [mainAxisExtent] 时用于推导主轴尺寸；两者都省略时按内容自然测量。
  final double? aspectRatio;

  /// 主轴上相邻行的间距，未指定时取构造参数 spacing，再缺省为零。
  final double mainAxisSpacing;

  /// 相邻列的间距，未指定时取构造参数 spacing，再缺省为零。
  final double crossAxisSpacing;

  /// 传递行列尺寸、比例和间距给虚拟布局器。业务层直接设置构造参数。
  @internal
  @override
  RowSpec get spec => .new(
    tracks: .new(
      count: crossAxisCount,
      itemExtent: itemWidth,
      minExtent: minCrossAxisExtent,
      maxExtent: maxCrossAxisExtent,
      spacing: crossAxisSpacing,
    ),
    spacing: mainAxisSpacing,
    extent: mainAxisExtent,
    aspectRatio: aspectRatio,
  );
}
