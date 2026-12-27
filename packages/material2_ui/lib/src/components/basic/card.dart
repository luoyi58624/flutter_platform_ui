import 'package:material2_ui/src/core.dart';
import 'package:flutter/widgets.dart' as flutter show Semantics;

import '../../commons/ripple.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';

/// Material 2 卡片。默认占满可用宽度，正文贴边，内部控件保留独立的读屏操作。
class const M2Card({
  super.key,

  /// 默认浮起，另有平面、描边和无底色三种外观。
  final ComponentVariant variant = .base,

  /// 局部样式，优先于祖先以 [M2Card] 为键提供的 [Style]。
  final Style? style,

  /// 显示顶部进度条，暂停交互和正文动画，保留正文状态。
  final bool loading = false,

  /// 整卡事件，[Event.onTap] 优先于 [onTap]。
  final Event? event,

  /// 设置后启用键盘激活和波纹。用 [StopPropagation] 包裹不应触发整卡的内部按钮。
  final EventHandler<TapEventDetails>? onTap,

  /// 卡片焦点由调用方管理，不影响正文内控件独立的读屏操作。
  final FocusNode? focusNode,
  final bool autofocus = false,

  /// 设为 true 时禁用整张卡片，并保留其可访问名称。
  final bool? disabled,

  /// 可选卡片的选中状态，省略则不添加选择语义。
  final bool? selected,

  /// 可选的读屏区域名称，不覆盖正文。
  final String? semanticLabel,

  /// 卡片正文，支持文字、图标或自定义组件。
  required final Object child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, _buildCard);

  Widget _buildCard(BuildContext context) {
    final theme = Div.of(context);
    final tap = event?.onTap ?? onTap;
    final interactive = tap != null;
    final blocked = loading || disabled == true;
    final inherited = theme.getVar<Style>(M2Card);
    final local = (inherited?.merge(style) ?? style)?.resolveEnvironment(context);
    final surface = _surface(theme, local, interactive && !blocked);
    final card = Card(
      style: surface,
      focusNode: focusNode,
      autofocus: autofocus,
      disabled: disabled,
      selected: selected,
      semanticLabel: semanticLabel,
      event: blocked ? null : Button.wrapEvent(event: event, onTap: onTap),
      child: Stack(
        fit: .passthrough,
        children: [
          TickerMode(
            enabled: !loading,
            child: Div(
              style: const Style(width: '100%'),
              child: child,
            ),
          ),
          if (loading)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 3,
              child: Progress(color: theme.primary, trackColor: theme.primary.withValues(alpha: .12)),
            ),
        ],
      ),
    );
    return flutter.Semantics(
      button: interactive ? true : null,
      enabled: interactive ? !blocked : null,
      blockUserActions: blocked,
      onTap: interactive && !blocked ? Button.wrapSemantics(onTap: tap).properties.onTap : null,
      child: ExcludeFocus(
        excluding: blocked,
        child: AbsorbPointer(
          absorbing: blocked,
          child: interactive && disabled != true ? card.withRipple(color: surface.color, opacity: .12) : card,
        ),
      ),
    );
  }

  /// 半透明卡面按叠在当前底色上的实际颜色选择前景，嵌套组件也使用这个合成结果。
  Style _surface(StyleContext theme, Style? local, bool active) {
    final bg = local?.bgColor ?? (variant == .text ? null : theme.cardColor);
    final surface = bg == null ? theme.currentBgColor : Color.alphaBlend(bg, theme.currentBgColor);
    var ink = local?.color ?? (bg == null ? theme.currentColor : theme.textColor);
    if (local?.color == null && bg != null && ink.isDark == surface.isDark) {
      ink = surface.isDark ? theme.white : theme.black;
    }
    final raised = variant == .base;
    return Style(
      width: '100%',
      bgColor: bg,
      color: ink,
      iconColor: ink,
      vars: {Tokens.currentColor: ink, if (bg != null) Tokens.currentBgColor: surface},
      borderRadius: local?.clipPath == null ? .circular(8) : null,
      clipBehavior: .antiAlias,
      border: variant == .outline ? Border.all(borderColor: ink.withValues(alpha: .12)) : null,
      boxShadow: raised ? M2Shadow.card : null,
      cursor: active ? SystemMouseCursors.click : null,
      userSelect: active ? .none : null,
      onHover: active
          ? Style(
              bgColor: Color.alphaBlend(ink.withValues(alpha: .04), surface),
              boxShadow: raised && local?.boxShadow == null ? M2Shadow.elevation(4) : null,
            )
          : null,
      onFocusVisible: active ? Style(outline: Outline(outlineColor: theme.primary, outlineWidth: 2)) : null,
    ).merge(local);
  }
}
