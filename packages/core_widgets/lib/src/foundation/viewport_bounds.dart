import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;

import '../../flutter_widgets.dart' show BuildContext, MediaQuery, MediaQueryData, Overlay, OverlayState, Size, Rect;

/// 选区和通用弹层共用的屏幕可用区域；不包含任何面板定位策略。
abstract final class ViewportBounds {
  /// Portal 在根 Overlay 内定位。触发器所在的正文可能已消费键盘和安全区，
  /// 此时 Portal 提供的边距只是上次构建的快照，键盘变化不一定会使它重建。
  @internal
  static Rect overlay(BuildContext context, Size size, {OverlayState? root}) {
    final host = root ?? Overlay.maybeOf(context, rootOverlay: true);
    final element = host?.context.getElementForInheritedWidgetOfExactType<MediaQuery>();
    // 由正在定位的浮层订阅根边距，不给整页挂监听，也不覆盖内容的局部字体与主题。
    final media = element == null
        ? MediaQuery.of(context)
        : (context.dependOnInheritedElement(element) as MediaQuery).data;
    return available(size, media);
  }

  /// 计算排除安全区和键盘遮挡后的可用范围。
  static Rect available(Size overlaySize, MediaQueryData media) {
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
}
