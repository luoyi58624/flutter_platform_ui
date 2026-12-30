import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tooltip;

import '../../../commons/contrast.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 文字提示。悬停、长按、读屏和弹层生命周期复用基础 [Tooltip]。
class const AndroidTooltip({
  super.key,
  required final Object message,
  required final Widget child,
  final Style? style,
  final bool? arrow,
  final PopupPlacement placement = .top,
  final double spacing = 8,
  final GlobalKey<PopupState>? popupKey,
  final Set<PopupTrigger> triggers = const {.hover, .longPress},
  final PopupTransition? transition = Tooltip.fadeTransition,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Div.of(context);
    final config = theme.getVar<TooltipThemeData>(Tokens.tooltip);
    final showArrow = arrow ?? config?.arrow ?? false;
    final local = (config?.style?.merge(style) ?? style)?.resolveEnvironment(context);
    final m3 = context.useM3;
    final bg = local?.bgColor ?? (m3 ? theme.inverseSurface : _m2Surface(theme));
    final foreground = m3 ? _m3Foreground(context, theme, local) : local?.color;
    // 只对自定义底色计算合成亮度，默认气泡已有配套的字色。
    final ink =
        foreground ??
        (local?.bgColor != null &&
                AndroidContrast.prefersBlack(Color.alphaBlend(bg, theme.currentBgColor).computeLuminance())
            ? theme.black
            : theme.white);
    return Tooltip(
      message: message,
      arrow: showArrow,
      placement: placement,
      spacing: spacing,
      popupKey: popupKey,
      triggers: triggers,
      transition: transition,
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
      child: child,
    );
  }
}
