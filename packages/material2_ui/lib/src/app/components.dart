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

  static Scrollbar _scrollbar(BuildContext context) => const M2Scrollbar();

  /// 刷新器在视口中构建，优先使用当前列表指定的滚动平台。
  static Refresher _refresher(BuildContext context) {
    final behavior = Scrollable.maybeOf(context)?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      _ => const IosRefresher(),
    };
  }
}
