import 'package:core_widgets/base_widgets.dart' show MenuItem, MenuStyle;
import 'package:core_widgets/cores.dart';

import '../../theme/token.dart';
import 'shared.dart';

part 'desktop.dart';
part 'mobile.dart';

/// 成品菜单预设；基础组件仅接收解析后的实例参数。
abstract final class MaterialMenuStyle {
  /// 键盘和鼠标菜单。
  static const desktop = _DesktopStyle.preset;

  /// 支持滑选和收纳的触屏菜单。
  static const mobile = _MobileStyle.preset;

  /// 在面板内读取局部变量；实例显式传入的行样式优先。
  static Style? itemStyle(BuildContext context, MenuItem item) =>
      item.isDivider ? Style(bgColor: Div.of(context).dividerColor) : null;

  /// 局部样式按字段覆盖平台默认值。
  static MenuStyle resolve([MenuStyle? style]) => (PlatformFamily.current == .desktop ? desktop : mobile).merge(style);
}
