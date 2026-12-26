import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/widgets.dart' as flutter show Animation, Semantics;

import 'popup_bubble.dart' show PopupBubble;

/// 悬停或长按 [child] 显示提示，默认在目标上方，空间不足时自动翻转。
class const Tooltip({
  super.key,

  /// 提示文字或自定义内容。字符串也会作为目标的无障碍提示。
  required final Object message,

  /// 覆盖气泡样式，例如内边距、最大宽度、圆角和背景色。
  final Style? style,

  /// 是否绘制指向目标的箭头。默认桌面端隐藏，移动端显示。
  final bool? arrow,

  /// 提示相对目标的首选位置。
  final PopupPlacement placement = .top,

  /// 气泡面板与目标的间距。
  final double spacing = 8,

  /// 通过 [PopupState.open]、[PopupState.close] 或 [PopupState.toggle] 手动控制提示。
  final GlobalKey<PopupState>? popupKey,

  /// 默认悬停 500 毫秒或长按显示。传空集合时只允许手动开闭。
  final Set<PopupTrigger> triggers = const {.hover, .longPress},

  /// 替换整个气泡外壳，此时 [style] 和 [arrow] 不生效。第二个参数是已构建的提示内容。
  final Widget Function(BuildContext context, Widget child)? popupBuilder,

  /// 提示的进退场过渡，默认淡入淡出。传 null 关闭动画。
  final PopupTransition? transition = const _TooltipTransition(),

  /// 触发提示的目标。
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Popup(
    key: popupKey,
    triggers: triggers,
    hoverIntent: const .new(openDelay: Duration(milliseconds: 500)),
    longPressIntent: const .new(showDuration: Duration(seconds: 3), haptics: true),
    dismissOn: triggers.isEmpty ? const {} : const {.outsidePress, .escape},
    placement: placement,
    offset: placement.spacingOffset(spacing),
    transition: transition,
    popupBuilder: popupBuilder ?? _buildBubble,
    builder: (_) => Div(child: message),
    child: message is String ? flutter.Semantics(tooltip: message as String, child: child) : child,
  );

  /// 有箭头时由 PopupBubble 一次绘制整个轮廓，避免半透明底色叠加。
  Widget _buildBubble(BuildContext context, Widget child) {
    final desktop = defaultTargetPlatform.isDesktop;
    final panel = (desktop ? _desktop : _mobile(context)).merge(style);
    final showArrow = arrow ?? !desktop;
    if (!showArrow) return Div(style: panel, child: child);

    final resolved = panel.resolveEnvironment(context);
    return PopupBubble(
      color: resolved.bgColor!,
      radius: resolved.borderRadius!.resolve(Directionality.of(context)),
      child: Div(
        // 已解析的主题和断点不要再把背景色写回内容层。
        style: resolved.copyWith(bgColor: null, onDark: null, xs: null, sm: null, md: null, lg: null, xl: null),
        child: child,
      ),
    );
  }

  static const _desktop = Style(
    padding: EdgeInsets.all(5),
    borderRadius: BorderRadius.all(Radius.circular(4)),
    bgColor: Color(0xe6222222),
    color: Color(0xffffffff),
  );

  static Style _mobile(BuildContext context) {
    final dark = ThemeModeProvider.isDark(context);
    final ink = dark ? const Color(0xff000000) : const Color(0xffffffff);
    return Style(
      maxWidth: 280,
      minHeight: 34,
      widthFactor: 1,
      heightFactor: 1,
      alignment: .center,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      borderRadius: BorderRadius.circular(8),
      bgColor: dark ? const Color(0xe6ffffff) : const Color(0xe6616161),
      color: ink,
      iconColor: ink,
      fontSize: 14,
      lineHeight: 20 / 14,
    );
  }
}

class _TooltipTransition extends PopupTransition {
  const _TooltipTransition();

  @override
  Widget build(BuildContext context, flutter.Animation<double> animation, Widget child) =>
      FadeTransition(opacity: animation, child: child);
}
