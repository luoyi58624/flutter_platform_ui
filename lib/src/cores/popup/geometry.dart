import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 弹窗在根 Overlay 中的最终定位，布局、气泡和动画共享同一份结果。
@immutable
final class ElPopupGeometry {
  const ElPopupGeometry({
    required this.anchorRect,
    required this.panelRect,
    required this.direction,
    required this.targetOrigin,
  });

  /// 计算排除安全区和键盘遮挡后的可用范围。
  static Rect viewport(Size overlaySize, MediaQueryData media) {
    final padding = media.padding;
    final insets = media.viewInsets;
    final left = math.max(padding.left, insets.left);
    final top = math.max(padding.top, insets.top);
    return Rect.fromLTRB(
      left,
      top,
      math.max(left, overlaySize.width - math.max(padding.right, insets.right)),
      math.max(top, overlaySize.height - math.max(padding.bottom, insets.bottom)),
    );
  }

  /// 目标边界，指针模式下为零尺寸矩形。
  final Rect anchorRect;

  /// 经过边界避让后的面板范围。
  final Rect panelRect;

  /// 翻转后的展开方向；居中或自定义定位时为 null。
  final AxisDirection? direction;

  /// 目标矩形内的动画起点，保留翻转、镜像后的对齐方式。
  final Alignment targetOrigin;

  /// 将目标起点投影到面板内，供缩放动画使用。
  Alignment get origin {
    if (panelRect.isEmpty) return Alignment.center;
    final delta = targetOrigin.withinRect(anchorRect) - panelRect.center;
    return Alignment(
      (2 * delta.dx / panelRect.width).clamp(-1.0, 1.0),
      (2 * delta.dy / panelRect.height).clamp(-1.0, 1.0),
    );
  }

  /// 目标中心在面板朝向目标一侧的局部落点；无展开方向时取面板中心。
  Offset get arrowTarget {
    final local = anchorRect.center - panelRect.topLeft;
    final size = panelRect.size;
    return switch (direction) {
      AxisDirection.up => Offset(local.dx.clamp(0, size.width), size.height),
      AxisDirection.down => Offset(local.dx.clamp(0, size.width), 0),
      AxisDirection.left => Offset(size.width, local.dy.clamp(0, size.height)),
      AxisDirection.right => Offset(0, local.dy.clamp(0, size.height)),
      null => size.center(Offset.zero),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is ElPopupGeometry &&
      anchorRect == other.anchorRect &&
      panelRect == other.panelRect &&
      direction == other.direction &&
      targetOrigin == other.targetOrigin;

  @override
  int get hashCode => Object.hash(anchorRect, panelRect, direction, targetOrigin);
}
