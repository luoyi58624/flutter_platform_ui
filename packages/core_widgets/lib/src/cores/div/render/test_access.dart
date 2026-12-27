part of 'div.dart';

/// 仅供渲染测试显式导入。不要通过模块入口导出测试探针或可变的绘制控制器。
@visibleForTesting
extension RenderDivTestAccess on RenderDiv {
  /// 仅读取当前缓存的标识和计数，不触发控制器创建。
  ({
    Object? bgImagePainter,
    DecorationImage? bgImagePainterFor,
    Object? borderDashCacheForTest,
    int paintShapeClassifyCountForTest,
  })?
  get paintControllerForTest {
    final controller = _paintControllerOrNull;
    if (controller == null) return null;
    return (
      bgImagePainter: controller._bgImagePainter,
      bgImagePainterFor: controller._bgImagePainterFor,
      borderDashCacheForTest: controller._borderDash,
      paintShapeClassifyCountForTest: controller._paintShapeClassifyCount,
    );
  }

  /// 级联的目标样式，不是过渡过程中的采样值。
  ResolvedStyle get targetStyleForTest => _targetResolved;

  /// 当前有无正在运行的样式动画。
  bool get hasActiveAnimationsForTest => _hasActiveAnimations;

  /// 只读生命周期检查，不为测量创建资源或安装监听。
  ({int logicalChildren, bool ticker, bool ticking, bool measuring, bool clip, bool input, bool state})
  get resourcesForTest => (
    logicalChildren: _styleChildren?.length ?? 0,
    ticker: _tickerModeNotifier != null,
    ticking: (_animDriver?.ticking ?? false) || (_keyframeRunner?.ticking ?? false),
    measuring: _pendingAutoLengthSnapshotMask.isNotEmpty,
    clip: _listenedClipper != null,
    input: _eventDispatcher != null,
    state: _stateSource != null,
  );

  /// 普通半透明盒持有的合成层。
  OpacityLayer? get compositedOpacityLayerForTest {
    final layer = debugLayer;
    return layer is OpacityLayer ? layer : null;
  }
}
