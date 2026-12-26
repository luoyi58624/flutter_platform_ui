import 'package:core_widgets/cores.dart';

import '../selection/menus.dart';

/// 沿用核心滚动预设，默认使用 [M2SelectionStyle]。
class M2Components extends Components {
  const M2Components({super.selectionStyle = const M2SelectionStyle()});
}

/// 只为选区工具栏补充分享、打开链接和系统文本处理，其他样式沿用核心预设。
class M2SelectionStyle extends SelectionStyle {
  const M2SelectionStyle();

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => MaterialSelectionMenus.toolbar;
}

/// 兼容原有的 Material 2 句柄样式名称。
typedef MaterialSelectionHandleStyle = SelectionHandleStyle;

/// 保留原有的 Material 2 构造入口，外观和交互由核心的 [ThemedScrollbar] 实现。
typedef M2Scrollbar = ThemedScrollbar;
