import '../../../flutter_widgets.dart';
import '../magnifier/index.dart';
import '../scroll/index.dart';
import '../selection/feedback/menu_state.dart';
import '../selection/feedback/menus.dart';
import '../selection_handle/index.dart';

/// 内核提供的选区和滚动组件。无需安装上层组件库即可使用。
///
/// 继承后可单独替换任一实现，覆写为 null 即关闭该项，不会回退到外层预设。
/// 实例不持有会话、滚动位置或动画状态，可在整个子树复用。
@immutable
class Components {
  const Components();

  /// 文档和编辑器的右键菜单；覆写为 null 时不拦截外层菜单。
  SelectionMenuBuilder? get contextMenuBuilder => SelectionMenus.contextMenu;

  /// 触屏选区工具栏。
  SelectionMenuBuilder? get floatingToolbarBuilder => SelectionMenus.toolbar;

  /// 选区和独立 [SelectionHandle] 共用的句柄样式。移动端默认启用，覆写为 null 可关闭。
  SelectionHandleStyle? get selectionHandleStyle => SelectionHandle.defaultStyle;

  /// 选区和独立 [Magnifier] 共用的镜框。移动端默认启用，覆写为 null 可关闭。
  MagnifierStyle? get magnifierStyle => Magnifier.defaultStyle;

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
