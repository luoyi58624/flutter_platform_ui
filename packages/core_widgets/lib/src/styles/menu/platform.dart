import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, internal;

import '../../components/app/index.dart' show TokenExt;
import '../menu.dart';
import '../style/box_shadow.dart';
import '../style/style.dart';
import 'shared.dart';

part 'desktop.dart';
part 'mobile.dart';

/// 桌面菜单、触屏菜单与选区工具栏共用的平台样式。
abstract final class PlatformMenuStyle {
  /// 键盘和鼠标菜单。
  static final MenuStyle desktop = SystemMenuStyle(_DesktopStyle.preset);

  /// 支持滑选和收纳的触屏菜单。
  static final MenuStyle mobile = SystemMenuStyle(_MobileStyle.preset);

  /// 在面板内读取局部变量；实例显式传入的行样式优先。
  static Style? itemStyle(BuildContext context, MenuItem item) =>
      item.isDivider ? Style(bgColor: Div.of(context).dividerColor) : null;

  /// 局部样式按字段覆盖平台默认值。
  static MenuStyle resolve([MenuStyle? style]) => (defaultTargetPlatform.isDesktop ? desktop : mobile).merge(style);
}

/// 选区和工具栏已经交付完整的系统面板，不再叠加应用的品牌行、勾选标记或波纹。
@internal
class SystemMenuStyle extends MenuStyle {
  SystemMenuStyle(MenuStyle style)
    : super(
        style: style.style,
        itemStyle: style.itemStyle,
        dividerStyle: style.dividerStyle,
        groupStyle: style.groupStyle,
        leadingStyle: style.leadingStyle,
        trailingStyle: style.trailingStyle,
        shortcutStyle: style.shortcutStyle,
        leadingGap: style.leadingGap,
        shortcutGap: style.shortcutGap,
        trailingGap: style.trailingGap,
        minShortcutWidth: style.minShortcutWidth,
        leadingPolicy: style.leadingPolicy,
        trailingPolicy: style.trailingPolicy,
        shortcutPolicy: style.shortcutPolicy,
        submenuOffset: style.submenuOffset,
        submenuIcon: style.submenuIcon,
        selectedIcon: style.selectedIcon,
        checkIndicator: style.checkIndicator,
      );

  @override
  MenuStyle merge(MenuStyle? other) => other == null ? this : SystemMenuStyle(super.merge(other));
}
