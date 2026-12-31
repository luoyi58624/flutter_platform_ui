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
  const Components();

  /// 根样式。覆写时可用 `super.style.merge(...)` 保留默认变量和暗色覆盖。
  Style get style => const Style(
    vars: TokenExt.lightColors,
    onDark: Style(vars: TokenExt.darkColors),
  );

  /// 默认跟随目标平台。覆写可为子树指定图标集。
  PlatformIcons get icons => .current;

  /// 当前子树的选区样式。各项均以这份样式为准，不回退到外层。
  SelectionStyle get selectionStyle => const SelectionStyle();

  /// 当前子树的默认滚动物理。局部指定 physics 优先，平台取自当前滚动区的 ScrollBehavior。
  ScrollPhysics scrollPhysics(TargetPlatform platform) => switch (platform) {
    .android || .fuchsia => const AndroidScrollPhysics(),
    .macOS => const IosScrollPhysics(fast: true),
    _ => const IosScrollPhysics(),
  };

  /// 硬边界的画面效果。默认直接使用 Flutter 的拉伸组件，返回 null 不安装效果。
  OverscrollBuilder? get overscrollBuilder => StretchEffect.new;

  /// 列表未指定滚动条时，按当前滚动行为的平台选择默认滚动条。返回 [NoScrollbar] 可关闭。
  ScrollbarBuilder get scrollbarBuilder => (context) {
    // 此时本层滚动视口尚未构建，向上查找会拿到外层列表的行为。
    final host = context.widget;
    final behavior = (host is Scroll ? host.scrollBehavior : null) ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidScrollbar(),
      .iOS => const IosScrollbar(),
      _ => const DesktopScrollbar(),
    };
  };

  /// 按平台为每个列表创建独立刷新器。主动刷新时，将返回的实例传给 [Scroll.refresher]。
  RefresherBuilder get refresherBuilder => (context) {
    final behavior = ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => AndroidRefresher(),
      _ => IosRefresher(),
    };
  };
}
