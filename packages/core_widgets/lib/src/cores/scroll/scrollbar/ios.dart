import 'scrollbar.dart' show ScrollbarTrackTap;
import 'themed.dart';

/// iOS 悬浮条，拖动时加宽，默认只允许拖动滑块，轨道点击交给正文。
class IosScrollbar extends ThemedScrollbar {
  const IosScrollbar({
    super.alwaysVisible,
    super.interactive,
    super.trackTap = ScrollbarTrackTap.none,
    super.thickness = 3,
    double? activeThickness,
    super.radius,
    super.minThumbLength = 36,
    super.mainAxisMargin = 3,
    super.crossAxisMargin = 3,
    super.fadeDelay = const Duration(milliseconds: 1200),
    super.fadeDuration,
    super.thumbColor,
    super.hoverColor,
    super.dragColor,
    super.trackColor,
  }) : super(activeThickness: activeThickness ?? (thickness > 8 ? thickness : 8));
}
