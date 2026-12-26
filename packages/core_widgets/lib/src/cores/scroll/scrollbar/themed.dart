import '../../../../flutter_widgets.dart' show BuildContext, Color;
import '../../div/style/environment/theme_mode.dart' show ThemeModeProvider;
import 'scrollbar.dart';

/// 跟随子树明暗主题的悬浮滚动条。显式设置的颜色优先于各状态的主题色。
class ThemedScrollbar extends Scrollbar {
  const ThemedScrollbar({
    super.alwaysVisible,
    super.interactive,
    super.trackTap,
    super.thumbColor,
    super.hoverColor,
    super.dragColor,
    super.trackColor,
    super.thickness,
    super.activeThickness,
    super.radius,
    super.minThumbLength,
    super.mainAxisMargin,
    super.crossAxisMargin,
    super.fadeDelay,
    super.fadeDuration,
  });

  @override
  Color resolveThumbColor(BuildContext context, {required bool hovered, required bool dragging}) {
    if (dragging && dragColor != null) return dragColor!;
    if (hovered && hoverColor != null) return hoverColor!;
    if (thumbColor != null) return thumbColor!;
    final dark = ThemeModeProvider.isDark(context);
    if (dragging) return dark ? const Color(0xd1ffffff) : const Color(0xb3000000);
    if (hovered) return dark ? const Color(0xa8ffffff) : const Color(0x8a000000);
    return dark ? const Color(0x80ffffff) : const Color(0x66000000);
  }
}
