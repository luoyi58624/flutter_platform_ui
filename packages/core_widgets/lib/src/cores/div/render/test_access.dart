part of 'div.dart';

/// 仅供渲染测试显式导入。不要通过模块入口导出测试探针或可变的绘制控制器。
@visibleForTesting
extension RenderDivTestAccess on RenderDiv {
  /// 盒布局次数；与主排版器的 layout 次数独立。
  int get debugLayoutCount => _debugLayoutCount;

  /// 仅读取当前缓存的标识，不触发控制器创建。
  ({Object? bgImagePainter, DecorationImage? bgImagePainterFor, Object? borderDashCacheForTest})?
  get paintControllerForTest {
    final controller = _paintControllerOrNull;
    if (controller == null) return null;
    return (
      bgImagePainter: controller._bgImagePainter,
      bgImagePainterFor: controller._bgImagePainterFor,
      borderDashCacheForTest: controller._borderDash,
    );
  }

  /// 不触发资源分配地检查渲染侧订阅与待测尺寸。
  bool get listensToClipperForTest => _listenedClipper != null;
  bool get measuringForTest => _measurement != null;

  /// 普通半透明盒持有的合成层。
  OpacityLayer? get compositedOpacityLayerForTest {
    final layer = debugLayer;
    return layer is OpacityLayer ? layer : null;
  }
}
