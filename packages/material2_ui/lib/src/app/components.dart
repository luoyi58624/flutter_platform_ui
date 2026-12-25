import 'package:core_widgets/cores.dart';

import '../selection/menus.dart';

/// Material 2 为内核提供的可选组件。继承后覆写单项即可替换实现或返回 null 关闭。
///
/// 沿用 [Components] 的选区外观和滚动预设，为选区补充平台操作。
class M2Components extends Components {
  const M2Components();

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => MaterialSelectionMenus.toolbar;
}

/// 兼容原有的 Material 2 句柄样式名称。
typedef MaterialSelectionHandleStyle = SelectionHandleStyle;

/// 兼容原有的 Material 2 放大镜样式名称。
typedef MaterialMagnifierStyle = MagnifierStyle;

/// 保留原有的 Material 2 构造入口，外观和交互由核心的 [ThemedScrollbar] 实现。
typedef M2Scrollbar = ThemedScrollbar;
