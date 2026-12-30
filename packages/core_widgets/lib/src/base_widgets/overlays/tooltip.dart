import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import 'popup_bubble.dart' show PopupBubble;

/// [Tokens.tooltip]：常规气泡与滑块值提示共用的外观。
@immutable
class const TooltipThemeData({
  /// 气泡样式。
  final Style? style,

  /// 显示指向目标的箭头。
  final bool? arrow,
}) implements ElMergeModel<TooltipThemeData> {
  @override
  TooltipThemeData merge(TooltipThemeData? other) =>
      other == null ? this : .new(style: style?.merge(other.style) ?? other.style, arrow: other.arrow ?? arrow);
}

/// 悬停或长按 [child] 显示提示，默认在目标上方，空间不足时自动翻转。
class const Tooltip({
  super.key,

  /// 提示文字或自定义内容。字符串也会作为目标的无障碍提示；超高时可在气泡内滚动。
  required final Object message,

  /// 整体替换气泡样式。未指定背景色时不绘制箭头。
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
  final PopupTransition? transition = fadeTransition,

  /// 触发提示的目标。
  required final Widget child,
}) extends StatelessWidget {
  /// 可交互气泡默认的淡入淡出过渡。
  static const PopupTransition fadeTransition = _TooltipTransition();

  /// 只展示、不拦截下层点击的淡入淡出提示，适用于树节点的省略文字预览。
  /// 配合空的 [triggers] 由外部控制；可滚动或交互的气泡应使用默认过渡。
  static const PopupTransition previewTransition = _TooltipTransition(preview: true);

  @override
  Widget build(BuildContext context) => Popup(
    key: popupKey,
    triggers: triggers,
    hoverIntent: const .new(openDelay: Duration(milliseconds: 500)),
    // 仅长按时没有悬停退出通道，鼠标移入不能取消计时。普通文字也不因按压而常驻。
    longPressIntent: .new(
      showDuration: const Duration(seconds: 3),
      haptics: true,
      keepOpenOnHover: triggers.contains(PopupTrigger.hover),
      keepOpenOnPress: message is! String,
    ),
    dismissOn: triggers.isEmpty ? const {} : const {.outsidePress, .escape},
    placement: placement,
    anchorPolicy: _anchorPolicy(context),
    offset: placement.spacingOffset(spacing),
    transition: transition,
    popupBuilder: popupBuilder ?? _buildBubble,
    builder: _message,
    child: message is String
        ? Div(
            semantics: .new(properties: .new(tooltip: message as String)),
            child: child,
          )
        : child,
  );

  Style _panelStyle(BuildContext context) =>
      style ??
      StyleContext(context).getVar<TooltipThemeData>(Tokens.tooltip)?.style ??
      (defaultTargetPlatform.isDesktop ? _desktop : _mobile(context));

  /// 侧边至少留三个全角字，纵向至少能读一行。自定义内容和显式尺寸仍由调用方决定。
  ({bool hideWhenClipped, double? sideWidthFloor, double? minPanelHeight}) _anchorPolicy(BuildContext context) {
    double? sideWidth, minHeight;
    if (message case final String text when popupBuilder == null) {
      final panel = _panelStyle(context).resolveEnvironment(context);
      final font = MediaQuery.textScalerOf(context).scale(panel.fontSize ?? 14);
      if (panel.height == null) {
        minHeight = (panel.padding?.vertical ?? 0) + (panel.lineHeight ?? 1.4) * font;
      }
      if (placement.side.isHorizontal && panel.width == null && panel.minWidth == null) {
        sideWidth = (panel.padding?.horizontal ?? 0) + text.length.clamp(1, 3) * font;
      }
    }
    return (hideWhenClipped: true, sideWidthFloor: sideWidth, minPanelHeight: minHeight);
  }

  /// 普通短文仍是原来的单一文本节点；超高时仅滚动正文，气泡、箭头和焦点不动。
  Widget _message(BuildContext context) {
    final text = Div(child: message);
    if (message is! String || popupBuilder != null) return text;
    if (!Popup.reachesHeightLimit(context) && style?.height == null && style?.maxHeight == null) return text;
    return ExcludeFocus(child: Scroll(primary: false, children: [text]));
  }

  /// 有箭头时由 PopupBubble 一次绘制整个轮廓，避免半透明底色叠加。
  Widget _buildBubble(BuildContext context, Widget child) {
    final panel = _panelStyle(context);
    final showArrow =
        arrow ??
        StyleContext(context).getVar<TooltipThemeData>(Tokens.tooltip)?.arrow ??
        !defaultTargetPlatform.isDesktop;
    if (!showArrow) return Div(style: panel, child: child);

    final resolved = panel.resolveEnvironment(context);
    final color = resolved.bgColor;
    if (color == null) return Div(style: panel, child: child);
    return PopupBubble(
      color: color,
      radius: resolved.borderRadius?.resolve(Directionality.of(context)) ?? .zero,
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
  const _TooltipTransition({this.preview = false});

  final bool preview;

  @override
  Widget build(BuildContext context, animation, Widget child) {
    final bubble = FadeTransition(opacity: animation, child: child);
    return preview ? IgnorePointer(child: bubble) : bubble;
  }
}
