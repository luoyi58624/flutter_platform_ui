import 'package:flutter/foundation.dart';

import '../../../../../flutter_widgets.dart';
import 'internal/items.dart';
import 'internal/rows.dart';

/// 自然尺寸列表，支持全量常驻、按需构建、复用以及按需分隔符。
class VirtualList extends VirtualItems {
  /// 一次挂载全部子项，滚动时只绘制可见项。
  const VirtualList({
    super.key,
    super.padding,
    required super.children,
    this.itemExtent,
    this.spacing = 0,
    this.center = false,
    this.stretch = false,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  });

  /// 按需构建。离开缓存区时销毁未请求保活的子树。
  /// `scrollCacheExtent` 独立控制本段前后预取，默认各 250px，也可按实际视口长度指定倍数。
  const VirtualList.builder({
    super.key,
    super.padding,
    required int super.itemCount,
    super.scrollCacheExtent,
    required IndexedWidgetBuilder super.itemBuilder,
    super.findChildIndexCallback,
    super.addAutomaticKeepAlives = true,
    this.itemExtent,
    this.spacing = 0,
    this.center = false,
    this.stretch = true,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  });

  /// 按类型复用子树。订阅构建器收到的活索引，换绑时只更新依赖索引的内容。
  /// `scrollCacheExtent` 独立控制本段前后预取，默认各 250px，也可按实际视口长度指定倍数。
  const VirtualList.recycler({
    super.key,
    super.padding,
    required int super.itemCount,
    super.scrollCacheExtent,
    required Widget Function(BuildContext, ValueListenable<int>) itemBuilder,
    super.itemType,
    super.maxRecycledItems = 32,
    this.itemExtent,
    this.spacing = 0,
    this.center = false,
    this.stretch = true,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  }) : super(recycler: itemBuilder);

  /// 在相邻条目之间插入分隔符，不添加尾部分隔符。
  /// `scrollCacheExtent` 独立控制本段前后预取，默认各 250px，也可按实际视口长度指定倍数。
  const VirtualList.separated({
    super.key,
    super.padding,
    required int super.itemCount,
    super.scrollCacheExtent,
    required IndexedWidgetBuilder super.itemBuilder,
    required IndexedWidgetBuilder separatorBuilder,
    ChildIndexGetter? findItemIndexCallback,
    super.addAutomaticKeepAlives = true,
    super.addRepaintBoundaries,
    super.addSemanticIndexes,
  }) : spacing = 0,
       center = false,
       stretch = true,
       itemExtent = null,
       super(separatorBuilder: separatorBuilder, findChildIndexCallback: findItemIndexCallback);

  /// 相邻条目的主轴间距，分隔符构造为零。
  final double spacing;

  /// 固定主轴尺寸。提供后可按序号直接定位，省去尺寸索引和首项预估。
  final double? itemExtent;

  /// 是否沿交叉轴居中；子项只受交叉轴最大尺寸约束，可以比内容区更窄。
  final bool center;

  /// 是否撑满交叉轴；开启后交叉轴没有余量，[center] 不再产生效果。
  final bool stretch;

  /// 包内自带行宽索引的列表可复用其行尺寸，避免把共享宽度重新记成每行的自然宽度。
  @internal
  bool get sharedCrossExtent => false;

  /// 传递主轴尺寸、间隔和对齐给虚拟布局器。业务层直接设置构造参数。
  @internal
  @override
  RowSpec get spec => .new(
    spacing: spacing,
    extent: itemExtent,
    stretch: stretch,
    center: center,
    sharedCrossExtent: sharedCrossExtent,
  );
}
