part of '../stack.dart';

/// 原生 Positioned 直接写入 StackParentData 的像素字段；自定义声明保留到父盒定尺后再解析。
final class _StackParentData extends StackParentData {
  int zIndex = 0;
  int mountOrder = 0;
  Offset relativeOffset = Offset.zero;
  bool overflows = false;

  /// 仅绝对定位子持有声明。不能用上次布局留下的像素值判断本次是否参与定尺。
  ({Dimension? left, Dimension? top, Dimension? right, Dimension? bottom, Dimension? width, Dimension? height})?
  _dimensions;

  bool get isPositionedForLayout => _dimensions != null || isPositioned;

  /// 同一节点可在三种构造间切换；撤销绝对定位时也要清掉上一帧折算的边距和尺寸。
  bool updatePosition(Positioned widget) {
    final edges = (
      left: Dimension.parse(widget.left),
      top: Dimension.parse(widget.top),
      right: Dimension.parse(widget.right),
      bottom: Dimension.parse(widget.bottom),
      width: Dimension.parse(widget.width),
      height: Dimension.parse(widget.height),
    );
    final positioned =
        edges.left != null ||
        edges.top != null ||
        edges.right != null ||
        edges.bottom != null ||
        edges.width != null ||
        edges.height != null;
    final next = positioned ? edges : null;
    if (_dimensions == next && relativeOffset == widget.offset && (positioned || !isPositioned)) return false;
    _dimensions = next;
    relativeOffset = widget.offset;
    if (!positioned) left = top = right = bottom = width = height = null;
    return true;
  }

  /// 必须每次布局重新折算百分比；原生定位的像素值不做处理。
  void resolveDimensions(Size size) {
    final edges = _dimensions;
    if (edges == null) return;
    left = edges.left?.resolve(size.width);
    right = edges.right?.resolve(size.width);
    width = edges.width?.resolve(size.width);
    top = edges.top?.resolve(size.height);
    bottom = edges.bottom?.resolve(size.height);
    height = edges.height?.resolve(size.height);
  }

  @override
  String toString() => zIndex == 0 ? super.toString() : 'zIndex=$zIndex; ${super.toString()}';
}
