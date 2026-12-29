import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;

import '../../../../../../flutter_widgets.dart';
import 'child_source.dart';
import 'layout.dart';
import 'render.dart';

part 'builder.dart';
part 'eager.dart';
part 'recycler.dart';
part 'slots.dart';

/// 列表、网格和瀑布流只定义几何。子树的生命周期由构造方式决定，切换时不混用 Element。
abstract class const VirtualItems({
  super.key,
  ScrollCacheExtent scrollCacheExtent = const .pixels(250),
  int? itemCount,
  IndexedWidgetBuilder? itemBuilder,
  IndexedWidgetBuilder? separatorBuilder,
  Widget Function(BuildContext, ValueListenable<int>)? recycler,

  /// 只包围本段并随内容滚动的留白。方向值按阅读方向解析，首尾计入行程，不占业务序号。
  final EdgeInsetsGeometry padding = .zero,

  /// 常驻子项。按需构建时为空列表。
  final List<Widget> children = const [],

  /// 为每个条目建立独立重绘边界。
  final bool addRepaintBoundaries = true,

  /// 向读屏服务提供业务序号，分隔符不占用序号。
  final bool addSemanticIndexes = true,

  /// 允许 builder 中的子树请求离屏保活。
  final bool addAutomaticKeepAlives = false,

  /// 数据重排时由业务 Key 找回新序号。
  final ChildIndexGetter? findChildIndexCallback,

  /// 仅复用相同类型的子树。未提供时所有条目共用一个池。
  final Object? Function(int)? itemType,

  /// 全部类型合计可停放的空闲条目数。设为 0 时仍允许在同帧内复用。
  final int maxRecycledItems = 0,
}) extends StatelessWidget {
  this
    : assert(itemCount == null || itemCount >= 0),
      assert(maxRecycledItems >= 0),
      _cache = scrollCacheExtent,
      _count = itemCount,
      _builder = itemBuilder,
      _separator = separatorBuilder,
      _recycle = recycler;

  final ScrollCacheExtent _cache;
  final int? _count;
  final IndexedWidgetBuilder? _builder, _separator;
  final Widget Function(BuildContext, ValueListenable<int>)? _recycle;

  /// 业务条目总数，不含分隔符。
  int get itemCount => _count ?? children.length;

  @internal
  VirtualLayoutSpec get spec;

  @override
  Widget build(BuildContext context) {
    if (_builder != null) return BuilderItems(this);
    if (_recycle != null) return RecyclerItems(this);
    return EagerItems(this);
  }
}

/// 网格与瀑布流共享轨道约束和间距优先级；具体的主轴尺寸与分列算法由各自布局决定。
abstract class const TiledItems({
  super.key,
  super.padding,
  super.scrollCacheExtent,
  super.children,
  super.itemCount,
  super.itemBuilder,
  super.findChildIndexCallback,
  super.addAutomaticKeepAlives,
  super.recycler,
  super.itemType,
  super.maxRecycledItems,
  super.addRepaintBoundaries,
  super.addSemanticIndexes,
  double? spacing,
  double? mainAxisSpacing,
  double? crossAxisSpacing,

  /// 固定的交叉轴格数：纵向为列数，横向为行数。
  final int? crossAxisCount,

  /// 预估格宽：按可用宽度向下取列数，再扣除间距均分，容器变窄时至少保留一列。
  /// 例如可用宽度 400、itemWidth 为 150 时排 2 列，无间距时每格宽 200。
  /// 横向时用作预估格高；有宽高比的网格先按比例换算成高度。
  final double? itemWidth,

  /// 自适应列数时单格交叉轴尺寸的下限：在不小于它的前提下排尽量多的列。
  final double? minCrossAxisExtent,

  /// 自适应列数时单格交叉轴尺寸的上限：在不超过它的前提下排尽量少的列。
  final double? maxCrossAxisExtent,
}) extends VirtualItems {
  this : mainAxisSpacing = mainAxisSpacing ?? spacing ?? 0, crossAxisSpacing = crossAxisSpacing ?? spacing ?? 0;

  /// 主轴相邻行（瀑布流为同列相邻条目）的间距，未指定时取 spacing，再缺省为零。
  final double mainAxisSpacing;

  /// 相邻列的间距，未指定时取 spacing，再缺省为零。
  final double crossAxisSpacing;
}

extension TileGeometry on TiledItems {
  VirtualTracks get tracks => .new(
    count: crossAxisCount,
    itemExtent: itemWidth,
    minExtent: minCrossAxisExtent,
    maxExtent: maxCrossAxisExtent,
    spacing: crossAxisSpacing,
  );
}

/// 常驻和按需模式在同一层解析段内留白，不额外挂载包装盒。
mixin _ItemWidget on RenderObjectWidget {
  VirtualItems get items;
  ValueListenable<EdgeInsets>? get paddingListenable => null;
  VirtualLayoutSpec get spec => items.spec;

  @override
  RenderVirtualItems createRenderObject(BuildContext context) =>
      .new(context as VirtualSource, spec)
        ..updateInsets(items.padding.resolve(Directionality.maybeOf(context)), paddingListenable);

  @override
  void updateRenderObject(BuildContext context, RenderVirtualItems renderObject) {
    renderObject
      ..updateInsets(items.padding.resolve(Directionality.maybeOf(context)), paddingListenable)
      ..spec = spec;
    if (renderObject.lazy) renderObject.scheduleLayoutCallback();
  }
}

/// 两种懒加载模式共用同一套渲染和位置控制。
abstract class const LazyItems(
  @override final VirtualItems items, {
  super.key,

  /// 编辑器在排版时才知道正文留白，直接交给原来的渲染段监听，不重建行。
  @override final ValueListenable<EdgeInsets>? paddingListenable,
}) extends RenderObjectWidget with _ItemWidget;

/// 一层同时承载重绘隔离和业务序号，不为每个条目再建多层代理盒。
class const ItemBoundary({
  super.key,
  required final bool repaintBoundary,
  final int? index,
  final RecyclerSlot? slot,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  ItemRenderBoundary createRenderObject(BuildContext context) => .new(repaintBoundary, index);

  @override
  void updateRenderObject(BuildContext context, ItemRenderBoundary renderObject) {
    renderObject
      ..index = index
      ..repaintBoundary = repaintBoundary;
  }

  @override
  void didUnmountRenderObject(ItemRenderBoundary renderObject) {
    // 池淘汰时先让业务 State.dispose 解绑，再释放列表持有的活索引。
    slot?.dispose();
  }
}
