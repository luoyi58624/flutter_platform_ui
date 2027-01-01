import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:el_annotation/el_annotation.dart' show ElMergeModel;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../app/index.dart' show Components, Tokens;
import '../popup_bubble.dart' show PopupBubble;

part 'style.dart';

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

  /// 局部气泡样式覆盖同名主题字段。未指定背景色时不绘制箭头。
  final Style? style,

  /// 是否绘制指向目标的箭头。默认桌面端隐藏，移动端显示。
  final bool? arrow,

  /// 提示相对目标的首选位置。
  final PopupPlacement placement = .top,

  /// 气泡面板与目标的间距。
  final double? spacing,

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
}) extends StatefulWidget {
  /// 可交互气泡默认的淡入淡出过渡。
  static const PopupTransition fadeTransition = _TooltipTransition();

  /// 只展示、不拦截下层点击的淡入淡出提示，适用于树节点的省略文字预览。
  /// 配合空的 [triggers] 由外部控制；可滚动或交互的气泡应使用默认过渡。
  static const PopupTransition previewTransition = _TooltipTransition(preview: true);

  @override
  // ignore: no_logic_in_create_state
  TooltipState createState() => Components.instance.createTooltipState();
}

/// 各端只决定面板外观。气泡的触发、避让、滚动与读屏统一交给 Popup。
class TooltipState extends State<Tooltip> {
  /// 祖先配置与当前提示合并，局部只改箭头时保留面板外观。
  TooltipThemeData get themeData {
    final local = TooltipThemeData(style: widget.style, arrow: widget.arrow);
    return StyleContext(context).getVar<TooltipThemeData>(Tokens.tooltip)?.merge(local) ?? local;
  }

  /// 面板与目标的距离，以显式指定的值为准。
  @protected
  double get spacing => widget.spacing ?? 8;

  @override
  Widget build(BuildContext context) {
    final Tooltip(:message, :triggers, :placement, :child, :popupBuilder) = widget;
    final theme = themeData;
    final panel = theme.style ?? (defaultTargetPlatform.isDesktop ? _desktopStyle : _mobileStyle(context));
    final arrow = theme.arrow ?? !defaultTargetPlatform.isDesktop;
    return Popup(
      key: widget.popupKey,
      triggers: triggers,
      hoverIntent: const .new(openDelay: .new(milliseconds: 500)),
      // 仅长按时没有悬停退出通道，鼠标移入不能取消计时。普通文字也不因按压而常驻。
      longPressIntent: .new(
        showDuration: const .new(seconds: 3),
        haptics: true,
        keepOpenOnHover: triggers.contains(PopupTrigger.hover),
        keepOpenOnPress: message is! String,
      ),
      dismissOn: triggers.isEmpty ? const {} : const {.outsidePress, .escape},
      placement: placement,
      anchorPolicy: _anchorPolicy(context, panel),
      offset: placement.spacingOffset(spacing),
      transition: MediaQuery.maybeDisableAnimationsOf(context) == true ? null : widget.transition,
      popupBuilder: popupBuilder ?? (context, child) => _buildBubble(context, child, panel, arrow),
      builder: (context) {
        final text = Div(child: message);
        if (message is! String || popupBuilder != null) return text;
        if (!Popup.reachesHeightLimit(context) && panel.height == null && panel.maxHeight == null) return text;
        // 超高时仅滚动正文，气泡、箭头和焦点保持不动。
        return ExcludeFocus(child: Scroll(primary: false, children: [text]));
      },
      child: message is String
          ? Div(
              semantics: .new(properties: .new(tooltip: message)),
              child: child,
            )
          : child,
    );
  }

  /// 侧边至少留三个全角字，纵向至少能读一行。自定义内容和显式尺寸仍由调用方决定。
  ({bool hideWhenClipped, double? sideWidthFloor, double? minPanelHeight}) _anchorPolicy(
    BuildContext context,
    Style style,
  ) {
    double? sideWidth, minHeight;
    if (widget.message case final String text when widget.popupBuilder == null) {
      final panel = style.resolveEnvironment(context);
      final font = MediaQuery.textScalerOf(context).scale(panel.fontSize ?? 14);
      if (panel.height == null) {
        minHeight = (panel.padding?.vertical ?? 0) + (panel.lineHeight ?? 1.4) * font;
      }
      if (widget.placement.side.isHorizontal && panel.width == null && panel.minWidth == null) {
        sideWidth = (panel.padding?.horizontal ?? 0) + text.length.clamp(1, 3) * font;
      }
    }
    return (hideWhenClipped: true, sideWidthFloor: sideWidth, minPanelHeight: minHeight);
  }

  /// 有箭头时一次绘制整个轮廓，避免半透明底色叠加。
  static Widget _buildBubble(BuildContext context, Widget child, Style panel, bool showArrow) {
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
}

class const _TooltipTransition({final bool preview = false}) extends PopupTransition {
  @override
  Widget build(BuildContext context, animation, Widget child) {
    final bubble = FadeTransition(opacity: animation, child: child);
    return preview ? IgnorePointer(child: bubble) : bubble;
  }
}
