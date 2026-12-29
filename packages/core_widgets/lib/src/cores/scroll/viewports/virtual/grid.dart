import 'package:flutter/foundation.dart';

import '../../../../../flutter_widgets.dart';
import 'internal/items.dart';
import 'internal/rows.dart';

/// 自然尺寸网格：默认每行以最高条目确定行高，指定 [mainAxisExtent] 或 [aspectRatio] 后改为固定格尺寸。
///
/// 列数四选一：[crossAxisCount] 固定数量，[itemWidth]、[minCrossAxisExtent]、
/// [maxCrossAxisExtent] 按可用宽度自适应。
class VirtualGrid extends TiledItems {
  /// 一次挂载全部子项，滚动时只绘制可见项。
  const VirtualGrid({
    super.key,
    super.padding,
    required super.children,
    super.crossAxisCount,
    super.itemWidth,
    super.minCrossAxisExtent,
    super.maxCrossAxisExtent,
    this.mainAxisExtent,
    this.aspectRatio,
    super.spacing,
    super.mainAxisSpacing,
    super.crossAxisSpacing,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  });

  /// 按需构建。离开缓存区时销毁未请求保活的子树。
  /// `scrollCacheExtent` 独立控制本段前后预取，默认各 250px，也可按实际视口长度指定倍数。
  const VirtualGrid.builder({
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
    this.mainAxisExtent,
    this.aspectRatio,
    super.spacing,
    super.mainAxisSpacing,
    super.crossAxisSpacing,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  });

  /// 按类型复用子树。订阅构建器收到的活索引，换绑时只更新依赖索引的内容。
  /// `scrollCacheExtent` 独立控制本段前后预取，默认各 250px，也可按实际视口长度指定倍数。
  const VirtualGrid.recycler({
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
    this.mainAxisExtent,
    this.aspectRatio,
    super.spacing,
    super.mainAxisSpacing,
    super.crossAxisSpacing,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  }) : super(recycler: itemBuilder);

  /// 固定主轴格尺寸：纵向为格高，横向为格宽；指定后条目不再按内容测量。
  final double? mainAxisExtent;

  /// 格子的物理宽高比，仅未指定 [mainAxisExtent] 时用于推导主轴尺寸；两者都省略时按内容自然测量。
  final double? aspectRatio;

  /// 传递行列尺寸、比例和间距给虚拟布局器。业务层直接设置构造参数。
  @internal
  @override
  RowSpec get spec => .new(tracks: tracks, spacing: mainAxisSpacing, extent: mainAxisExtent, aspectRatio: aspectRatio);
}
