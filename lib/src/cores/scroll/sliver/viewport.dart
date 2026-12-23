part of '../viewport.dart';

/// 在普通与收缩 Sliver 视口中同步滚动位置和选区几何。
mixin _SliverViewportMixin<P extends ContainerParentDataMixin<RenderSliver>>
    on RenderViewportBase<P>, _ScrollViewportMixin {
  double? _laidOutPixels;

  @override
  set offset(ViewportOffset value) {
    final previous = offset;
    if (identical(previous, value)) return;
    super.offset = value;
    _offsetChanged(previous);
  }

  @override
  void performLayout() {
    do {
      super.performLayout();
      _laidOutPixels = offset.hasPixels ? offset.pixels : null;
    } while (_syncSelection());
  }

  /// Sliver 的位置在布局时确定，布局前按最新偏移补偿选区和拖放坐标。
  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    super.applyPaintTransform(child, transform);
    final laidOut = _laidOutPixels;
    if (laidOut == null || !offset.hasPixels) return;
    final shift = laidOut - offset.pixels;
    if (shift == 0) return;
    switch (axisDirection) {
      case AxisDirection.down:
        transform.translateByDouble(0, shift, 0, 1);
      case AxisDirection.up:
        transform.translateByDouble(0, -shift, 0, 1);
      case AxisDirection.right:
        transform.translateByDouble(shift, 0, 0, 1);
      case AxisDirection.left:
        transform.translateByDouble(-shift, 0, 0, 1);
    }
  }
}

/// ElScroll 使用的官方视口，附带选区与拖放需要的滚动能力。
class ElRenderViewport extends RenderViewport
    with _ScrollViewportMixin, _SliverViewportMixin<SliverPhysicalContainerParentData> {
  /// 创建视口。
  ElRenderViewport({
    super.anchor,
    super.axisDirection,
    required super.crossAxisDirection,
    required super.offset,
    super.scrollCacheExtent,
    super.clipBehavior,
    super.paintOrder,
  });
}

/// shrinkWrap 时使用的官方视口，能力同 [ElRenderViewport]。
class ElRenderShrinkWrappingViewport extends RenderShrinkWrappingViewport
    with _ScrollViewportMixin, _SliverViewportMixin<SliverLogicalContainerParentData> {
  /// 创建视口。
  ElRenderShrinkWrappingViewport({
    super.axisDirection,
    required super.crossAxisDirection,
    required super.offset,
    super.scrollCacheExtent,
    super.clipBehavior,
    super.paintOrder,
  });
}

/// 创建 [ElRenderViewport] 的官方 Viewport。
class ElViewport extends Viewport {
  /// 创建视口。
  ElViewport({
    super.center,
    super.anchor,
    this.dragDevices,
    this.hitTestBehavior = HitTestBehavior.opaque,
    super.key,
    super.axisDirection,
    required super.offset,
    super.scrollCacheExtent,
    super.clipBehavior,
    super.paintOrder,
    super.slivers,
  });

  /// 可发起拖动的设备，缺省读取环境滚动配置。
  final Set<PointerDeviceKind>? dragDevices;

  /// 空白视口的命中行为。
  final HitTestBehavior hitTestBehavior;

  @override
  RenderViewport createRenderObject(BuildContext context) =>
      ElRenderViewport(
          anchor: anchor,
          axisDirection: axisDirection,
          crossAxisDirection: crossAxisDirection ?? Viewport.getDefaultCrossAxisDirection(context, axisDirection),
          offset: offset,
          scrollCacheExtent: scrollCacheExtent,
          clipBehavior: clipBehavior,
          paintOrder: paintOrder,
        )
        ..dragDevices = dragDevices ?? ScrollConfiguration.of(context).dragDevices
        ..acceptsEmptyHit = hitTestBehavior == HitTestBehavior.opaque;

  @override
  void updateRenderObject(BuildContext context, RenderViewport renderObject) {
    super.updateRenderObject(context, renderObject);
    (renderObject as ElRenderViewport)
      ..dragDevices = dragDevices ?? ScrollConfiguration.of(context).dragDevices
      ..acceptsEmptyHit = hitTestBehavior == HitTestBehavior.opaque;
  }
}

/// 创建 [ElRenderShrinkWrappingViewport] 的官方 ShrinkWrappingViewport。
class ElShrinkWrappingViewport extends ShrinkWrappingViewport {
  /// 创建视口。
  const ElShrinkWrappingViewport({
    this.dragDevices,
    this.hitTestBehavior = HitTestBehavior.opaque,
    super.key,
    super.axisDirection,
    required super.offset,
    super.scrollCacheExtent,
    super.clipBehavior,
    super.paintOrder,
    super.slivers,
  });

  /// 可发起拖动的设备，缺省读取环境滚动配置。
  final Set<PointerDeviceKind>? dragDevices;

  /// 空白视口的命中行为。
  final HitTestBehavior hitTestBehavior;

  @override
  RenderShrinkWrappingViewport createRenderObject(BuildContext context) =>
      ElRenderShrinkWrappingViewport(
          axisDirection: axisDirection,
          crossAxisDirection: crossAxisDirection ?? Viewport.getDefaultCrossAxisDirection(context, axisDirection),
          offset: offset,
          scrollCacheExtent: scrollCacheExtent,
          clipBehavior: clipBehavior,
          paintOrder: paintOrder,
        )
        ..dragDevices = dragDevices ?? ScrollConfiguration.of(context).dragDevices
        ..acceptsEmptyHit = hitTestBehavior == HitTestBehavior.opaque;

  @override
  void updateRenderObject(BuildContext context, RenderShrinkWrappingViewport renderObject) {
    super.updateRenderObject(context, renderObject);
    (renderObject as ElRenderShrinkWrappingViewport)
      ..dragDevices = dragDevices ?? ScrollConfiguration.of(context).dragDevices
      ..acceptsEmptyHit = hitTestBehavior == HitTestBehavior.opaque;
  }
}
