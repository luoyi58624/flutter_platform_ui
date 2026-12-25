import 'dart:math' as math;

import '../../flutter_widgets.dart' show MediaQueryData, Size, Rect;

/// 选区和通用弹层共用的屏幕可用区域；不包含任何面板定位策略。
abstract final class ViewportBounds {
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
