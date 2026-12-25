import 'themed.dart';

/// Android / Fuchsia 的窄边进度条，默认不拦截正文的触控。
class AndroidScrollbar extends ThemedScrollbar {
  const AndroidScrollbar({
    super.alwaysVisible,
    super.interactive = false,
    super.trackTap,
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
