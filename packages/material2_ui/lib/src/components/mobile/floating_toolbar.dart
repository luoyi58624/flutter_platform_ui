import 'package:material2_ui/src/core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;

import '../../commons/ripple.dart';
import '../../commons/shadow.dart';
import '../../theme.dart';

/// Material 2 选区工具条。只提供外观与平台策略，命令、选区和浮层均由基础组件管理。
class const M2FloatingToolbar({
  super.key,
  required final List<MenuItem> items,

  /// 宿主计算的上/下方定位结果，决定更多菜单的首选展开侧。
  final bool isAbove = true,

  /// 外壳局部样式，优先于祖先以 M2FloatingToolbar 为键提供的 Style。
  final Style? style,

  /// 按钮局部样式，文字测量、主栏和更多菜单使用一致的字号及字重。
  final Style? actionStyle,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, (context) {
    final vars = Div.of(context);
    final dark = vars.isDark;
    final ink = dark ? Color(0xffe8eaed) : Color(0xff222222);
    final local = vars.getVar<Style>(M2FloatingToolbar)?.merge(style) ?? style;
    final surface = Style(
      bgColor: Color(0xeafdfdfd),
      onDark: Style(bgColor: Color(0xe82c2c2c)),
      borderRadius: .circular(10),
      clipBehavior: .antiAlias,
      backdropFilter: Filter(blur: 13),
      boxShadow: M2Shadow.menu,
      fontSize: 14,
      fontWeight: .w600,
      color: ink,
      iconColor: ink,
    ).merge(local).resolveEnvironment(context);
    final action =
        Style(
              fontSize: surface.fontSize,
              fontWeight: surface.fontWeight,
              color: surface.color,
              iconColor: surface.iconColor,
              onDisabled: Style(opacity: .36),
            )
            .merge(
              M2RippleExt.feedback(
                dark ? vars.white : vars.black,
                hoverOpacity: dark ? 20 / 255 : 15 / 255,
                pressOpacity: dark ? 36 / 255 : 26 / 255,
              ),
            )
            .merge(actionStyle)
            .resolveEnvironment(context);
    final bg = Color.alphaBlend(surface.bgColor!, vars.currentBgColor);
    final panel = surface.copyWith(
      vars: {...?surface.vars, Tokens.currentColor: action.color ?? ink, Tokens.currentBgColor: bg},
    );
    return FloatingToolbar(
      items: items,
      isAbove: isAbove,
      style: panel,
      actionStyle: action,
      interaction: !kIsWeb && defaultTargetPlatform == .android ? .touch : .anchored,
      overflowStyle: PlatformMenuStyle.mobile.copyWith(
        style: panel.merge(Style(minWidth: 156, maxWidth: 210, padding: .symmetric(vertical: 4))),
        itemStyle: Style(
          minHeight: 42,
          padding: .symmetric(horizontal: 12),
          alignment: AlignmentDirectional.centerStart,
          fontSize: action.fontSize,
          fontWeight: action.fontWeight,
          color: action.color,
          iconColor: action.iconColor,
          onHover: action.onHover,
          onTap: action.onTap,
          onDisabled: Style(opacity: .36).merge(action.onDisabled),
        ),
      ),
    );
  });
}
