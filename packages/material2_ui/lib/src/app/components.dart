import 'package:core_widgets/cores.dart';

import '../selection/handles/index.dart';
import '../selection/magnifier/index.dart';
import '../selection/menus.dart';

/// Material 2 为内核提供的可选组件。继承后覆写单项即可替换实现或返回 null 关闭。
///
/// 复用核心的 [ScrollComponents]，并为选区提供菜单、句柄和放大镜。
class M2Components extends ScrollComponents {
  const M2Components();

  @override
  SelectionMenuBuilder? get contextMenuBuilder => MaterialSelectionMenus.contextMenu;

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => MaterialSelectionMenus.toolbar;

  @override
  SelectionHandleStyle? get selectionHandleStyle => SelectionHandle.defaultStyle;

  @override
  MagnifierStyle? get magnifierStyle => Magnifier.defaultStyle;
}

/// 保留原有的 Material 2 构造入口，外观和交互由核心的 [ThemedScrollbar] 实现。
typedef M2Scrollbar = ThemedScrollbar;
