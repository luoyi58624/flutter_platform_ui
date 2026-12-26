import '../../../flutter_widgets.dart';
import '../../styles/selection/index.dart';
import '../../styles/style/style.dart' show Style;
import '../icon/icons.dart' show PlatformIcons;
import '../scroll/index.dart';
import 'token.dart' show TokenExt;

/// 内核提供的根样式、平台图标、选区和滚动预设。无需安装上层组件库即可使用。
///
/// 继承后覆写 [selectionStyle]、[scrollbarBuilder] 或 [refresherBuilder]，分别定制选区、滚动条和刷新器。
/// 实例不持有会话、滚动位置或动画状态，可在整个子树复用。
@immutable
class Components {
  const Components({this.selectionStyle = const SelectionStyle()});

  /// 根样式。覆写时可用 `super.style.merge(...)` 保留默认变量和暗色覆盖。
  Style get style => const Style(
    vars: TokenExt.lightColors,
    onDark: Style(vars: TokenExt.darkColors),
  );

  /// 默认跟随目标平台。覆写可固定图标集，返回 null 则不提供预设图标。
  PlatformIcons? get icons => PlatformIcons.current;

  /// 当前子树的选区样式。各项均以这份样式为准，不回退到外层。
  final SelectionStyle selectionStyle;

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
