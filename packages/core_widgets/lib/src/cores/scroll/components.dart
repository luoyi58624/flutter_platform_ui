import '../../../flutter_widgets.dart';
import '../component/components.dart';
import 'refresh/android.dart';
import 'refresh/ios.dart';
import 'refresh/refresher.dart';
import 'scroll.dart' show Scroll;
import 'scrollbar/android.dart';
import 'scrollbar/desktop.dart';
import 'scrollbar/ios.dart';
import 'scrollbar/scrollbar.dart';

/// 仅启用平台滚动条和下拉刷新器的组件预设，不提供选区外观。
///
/// 可直接注入子树，也可由上层组件库继承。未注入时 [Components] 仍不启用任何反馈。
class ScrollComponents extends Components {
  const ScrollComponents();

  @override
  ScrollbarBuilder? get scrollbarBuilder => _scrollbar;

  @override
  RefresherBuilder? get refresherBuilder => _refresher;

  /// 滚动条在宿主构建 Scrollable 之前解析，不能向上误取嵌套列表的外层行为。
  static Scrollbar _scrollbar(BuildContext context) {
    final host = context.widget;
    final local = host is Scroll ? host.scrollBehavior : null;
    final behavior = local ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidScrollbar(),
      .iOS => const IosScrollbar(),
      .windows || .macOS || .linux => const DesktopScrollbar(),
    };
  }

  /// 刷新器在视口内解析，此时可以直接读取当前列表的滚动行为。
  static Refresher _refresher(BuildContext context) {
    final behavior = Scrollable.maybeOf(context)?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      .iOS || .windows || .macOS || .linux => const IosRefresher(),
    };
  }
}
