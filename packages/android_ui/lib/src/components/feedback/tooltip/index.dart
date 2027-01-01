import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show TooltipState;

import '../../../commons/contrast.dart';

/// Material 气泡默认不带箭头。M3 的反色文字只配套原表面色，修改底色时重新计算对比度。
class AndroidTooltipState extends TooltipState {
  @override
  TooltipThemeData get themeData {
    final theme = Div.of(context);
    final config = super.themeData;
    final showArrow = config.arrow ?? false;
    final local = config.style?.resolveEnvironment(context);
    final m3 = context.useM3;
    final bg = local?.bgColor ?? (m3 ? theme.inverseSurface : Color(theme.isDark ? 0xff616161 : 0xe6616161));
    var foreground = local?.color;
    if (m3) {
      if (local?.bgColor == theme.inverseSurface) {
        foreground ??= theme.onInverseSurface;
      } else if (foreground == theme.onInverseSurface) {
        foreground = widget.style?.resolveEnvironment(context).color;
      }
    }
    // 只对自定义底色计算合成亮度，默认气泡已有配套的字色。
    final ink =
        foreground ??
        (local?.bgColor != null &&
                AndroidContrast.prefersBlack(Color.alphaBlend(bg, theme.currentBgColor).computeLuminance())
            ? black
            : white);
    return .new(
      arrow: showArrow,
      style: Style(
        maxWidth: 280,
        minHeight: 32,
        widthFactor: 1,
        heightFactor: 1,
        alignment: .center,
        padding: .symmetric(horizontal: showArrow ? 8 : 16, vertical: 6),
        borderRadius: .circular(4),
        bgColor: bg,
        iconColor: ink,
        fontSize: 14,
        lineHeight: 20 / 14,
      ).merge(local).copyWith(color: ink),
    );
  }
}
