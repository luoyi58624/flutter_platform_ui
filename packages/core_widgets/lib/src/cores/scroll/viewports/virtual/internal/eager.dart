part of 'items.dart';

/// 全量模式只在配置更新时包装子项。差分、Key 匹配和子链维护交给框架。
class EagerItems extends MultiChildRenderObjectWidget {
  EagerItems(VirtualItems items, {super.key})
    : spec = items.spec,
      super(
        children: [
          for (var i = 0; i < items.children.length; i++)
            ItemBoundary(
              key: items.children[i].key == null ? null : ValueKey(items.children[i].key),
              repaintBoundary: items.addRepaintBoundaries,
              index: items.addSemanticIndexes ? i : null,
              child: items.children[i],
            ),
        ],
      );

  final VirtualLayoutSpec spec;

  @override
  EagerElement createElement() => .new(this);

  @override
  RenderVirtualItems createRenderObject(BuildContext context) => .new(context as EagerElement, spec);

  @override
  void updateRenderObject(BuildContext context, RenderVirtualItems renderObject) => renderObject.spec = spec;
}

class EagerElement(EagerItems super.widget) extends MultiChildRenderObjectElement with VirtualSource {
  List<RenderBox>? _boxes;

  // 直接子项始终是本层 ItemBoundary，业务 GlobalKey 只移接其内容。
  // 子项顺序只会在父配置差分时改变；滚动与独立子树重排复用同一索引。
  @override
  void update(EagerItems newWidget) {
    _boxes = null;
    super.update(newWidget);
  }

  @override
  int get childCount => (widget as EagerItems).children.length;

  @override
  RenderBox childAt(int index) =>
      (_boxes ??= [for (final item in children) (item as RenderObjectElement).renderObject as RenderBox])[index];
}
