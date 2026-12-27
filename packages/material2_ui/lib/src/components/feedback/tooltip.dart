import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Tooltip;
import 'package:flutter/animation.dart' as flutter show Animation;

import '../../commons/contrast.dart';
import '../../theme.dart';

/// 普通提示默认无箭头；滑块数值提示读取同一配置但默认带箭头。
@immutable
class M2TooltipThemeData {
  const M2TooltipThemeData({this.arrow});

  /// 覆盖提示箭头的缺省行为。
  final bool? arrow;
}

/// Material 2 文字提示。悬停、长按、读屏和弹层生命周期复用基础 [Tooltip]。
class M2Tooltip extends StatelessWidget {
  const M2Tooltip({
    super.key,
    required this.message,
    required this.child,
    this.style,
    this.arrow,
    this.placement = .top,
    this.spacing = 8,
    this.popupKey,
    this.triggers = const {.hover, .longPress},
    this.transition = const _TooltipTransition(),
  });

  /// 文字或自定义内容。字符串作为目标的完整读屏提示，空间不足时可在气泡内滚动。
  /// 提示不会抢占焦点；需要键盘操作或持续阅读的内容应使用对话框。
  final Object message;

  /// 提示的定位目标。
  final Widget child;

  /// 气泡外观，优先于祖先以 [M2Tooltip] 为键配置的 Style。
  final Style? style;

  /// 是否带箭头，省略时读取 M2TooltipThemeData，默认 false。
  final bool? arrow;

  /// 首选位置，空间不足时由基础弹层翻转。
  final PopupPlacement placement;

  /// 与定位目标之间的距离。
  final double spacing;

  /// 手动控制提示开闭的键。
  final GlobalKey<PopupState>? popupKey;

  /// 传空集合时仅允许手动打开。
  final Set<PopupTrigger> triggers;

  /// 传 null 关闭进退场动画。
  final PopupTransition? transition;

  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final theme = Div.of(context);
    final showArrow = arrow ?? theme.getVar<M2TooltipThemeData>(M2TooltipThemeData)?.arrow ?? false;
    // 局部主题可只改底色；亮暗对比使用最终合成底色，不沿用默认深灰气泡的白字。
    final local = (theme.getVar<Style>(M2Tooltip)?.merge(style) ?? style)?.resolveEnvironment(context);
    // 在暗色工具栏上，避免背后的浅色图标透入提示正文。显式透明度保持原样。
    final bg = local?.bgColor ?? (theme.isDark ? const Color(0xff616161) : const Color(0xe6616161));
    // 默认深灰即使叠在白色上仍可用白字，不必让每个图标按钮都重复合成和计算亮度。
    final ink =
        local?.color ??
        (local?.bgColor != null &&
                M2Contrast.prefersBlack(Color.alphaBlend(bg, theme.currentBgColor).computeLuminance())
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
        padding: EdgeInsets.symmetric(horizontal: showArrow ? 8 : 16, vertical: 6),
        borderRadius: .circular(4),
        bgColor: bg,
        color: ink,
        iconColor: ink,
        fontSize: 14,
        lineHeight: 20 / 14,
      ).merge(local),
      child: child,
    );
  });
}

/// 提示只做淡入淡出，不介入定位和长按计时。
class _TooltipTransition extends PopupTransition {
  const _TooltipTransition();

  @override
  Widget build(BuildContext context, flutter.Animation<double> animation, Widget child) =>
      FadeTransition(opacity: animation, child: child);
}
