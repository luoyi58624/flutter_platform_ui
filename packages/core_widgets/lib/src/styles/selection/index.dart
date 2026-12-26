import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../../flutter_widgets.dart';
import 'handle/index.dart';
import 'magnifier/index.dart';
import 'menu_state.dart';
import 'menus.dart';

/// 文档和编辑器共用的选区样式。覆写单项即可定制，返回 null 时关闭相应控件。
@immutable
class SelectionStyle {
  const SelectionStyle();

  // 平台只决定触摸反馈的外观，是否显示由本次选择手势决定。
  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;

  /// 句柄的图形、尺寸和锚点。拖动和触摸热区由选区宿主处理。
  SelectionHandleBuilder? get handleBuilder => _ios ? buildIosHandle : buildAndroidHandle;

  /// 选区用这个尺寸计算边界和句柄遮挡，再把它传给 [magnifierBuilder]。
  Size get magnifierSize => _ios ? const Size(80, 47.5) : const Size(100, 48);

  /// 镜框只负责绘制，采样位置和进退场动画由选区宿主计算。
  SelectionMagnifierBuilder? get magnifierBuilder => _ios ? buildIosMagnifier : buildAndroidMagnifier;

  /// 右键菜单。返回 null 时不拦截外层菜单。
  SelectionMenuBuilder? get contextMenuBuilder => SelectionMenus.contextMenu;

  /// 触屏选区工具栏。
  SelectionMenuBuilder? get floatingToolbarBuilder => SelectionMenus.toolbar;
}
