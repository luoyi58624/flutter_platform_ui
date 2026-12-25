import '../../../flutter_widgets.dart';
import 'refresh/android.dart';
import 'refresh/ios.dart';
import 'refresh/refresher.dart';
import 'scroll.dart' show Scroll;
import 'scrollbar/android.dart';
import 'scrollbar/desktop.dart';
import 'scrollbar/ios.dart';
import 'scrollbar/scrollbar.dart';

/// 核心组件预设使用的滚动策略，按当前列表的滚动行为选择平台实现。
abstract final class ScrollDefaults {
  /// 滚动条在宿主构建 Scrollable 之前解析，不能向上误取嵌套列表的外层行为。
  static Scrollbar scrollbar(BuildContext context) {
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
  static Refresher refresher(BuildContext context) {
    final behavior = Scrollable.maybeOf(context)?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      .iOS || .windows || .macOS || .linux => const IosRefresher(),
    };
  }
}
