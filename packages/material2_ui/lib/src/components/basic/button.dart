import 'package:material2_ui/src/core.dart';

import '../../commons/contrast.dart';
import '../../commons/ripple.dart';
import '../../commons/shadow.dart';

/// Material 2 按钮。外观和波纹由本组件提供，交互、焦点与语义由 [Button] 处理。
class const M2Button({
  super.key,

  /// 实心按钮按背景明暗取字色，文字和描边按钮直接使用语义色。
  final ThemeType? type,
  final ComponentVariant variant = .base,
  final Style? style,
  final Event? event,

  /// 点击简写，显式 [Event.onTap] 优先。
  final EventHandler<TapEventDetails>? onTap,
  final bool disabled = false,

  /// 保留内容尺寸和读屏名称，显示进度环并阻止重复激活。
  final bool loading = false,
  final bool block = false,

  /// 仅扩大点击和读屏区域，不拉高背景与波纹。例如弹窗操作使用 48。
  final double? minTapHeight,
  final bool autofocus = false,
  final FocusNode? focusNode,
  final String? semanticLabel,
  final Object? child,
}) extends StatelessWidget {
  this : assert(minTapHeight == null || minTapHeight >= 0 && minTapHeight < double.infinity);

  @override
  Widget build(BuildContext context) {
    final surface = _surface(context).merge(style);
    final busy = loading ? _loadingColors(context, surface) : null;
    final value = child;
    final content = value is IconData ? Icon(value) : value;
    final height = minTapHeight;
    final controller = height == null ? null : M2RippleController();
    Widget decorate(Div view) => view.withRipple(
      controller: controller,
      color: busy?.wave,
      followColor: loading,
      foreground: busy == null
          ? null
          : Progress.circle(strokeWidth: 2, color: busy.ring, style: const .new(width: 23, height: 23)),
    );
    final face = Div(style: loading ? const .new(opacity: 0) : null, child: content);
    final button = Button(
      inheritTheme: false,
      event: event,
      onTap: onTap,
      disabled: disabled || loading,
      block: height == null && block,
      autofocus: autofocus,
      focusNode: focusNode,
      semanticLabel: semanticLabel,
      style: height == null
          ? surface
          : .new(
              minHeight: height,
              cursor: surface.cursor,
              userSelect: surface.userSelect,
              onDisabled: .new(cursor: surface.onDisabled?.cursor),
            ),
      child: height == null
          ? face
          : Builder(
              builder: (context) {
                final host = Div.of(context);
                // 只跟随热区的状态，避免内层 onFocusVisible 多出一个 Tab 停靠点。
                return decorate(
                  Div(
                    disabled: disabled || loading,
                    style: surface
                        .copyWith(onFocus: null, onFocusVisible: null, onTap: null)
                        .merge(host.hasHover ? surface.onHover : null)
                        .merge(host.hasFocus ? surface.onFocus : null)
                        .merge(host.hasFocusVisible ? surface.onFocusVisible : null)
                        .merge(host.hasTap ? surface.onTap : null),
                    child: face,
                  ),
                );
              },
            ),
    );
    return controller == null ? decorate(button) : Div(event: controller.event, child: button);
  }

  /// 加载中仍需识别进度。只调整圆环，不改变禁用文字、图标或普通按钮的热路径。
  ({Color ring, Color wave}) _loadingColors(BuildContext context, Style surface) {
    final custom = style?.resolveEnvironment(context, disabled: true).iconColor;
    final disabled = surface.resolveEnvironment(context, disabled: true);
    final bg = Color.alphaBlend(disabled.bgColor!, Div.of(context).currentBgColor);
    return M2Contrast.loadingColors(disabled.iconColor!, bg, explicit: custom);
  }

  /// 组合 Material 2 的尺寸、变体与状态样式，布局模式由 Button 决定。
  Style _surface(BuildContext context) {
    final vars = Div.of(context);
    final theme = vars.getVar<ButtonThemeData>(Tokens.button)!;
    final raised = variant == .base;
    final text = variant == .text;
    final outlined = variant == .outline;
    final filled = raised || variant == .flat;
    final type = this.type;
    final brand = type == null ? vars.currentColor : vars.getThemeColor(type);
    const transparent = Color(0x00000000);
    final fill = type == null ? theme.bgColor! : brand;
    final bgColor = style?.bgColor ?? (filled ? fill : transparent);
    final foreground = style?.color ?? (filled ? (bgColor.isDark ? vars.white : vars.black) : brand);

    final disabledBackground = theme.disabledBgColor;
    final disabledColor = theme.disabledColor;
    final disabledForeground = text ? disabledColor.withValues(alpha: .5) : disabledColor;

    final disabledStyle = Style(
      opacity: loading ? style?.opacity ?? 1 : 1,
      cursor: loading ? SystemMouseCursors.basic : SystemMouseCursors.forbidden,
      color: disabledForeground,
      iconColor: disabledForeground,
      vars: {Tokens.currentColor: disabledForeground},
      bgColor: text ? transparent : disabledBackground,
      // 空列表清除基础阴影，null 会保留基础样式。
      boxShadow: const [],
      border: outlined ? Border.all(borderWidth: theme.borderWidth, borderColor: disabledBackground) : null,
    );
    return Style(
      // 分离热区时由内层外观决定宽度；显式尺寸仍由调用方覆盖。
      width: minTapHeight != null && block ? '100%' : null,
      alignment: minTapHeight == null ? null : .center,
      widthFactor: minTapHeight != null && !block ? 1 : null,
      heightFactor: minTapHeight == null ? null : 1,
      clipBehavior: .antiAlias,
      minHeight: style?.height == null ? theme.heightFor(block: block) : null,
      minWidth: style?.width == null ? 64 : null,
      padding: const .symmetric(horizontal: 16),
      borderRadius: .circular(theme.rounded!),
      fontSize: theme.fontSize,
      fontWeight: .w500,
      iconSize: theme.iconSize ?? 16,
      userSelect: .none,
      boxShadow: raised ? M2Shadow.button : const [],
      color: foreground,
      iconColor: foreground,
      vars: {Tokens.currentColor: foreground},
      bgColor: bgColor,
      border: outlined
          ? Border.all(borderWidth: theme.borderWidth, borderColor: theme.borderColor ?? foreground)
          : null,
      cursor: SystemMouseCursors.click,
      onHover: raised ? const .new(boxShadow: M2Shadow.buttonHover) : null,
      onTap: raised ? const .new(boxShadow: M2Shadow.buttonPressed) : null,
      onDisabled: disabledStyle,
      onFocusVisible: .new(
        boxShadow: raised ? M2Shadow.buttonHover : null,
        outline: .new(outlineColor: filled ? brand : foreground, outlineWidth: 2, outlineOffset: 1),
      ),
      // 圆环出现时同步切换底色，避免明暗底色过渡中间帧与圆环同色。按压波纹独立淡出。
      transition: loading ? const [] : const [.all()],
    );
  }
}

/// 仅供 M2 内部使用。禁用色跟随按钮主题底色，不受所在卡片或单个按钮语义色影响。
extension M2ButtonColors on ButtonThemeData {
  // 浅色 #eee 对应 #e0e0e0 / #a6a6a6，暗色 #414141 对应 #3b3b3b / #8a8a8a。
  Color get disabledBgColor => bgColor!.darken(bgColor!.isDark ? 10 : 6);
  Color get disabledColor => bgColor!.deepen(30.25, darkScale: 38.4);
}
