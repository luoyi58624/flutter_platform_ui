part of 'button_group.dart';

/// 保留 Flex 的主轴分配和阅读方向，只将各项的交叉轴边界对齐。
class _GroupFlex extends Flex {
  const _GroupFlex({required super.direction, required super.mainAxisSize, required super.children});

  @override
  RenderFlex createRenderObject(BuildContext context) => _RenderGroupFlex(
    direction: direction,
    mainAxisSize: mainAxisSize,
    textDirection: getEffectiveTextDirection(context),
  );
}

class _RenderGroupFlex extends RenderFlex {
  _RenderGroupFlex({required super.direction, required super.mainAxisSize, required super.textDirection});

  /// 用实际布局尺寸对齐描边和热区，不向 LayoutBuilder 等自定义内容查询固有尺寸。
  /// 只抬高较小项的交叉轴下限，避免紧约束截断子项后续的尺寸变化通知。
  @override
  void performLayout() {
    super.performLayout();
    final horizontal = direction == Axis.horizontal;
    if (horizontal && mainAxisSize == .min && size.width == constraints.maxWidth) {
      final end = textDirection == .rtl ? firstChild! : lastChild!;
      final right = (end.parentData! as FlexParentData).offset.dx + end.size.width;
      if (right > size.width) _shrinkWideItems();
    }
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (horizontal ? child.size.height == size.height : child.size.width == size.width) continue;
      final bounds = child.constraints;
      child.layout(
        horizontal ? bounds.copyWith(minHeight: size.height) : bounds.copyWith(minWidth: size.width),
        parentUsesSize: true,
      );
      final data = child.parentData! as FlexParentData;
      data.offset = horizontal ? Offset(data.offset.dx, 0) : Offset(0, data.offset.dy);
    }
  }

  /// 非铺满组先按内容收缩；仅在放不下时保留短项原宽，让过宽项分配剩余空间。
  /// 复用 Flex 的 RTL 排布和边界计算。只改变本轮分配，宽度恢复后仍按自然尺寸布局。
  void _shrinkWideItems() {
    final share = size.width / childCount;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (child.size.width > share) (child.parentData! as FlexParentData).flex = 1;
    }
    try {
      super.performLayout();
    } finally {
      for (var child = firstChild; child != null; child = childAfter(child)) {
        (child.parentData! as FlexParentData).flex = 0;
      }
    }
  }
}
