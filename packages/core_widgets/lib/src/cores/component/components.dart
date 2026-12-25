import '../../../flutter_widgets.dart';
import '../scroll/refresh/refresher.dart';
import '../scroll/scrollbar/scrollbar.dart';
import '../selection/feedback/handle_style.dart';
import '../selection/feedback/magnifier_style.dart';
import '../selection/feedback/menu_state.dart';

/// 可选的组件实现。覆写需要的成员即可，null 表示不启用这一项。
///
/// 实例不持有会话、滚动位置或动画状态，可在整个子树复用。
@immutable
class Components {
  const Components();

  /// 文档和编辑器的右键菜单；缺省时不拦截外层菜单。
  SelectionMenuBuilder? get contextMenuBuilder => null;

  /// 触屏选区工具栏。
  SelectionMenuBuilder? get floatingToolbarBuilder => null;

  /// 选区及光标句柄；缺省时不影响选中和复制。
  SelectionHandleStyle? get selectionHandleStyle => null;

  /// 拖选放大镜的外观。
  MagnifierStyle? get magnifierStyle => null;

  /// 滚动容器没有显式设置滚动条时使用的实现。
  ScrollbarBuilder? get scrollbarBuilder => null;

  /// 仅在列表提供 onRefresh 且未显式指定刷新器时使用。
  RefresherBuilder? get refresherBuilder => null;
}
