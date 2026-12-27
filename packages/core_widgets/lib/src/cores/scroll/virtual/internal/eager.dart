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

class EagerElement extends MultiChildRenderObjectElement implements VirtualSource {
  EagerElement(EagerItems super.widget);

  List<RenderBox>? _boxes;

  @override
  void insertRenderObjectChild(RenderObject child, IndexedSlot<Element?> slot) {
    _boxes = null;
    super.insertRenderObjectChild(child, slot);
  }

  @override
  void moveRenderObjectChild(RenderObject child, IndexedSlot<Element?> oldSlot, IndexedSlot<Element?> newSlot) {
    _boxes = null;
    super.moveRenderObjectChild(child, oldSlot, newSlot);
  }

  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) {
    _boxes = null;
    super.removeRenderObjectChild(child, slot);
  }

  List<RenderBox> get _children {
    if (_boxes case final boxes?) return boxes;
    final render = renderObject as RenderVirtualItems;
    final boxes = <RenderBox>[];
    for (var child = render.firstChild; child != null; child = render.childAfter(child)) {
      boxes.add(child);
    }
    return _boxes = boxes;
  }

  @override
  int get childCount => _children.length;

  @override
  bool get mountsAll => true;

  @override
  int get generation => 0;

  @override
  bool beginLayout() => false;

  @override
  void prepareWindow(List<int> window, {bool sliding = false}) {}

  @override
  RenderBox layoutChild(int index, BoxConstraints constraints) =>
      _children[index]..layout(constraints, parentUsesSize: true);

  @override
  void endLayout(List<int> window, {bool sliding = false}) {}

  @override
  RenderBox? childAt(int index) => _children[index];

  @override
  Iterable<RenderBox> get parked => const [];
}
