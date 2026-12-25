import '../../../flutter_widgets.dart';
import '../scroll/index.dart';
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

  /// 列表未指定滚动条时，按当前滚动行为的平台选择默认滚动条。
  ScrollbarBuilder? get scrollbarBuilder => (context) {
    // 此时本层 Scrollable 尚未构建，向上查找会拿到外层列表的行为。
    final host = context.widget;
    final behavior = (host is Scroll ? host.scrollBehavior : null) ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidScrollbar(),
      .iOS => const IosScrollbar(),
      _ => const DesktopScrollbar(),
    };
  };

  /// 列表未指定刷新器时，按当前滚动行为的平台选择默认指示器。
  RefresherBuilder? get refresherBuilder => (context) {
    final behavior = Scrollable.maybeOf(context)?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      _ => const IosRefresher(),
    };
  };
}
