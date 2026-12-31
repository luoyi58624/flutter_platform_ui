import 'package:core_widgets/cores.dart';
import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../base_widgets/app/index.dart' show TokenExt;
import '../menu.dart';
import '../style/box_shadow.dart';
import '../style/style.dart';
import 'shared.dart';

part 'desktop.dart';
part 'mobile.dart';

/// 桌面菜单、触屏菜单与选区工具栏共用的平台样式。
abstract final class PlatformMenuStyle {
  /// 键盘和鼠标菜单。
  static const desktop = _DesktopStyle.preset;

  /// 支持滑选和收纳的触屏菜单。
  static const mobile = _MobileStyle.preset;

  /// 在面板内读取局部变量；实例显式传入的行样式优先。
  static Style? itemStyle(BuildContext context, MenuItem item) =>
      item.isDivider ? Style(bgColor: Div.of(context).dividerColor) : null;

  /// 局部样式按字段覆盖平台默认值。
  static MenuStyle resolve([MenuStyle? style]) => (defaultTargetPlatform.isDesktop ? desktop : mobile).merge(style);
}
