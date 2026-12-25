import 'themed.dart';

/// Windows、macOS、Linux 共用的桌面滚动条，悬停加宽，点击轨道翻页。
class DesktopScrollbar extends ThemedScrollbar {
  const DesktopScrollbar({
    super.alwaysVisible,
    super.interactive,
    super.trackTap,
    super.thickness,
    double? activeThickness,
    super.radius,
    super.minThumbLength,
    super.mainAxisMargin,
    super.crossAxisMargin,
    super.fadeDelay,
    super.fadeDuration,
    super.thumbColor,
    super.hoverColor,
    super.dragColor,
    super.trackColor,
  }) : super(activeThickness: activeThickness ?? (thickness > 8 ? thickness : 8));
}
