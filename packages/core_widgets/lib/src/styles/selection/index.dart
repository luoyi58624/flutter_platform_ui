import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../../../flutter_widgets.dart';
import '../../cores/selection_handle/index.dart' show SelectionHandle;
import 'handle/index.dart' show SelectionHandleStyle;
import 'magnifier/index.dart';
import 'menu_state.dart';
import 'menus.dart';

/// 文档和编辑器共用的选区样式。覆写单项即可定制，返回 null 时关闭相应控件。
@immutable
class SelectionStyle {
  const SelectionStyle();

  /// 选区和独立 [SelectionHandle] 共用的句柄样式，桌面端默认不显示。
  SelectionHandleStyle? get handleStyle => SelectionHandle.defaultStyle;

  /// 选区用这个尺寸计算边界和句柄遮挡，再把它传给 [magnifierBuilder]。
  Size get magnifierSize => defaultTargetPlatform == TargetPlatform.iOS ? const Size(80, 47.5) : const Size(100, 48);

  /// 镜框只负责绘制，采样位置和进退场动画由选区宿主计算。
  SelectionMagnifierBuilder? get magnifierBuilder => switch (defaultTargetPlatform) {
    .android || .fuchsia => buildAndroidMagnifier,
    .iOS => buildIosMagnifier,
    .windows || .macOS || .linux => null,
  };

  /// 右键菜单。返回 null 时不拦截外层菜单。
  SelectionMenuBuilder? get contextMenuBuilder => SelectionMenus.contextMenu;

  /// 触屏选区工具栏。
  SelectionMenuBuilder? get floatingToolbarBuilder => SelectionMenus.toolbar;
}
