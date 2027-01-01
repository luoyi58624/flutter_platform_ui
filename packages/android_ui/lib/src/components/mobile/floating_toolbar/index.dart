import 'package:android_ui/src/core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;

import '../../../commons/ripple/index.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// 原生 Android 支持按住滑选。桌面和 Web 上锚定更多面板，外部点击仍可操作正文。
class AndroidFloatingToolbarState extends FloatingToolbarState {
  @override
  bool get touchSelection => !kIsWeb && defaultTargetPlatform == .android;

  @override
  (Style, Style, MenuStyle) buildDefaultStyle() {
    final (local, actionStyle, _) = super.buildDefaultStyle();
    final vars = Div.of(context);
    final dark = vars.isDark;
    final m3 = context.useM3;
    final surface = (m3 ? _m3Surface(vars) : _m2Surface(vars)).merge(local).resolveEnvironment(context);
    final ink = surface.color ?? vars.textColor;
    final (color, hover, press) = m3
        ? (ink, .08, .10)
        : dark
        ? (white, 20 / 255, 36 / 255)
        : (black, 15 / 255, 26 / 255);
    final feedback = AndroidRippleExt.feedback(color, hoverOpacity: hover, pressOpacity: press);
    final action = feedback
        .copyWith(
          fontSize: surface.fontSize,
          fontWeight: surface.fontWeight,
          color: surface.color,
          iconColor: surface.iconColor,
          onDisabled: const Style(opacity: .36),
        )
        .merge(actionStyle)
        .resolveEnvironment(context);
    final bg = Color.alphaBlend(surface.bgColor!, vars.currentBgColor);
    final panel = surface.copyWith(
      vars: {...?surface.vars, Tokens.currentColor: action.color ?? ink, Tokens.currentBgColor: bg},
    );
    final menu = PlatformMenuStyle.mobile.copyWith(
      style: panel.merge(
        Style(
          minWidth: 156,
          maxWidth: 210,
          padding: .symmetric(vertical: m3 ? 8 : 4),
          borderRadius: m3 ? .circular(4) : null,
        ),
      ),
      itemStyle: Style(
        minHeight: m3 ? 48 : 42,
        padding: .symmetric(horizontal: m3 ? 16 : 12),
        alignment: AlignmentDirectional.centerStart,
        fontSize: action.fontSize,
        fontWeight: action.fontWeight,
        color: action.color,
        iconColor: action.iconColor,
        onHover: action.onHover,
        onTap: action.onTap,
        onDisabled: action.onDisabled,
      ),
    );
    return (panel, action, menu);
  }
}
