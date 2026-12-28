import 'themed.dart';

/// Android / Fuchsia 的窄边滚动条，触摸时长按滑块后可拖动。
class AndroidScrollbar extends ThemedScrollbar {
  const AndroidScrollbar({
    super.alwaysVisible,
    super.interactive,
    super.thickness = 4,
    super.activeThickness,
    super.radius = 0,
    super.minThumbLength,
    super.mainAxisMargin,
    super.crossAxisMargin,
    super.fadeDelay,
    super.fadeDuration,
    super.thumbColor,
    super.hoverColor,
    super.dragColor,
    super.trackColor,
  });
}
