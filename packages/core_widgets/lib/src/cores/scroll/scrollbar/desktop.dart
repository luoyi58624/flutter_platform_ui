import '../../../../flutter_widgets.dart' show BuildContext, Color, Curve, Curves;
import '../../div/style/theme_mode.dart' show ThemeModeProvider;
import 'scrollbar.dart' show ScrollbarTrackTap;
import 'themed.dart';

/// 桌面悬浮条。6 像素滑块居中放在 10 像素轨道中，按下轨道可直接定位并继续拖动。
class DesktopScrollbar extends ThemedScrollbar {
  const DesktopScrollbar({
    super.alwaysVisible,
    super.interactive,
    super.trackTap = ScrollbarTrackTap.jump,
    super.thickness,
    super.activeThickness,
    super.radius = 9999,
    super.minThumbLength = 36,
    super.mainAxisMargin,
    super.crossAxisMargin = 2,
    super.fadeDelay,
    super.fadeDuration = const Duration(milliseconds: 300),
    super.thumbColor,
    super.hoverColor,
    super.dragColor,
    super.trackColor,
  });

  @override
  Curve get fadeCurve => Curves.fastOutSlowIn;

  @override
  Color resolveThumbColor(BuildContext context, {required bool hovered, required bool dragging}) {
    if (dragging && dragColor != null) return dragColor!;
    if ((hovered || dragging) && hoverColor != null) return hoverColor!;
    if (thumbColor != null) return thumbColor!;
    final dark = ThemeModeProvider.isDark(context);
    if (hovered || dragging) return dark ? const Color(0xb3ffffff) : const Color(0x99000000);
    return dark ? const Color(0x8bffffff) : const Color(0x72000000);
  }
}
