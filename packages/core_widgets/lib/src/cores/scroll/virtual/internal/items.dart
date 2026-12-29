import 'package:flutter/foundation.dart';

import '../../../../../flutter_widgets.dart';
import 'child_source.dart';
import 'layout.dart';
import 'render.dart';
import 'slots.dart';

part 'builder.dart';
part 'eager.dart';
part 'recycler.dart';

/// 列表、网格和瀑布流只定义几何。子树的生命周期由构造方式决定，切换时不混用 Element。
abstract class VirtualItems extends StatelessWidget {
  const VirtualItems({
    super.key,
    required this.children,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
  }) : _count = null,
       _builder = null,
       _recycle = null,
       itemType = null,
       maxRecycledItems = 0,
       controller = null,
       addAutomaticKeepAlives = false,
       findChildIndexCallback = null,
       _separator = null;

  const VirtualItems.builder({
    super.key,
    required int itemCount,
    required IndexedWidgetBuilder itemBuilder,
    IndexedWidgetBuilder? separatorBuilder,
    this.findChildIndexCallback,
    this.addAutomaticKeepAlives = true,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
    this.controller,
  }) : assert(itemCount >= 0),
       _count = itemCount,
       _builder = itemBuilder,
       _separator = separatorBuilder,
       children = const [],
       _recycle = null,
       itemType = null,
       maxRecycledItems = 0;

  const VirtualItems.recycler({
    super.key,
    required int itemCount,
    required Widget Function(BuildContext, ValueListenable<int>) itemBuilder,
    this.itemType,
    this.maxRecycledItems = 32,
    this.controller,
    this.addRepaintBoundaries = true,
    this.addSemanticIndexes = true,
  }) : assert(itemCount >= 0),
       assert(maxRecycledItems >= 0),
       _count = itemCount,
       _recycle = itemBuilder,
       children = const [],
       _builder = null,
       _separator = null,
       findChildIndexCallback = null,
       addAutomaticKeepAlives = false;

  /// 常驻子项。按需构建时为空列表。
  final List<Widget> children;
  final int? _count;
  final IndexedWidgetBuilder? _builder, _separator;
  final Widget Function(BuildContext, ValueListenable<int>)? _recycle;

  /// 业务条目总数，不含分隔符。
  int get itemCount => _count ?? children.length;

  /// 为每个条目建立独立重绘边界。
  final bool addRepaintBoundaries;

  /// 向读屏服务提供业务序号，分隔符不占用序号。
  final bool addSemanticIndexes;

  /// 允许 builder 中的子树请求离屏保活。
  final bool addAutomaticKeepAlives;

  /// 数据重排时由业务 Key 找回新序号。
  final ChildIndexGetter? findChildIndexCallback;

  /// 仅复用相同类型的子树。未提供时所有条目共用一个池。
  final Object? Function(int)? itemType;

  /// 全部类型合计可停放的空闲条目数。设为 0 时仍允许在同帧内复用。
  final int maxRecycledItems;

  /// 按序号定位条目，或在增删数据后保留视口锚点。
  final VirtualListController? controller;

  @internal
  VirtualLayoutSpec get spec;

  @override
  Widget build(BuildContext context) {
    if (_builder != null) return BuilderItems(this);
    if (_recycle != null) return RecyclerItems(this);
    return EagerItems(this);
  }
}

/// 两种懒加载模式共用同一套渲染和位置控制。
abstract class LazyItems extends RenderObjectWidget {
  const LazyItems(this.items, {super.key});
  final VirtualItems items;

  VirtualLayoutSpec get spec => items.spec;

  @override
  RenderVirtualItems createRenderObject(BuildContext context) => RenderVirtualItems(context as VirtualSource, spec)
    ..lazyCount = items.itemCount
    ..controller = items.controller;

  @override
  void updateRenderObject(BuildContext context, RenderVirtualItems renderObject) {
    renderObject
      ..lazyCount = items.itemCount
      ..controller = items.controller
      ..spec = spec
      ..scheduleLayoutCallback();
  }
}

/// 一层同时承载重绘隔离和业务序号，不为每个条目再建多层代理盒。
class ItemBoundary extends SingleChildRenderObjectWidget {
  const ItemBoundary({super.key, required this.repaintBoundary, this.index, this.slot, required super.child});
  final bool repaintBoundary;
  final int? index;
  final RecyclerSlot? slot;

  @override
  ItemRenderBoundary createRenderObject(BuildContext context) => .new(repaintBoundary, index);

  @override
  void updateRenderObject(BuildContext context, ItemRenderBoundary renderObject) {
    renderObject.index = index;
    if (renderObject.repaintBoundary != repaintBoundary) {
      renderObject
        ..repaintBoundary = repaintBoundary
        ..markNeedsCompositingBitsUpdate()
        ..markNeedsPaint();
    }
  }

  @override
  void didUnmountRenderObject(ItemRenderBoundary renderObject) {
    // 池淘汰时先让业务 State.dispose 解绑，再释放列表持有的活索引。
    slot?.dispose();
  }
}
