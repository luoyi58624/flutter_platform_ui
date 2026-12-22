part of 'index.dart';

/// 实际尺寸确定后才可计算时长，仅供弹窗布局宿主调用。
abstract interface class PopupLayoutTiming implements ElPopupTransition {
  ({Duration enter, Duration leave}) timings(Size panel, MediaQueryData media);
}

/// 参考 Vuetify 4.0.0 的 VMenu / VDialogTransition：从锚点矩形向实际面板形变。
class _Connected extends _Expand implements PopupLayoutTiming {
  const _Connected();

  @override
  ({Duration enter, Duration leave}) timings(Size panel, MediaQueryData media) {
    final screen = media.size;
    final area = screen.isEmpty ? 0.0 : panel.width * panel.height / (screen.width * screen.height);
    final factor = (1 + (area - .12) * 10).clamp(1.0, 1.5);
    return (
      enter: (media.disableAnimations ? const Duration(milliseconds: 125) : duration) * factor,
      leave: (media.disableAnimations ? const Duration(milliseconds: 85) : reverseDuration) * factor,
    );
  }

  @override
  Size startScale(ElPopupGeometry? geometry) {
    if (geometry == null || geometry.panelRect.isEmpty) return const Size.square(1);
    final x = geometry.anchorRect.width / geometry.panelRect.width;
    final y = geometry.anchorRect.height / geometry.panelRect.height;
    // 任意一轴的锚点比面板大时等比归一，避免进场反向缩小。
    final divisor = math.max(1.0, math.max(x, y));
    return Size(x / divisor, y / divisor);
  }

  @override
  (Alignment, Offset) anchor(BuildContext context, ElPopupGeometry? geometry) {
    if (geometry == null) return (Alignment.center, Offset.zero);
    final target = geometry.targetOrigin;
    // 锚点和面板使用相对的两条边。沿用镜像后的对齐档，边界平移也不会丢失起点。
    final origin = switch (geometry.direction) {
      AxisDirection.up || AxisDirection.down => Alignment(target.x, -target.y),
      AxisDirection.left || AxisDirection.right => Alignment(-target.x, target.y),
      null => Alignment.center,
    };
    return (origin, target.withinRect(geometry.anchorRect) - origin.withinRect(geometry.panelRect));
  }
}
