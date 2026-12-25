import '../../../flutter_widgets.dart';
import '../scroll/components.dart' show ScrollDefaults;
import '../scroll/refresh/refresher.dart';
import '../scroll/scrollbar/scrollbar.dart';
import '../selection/feedback/handle_style.dart';
import '../selection/feedback/magnifier_style.dart';
import '../selection/feedback/menu_state.dart';

/// 内核默认提供平台滚动条和下拉刷新器，不提供选区外观。
///
/// 继承后可单独替换任一实现，覆写为 null 即关闭该项，不会回退到外层预设。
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

  /// 滚动容器未显式指定滚动条时，默认按当前平台选择外观和交互。
  ScrollbarBuilder? get scrollbarBuilder => ScrollDefaults.scrollbar;

  /// 列表提供 onRefresh 且未显式指定刷新器时，默认使用当前平台的刷新器。
  RefresherBuilder? get refresherBuilder => ScrollDefaults.refresher;
}
