import 'package:core_widgets/cores.dart';

import '../scroll/refresh/android.dart';
import '../scroll/refresh/ios.dart';
import '../scroll/scrollbar.dart';
import '../selection/handles/index.dart';
import '../selection/magnifier/index.dart';
import '../selection/menus.dart';

/// Material 2 为内核提供的可选组件。继承后覆写单项即可替换实现或返回 null 关闭。
///
/// 可直接传给 [ComponentProvider.components]，不需要任何全局初始化。
class M2Components extends Components {
  const M2Components();

  @override
  SelectionMenuBuilder? get contextMenuBuilder => MaterialSelectionMenus.contextMenu;

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder => MaterialSelectionMenus.toolbar;

  @override
  SelectionHandleStyle? get selectionHandleStyle => SelectionHandle.defaultStyle;

  @override
  MagnifierStyle? get magnifierStyle => Magnifier.defaultStyle;

  @override
  ScrollbarBuilder? get scrollbarBuilder => _scrollbar;

  @override
  RefresherBuilder? get refresherBuilder => _refresher;

  /// 桌面悬停加宽；Android 只提示滚动进度，iOS 可拖动但不拦截轨道上的正文。
  static Scrollbar _scrollbar(BuildContext context) {
    // 此时宿主尚未构建 Scrollable，向上查找会误用外层嵌套列表的行为。
    final host = context.widget;
    final local = host is Scroll ? host.scrollBehavior : null;
    final behavior = local ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const M2Scrollbar(thickness: 4, radius: 0, interactive: false),
      .iOS => const M2Scrollbar(
        thickness: 3,
        activeThickness: 8,
        minThumbLength: 36,
        mainAxisMargin: 3,
        crossAxisMargin: 3,
        trackTap: .none,
        fadeDelay: Duration(milliseconds: 1200),
      ),
      _ => const M2Scrollbar(activeThickness: 8),
    };
  }

  /// 刷新器在视口中构建，优先使用当前列表指定的滚动平台。
  static Refresher _refresher(BuildContext context) {
    final behavior = Scrollable.maybeOf(context)?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      _ => const IosRefresher(),
    };
  }
}
