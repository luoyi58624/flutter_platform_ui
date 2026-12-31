import 'package:android_ui/src/core.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;

import '../../../commons/ripple/index.dart';
import '../../../commons/shadow.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 选区工具条。只提供外观与平台策略，命令、选区和浮层均由基础组件管理。
class const AndroidFloatingToolbar({
  super.key,
  required final List<MenuItem> items,

  /// 宿主计算的上/下方定位结果，决定更多菜单的首选展开侧。
  final bool isAbove = true,

  /// 外壳局部样式，优先于祖先以 [Tokens.floatingToolbar] 为键提供的 Style。
  final Style? style,

  /// 按钮局部样式，文字测量、主栏和更多菜单使用一致的字号及字重。
  final Style? actionStyle,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final dark = vars.isDark;
    final m3 = context.useM3;
    final local = vars.getStyle(Tokens.floatingToolbar, style);
    final surface = (m3 ? _m3Surface(vars) : _m2Surface(vars)).merge(local).resolveEnvironment(context);
    final ink = surface.color ?? vars.textColor;
    final action =
        Style(
              fontSize: surface.fontSize,
              fontWeight: surface.fontWeight,
              color: surface.color,
              iconColor: surface.iconColor,
              onDisabled: .new(opacity: .36),
            )
            .merge(
              AndroidRippleExt.feedback(
                m3
                    ? ink
                    : dark
                    ? vars.white
                    : vars.black,
                hoverOpacity: m3
                    ? .08
                    : dark
                    ? 20 / 255
                    : 15 / 255,
                pressOpacity: m3
                    ? .10
                    : dark
                    ? 36 / 255
                    : 26 / 255,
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
          onDisabled: Style(opacity: .36).merge(action.onDisabled),
        ),
      ),
    );
  }
}
