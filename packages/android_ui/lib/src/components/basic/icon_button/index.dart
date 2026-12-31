import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show IconButtonState;
import 'package:el_annotation/el_annotation.dart' show $absent, ElModelGenerator;

import '../../../commons/contrast.dart';
import '../../../commons/ripple/index.dart';
import '../../feedback/tooltip/index.dart' show AndroidTooltip;

part 'm2.dart';
part 'm3.dart';
part 'theme.dart';
part 'index.g.dart';

/// Material 图标按钮。M2 和 M3 共用 48×48 的默认热区和居中波纹。
class AndroidIconButtonState extends IconButtonState {
  @override
  AndroidIconButtonThemeData get themeData => context.iconButtonTheme(super.themeData);

  // 波纹和加载环都要使用图标所在区域的合成底色。
  Color? _fill;
  ({Color ring, Color wave})? _busy;

  @override
  Style buildDefaultStyle() {
    final base = super.buildDefaultStyle();
    final state = Div.of(context);
    final theme = base.resolveEnvironment(context, disabled: disabled);
    final local = widget.style?.resolveEnvironment(context, disabled: disabled);
    // 顶栏可直接指定按钮表面；卡片通过当前区域传递合成色。未知底色时不擅自套用页面配色。
    final background =
        (local?.vars?[Tokens.currentBgColor] ?? theme.vars?[Tokens.currentBgColor]) as Color? ??
        state.getVar<Color>(Tokens.currentBgColor);
    final own = local?.bgColor ?? theme.bgColor;
    final hasFill = own != null && own.a > 0;
    final fill = hasFill ? Color.alphaBlend(own, background ?? state.currentBgColor) : background;
    _fill = fill;
    final foreground = (local?.vars?[Tokens.currentColor] ?? theme.vars?[Tokens.currentColor]) as Color?;
    final iconColor = local?.iconColor ?? theme.iconColor;
    final textColor = local?.color ?? theme.color;
    final opacity = local?.opacity ?? theme.opacity;
    var color = widget.type == null ? null : state.getColor(widget.type!);
    if (fill != null && iconColor == null) {
      // 仅在按钮自己换底时重新判断继承色；没有局部底色的普通图标继续沿用祖先样式。
      if (hasFill && textColor == null) color ??= foreground ?? state.currentColor;
      if (color != null) color = AndroidContrast.readableInk(color, fill);
    }
    if (widget.loading) {
      final ink = iconColor ?? color ?? foreground ?? state.currentColor;
      _busy = AndroidContrast.loadingColors(
        ink.withValues(alpha: ink.a * .38),
        fill ?? state.currentBgColor,
        explicit: iconColor ?? textColor ?? (opacity == null ? null : ink),
      );
    } else {
      _busy = null;
    }
    return Style(
      color: color,
      iconColor: color,
      vars: color == null ? null : {Tokens.currentColor: color},
      // 加载时只调整进度环，不重复叠加禁用透明度。
      onDisabled: .new(opacity: widget.loading ? opacity ?? 1 : .38, cursor: SystemMouseCursors.forbidden),
    ).merge(base);
  }

  @override
  Widget buildButton() {
    final m3 = context.useM3;
    final local = style.resolveEnvironment(context, disabled: disabled);
    final ink = local.iconColor ?? local.vars?[Tokens.currentColor] as Color?;
    final fill = _fill;
    final busy = _busy;
    final theme = themeData;
    final icon = buildIcon();
    final event = Button.wrapEvent(event: widget.event, onTap: widget.onTap);
    return Div(
      style: style,
      event: event,
      semantics: buildSemantics(event),
      disabled: disabled,
      child: Builder(builder: (context) => m3 ? _m3Face(context, ink, icon) : _buildFace(context, ink, icon)),
    ).withRipple(
      center: true,
      radius: theme.rippleRadius,
      hoverRadius: theme.hoverRadius,
      color: busy?.wave ?? ink,
      followColor: widget.loading,
      opacity: m3 || fill == null || disabled ? null : _pressOpacity(ink ?? Div.of(context).currentColor, fill),
      foreground: busy == null
          ? null
          : Progress.circle(
              strokeWidth: 2,
              color: busy.ring,
              style: .new(width: local.iconSize, height: local.iconSize),
            ),
    );
  }

  @override
  Widget buildTooltip(String message, Widget child) => AndroidTooltip(message: message, child: child);
}
