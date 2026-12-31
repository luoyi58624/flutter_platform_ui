import 'package:android_ui/src/core.dart';

import '../../../commons/ripple/index.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// Android 卡片。默认占满可用宽度，正文贴边，内部控件保留独立的读屏操作。
class const AndroidCard({
  super.key,

  /// 默认浮起，另有平面、描边和无底色三种外观。
  final ComponentVariant variant = .base,

  /// 局部样式，优先于祖先以 [Tokens.card] 为键提供的 [Style]。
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
  Widget build(BuildContext context) {
    final theme = Div.of(context);
    final tap = event?.onTap ?? onTap;
    final interactive = tap != null;
    final blocked = loading || disabled == true;
    final local = theme.getStyle(Tokens.card, style)?.resolveEnvironment(context);
    final active = interactive && !blocked;
    final face = context.useM3 ? _m3Face(theme, active, local) : _m2Face(theme, active, local);
    final bg = local?.bgColor ?? face.bgColor;
    final fill = bg == null ? theme.currentBgColor : Color.alphaBlend(bg, theme.currentBgColor);
    var ink = local?.color ?? (bg == null ? theme.currentColor : theme.textColor);
    if (local?.color == null && bg != null && ink.isDark == fill.isDark) {
      ink = fill.isDark ? theme.white : theme.black;
    }
    final surface = Style(
      width: '100%',
      color: ink,
      iconColor: ink,
      clipBehavior: .antiAlias,
      vars: {Tokens.currentColor: ink, if (bg != null) Tokens.currentBgColor: fill},
      cursor: active ? SystemMouseCursors.click : null,
      userSelect: active ? .none : null,
      onFocusVisible: active ? .new(outline: .new(outlineColor: theme.primary, outlineWidth: 2)) : null,
    ).merge(face).merge(local);
    final card = Card(
      inheritTheme: false,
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
              style: const .new(width: '100%'),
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
    return Div(
      semantics: .new(
        button: interactive ? true : null,
        enabled: interactive ? !blocked : null,
        blockUserActions: blocked,
        onTap: interactive && !blocked ? Button.wrapSemantics(onTap: tap).properties.onTap : null,
      ),
      child: ExcludeFocus(
        excluding: blocked,
        child: AbsorbPointer(
          absorbing: blocked,
          child: interactive && disabled != true ? card.withRipple(opacity: context.useM3 ? null : .12) : card,
        ),
      ),
    );
  }
}
