import 'themed.dart';

/// iOS 悬浮条，手指长按滑块后加宽并开始拖动。
class IosScrollbar extends ThemedScrollbar {
  const IosScrollbar({
    super.alwaysVisible,
    super.interactive,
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
