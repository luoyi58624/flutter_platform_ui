import '../../../flutter_widgets.dart';
import '../../styles/selection/index.dart';
import '../../styles/style/style.dart' show Style;
import '../div/index.dart' show Div;
import '../icon/icons.dart' show PlatformIcons;
import '../scroll/index.dart';
import 'token.dart' show TokenExt, Tokens;

/// 为子树安装组件预设，并通过 [Div] 提供合并后的根样式。
///
/// 最近的预设整份生效。只想覆盖局部变量时，直接使用 [Div]。
class ComponentProvider extends StatelessWidget {
  const ComponentProvider({super.key, required this.components, this.style, required this.child});

  /// 本层使用的实现，建议复用 const 实例。
  final Components components;

  /// 覆盖 [Components.style]，变量按键合并，暗色和选区样式按字段合并。
  final Style? style;

  /// 使用本层样式和组件预设的子树。
  final Widget child;

  /// 订阅最近的预设，没有安装时返回 null。
  static Components? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ComponentScope>()?.components;

  /// 订阅最近的预设；未安装时使用 [Components] 的默认实现。
  static Components of(BuildContext context) => maybeOf(context) ?? const .new();

  /// 在明暗两层分别用变量补齐绘制颜色，显式颜色不反写变量。
  static Style _rootStyle(Style source) {
    final vars = source.vars;
    final dark = source.onDark;
    if (vars == null && dark == null) return source;
    return source.copyWith(
      color: source.color ?? vars?[Tokens.textColor],
      iconColor: source.iconColor ?? vars?[Tokens.iconColor],
      bgColor: source.bgColor ?? vars?[Tokens.bgColor],
      onDark: dark == null ? null : _rootStyle(dark),
    );
  }

  @override
  Widget build(BuildContext context) => Div(
    style: _rootStyle(components.style.merge(style)),
    child: _ComponentScope(components: components, child: child),
  );
}

/// 浮层只捕获组件预设，样式和变量由挂载位置的 Div 祖先提供。
class _ComponentScope extends InheritedTheme {
  const _ComponentScope({required this.components, required super.child});

  final Components components;

  @override
  bool updateShouldNotify(_ComponentScope oldWidget) => components != oldWidget.components;

  @override
  Widget wrap(BuildContext context, Widget child) => _ComponentScope(components: components, child: child);
}

/// 内核提供的根样式、平台图标、选区和滚动预设。无需安装上层组件库即可使用。
///
/// 继承后覆写 [selectionStyle]、[scrollbarBuilder] 或 [refresherBuilder]，分别定制选区、滚动条和刷新器。
/// 实例不持有会话、滚动位置或动画状态，可在整个子树复用。
@immutable
class Components {
  const Components();

  /// 根样式。覆写时可用 `super.style.merge(...)` 保留默认变量和暗色覆盖。
  Style get style => const .new(
    vars: TokenExt.lightColors,
    onDark: .new(vars: TokenExt.darkColors),
  );

  /// 默认跟随目标平台。覆写可为子树指定图标集。
  PlatformIcons get icons => .current;

  /// 当前子树的选区样式。各项均以这份样式为准，不回退到外层。
  SelectionStyle get selectionStyle => const .new();

  /// 当前子树的默认滚动物理。局部指定 physics 优先，平台取自当前滚动区的 ScrollBehavior。
  ScrollPhysics scrollPhysics(TargetPlatform platform) => switch (platform) {
    .android || .fuchsia => .clamp,
    .macOS => const BounceScrollPhysics(fast: true),
    _ => .bounce,
  };

  /// 硬边界的画面效果。默认直接使用 Flutter 的拉伸组件，返回 null 不安装效果。
  Widget Function({required Axis axis, required double stretchStrength, required Widget child})?
  get overscrollBuilder => StretchEffect.new;

  /// 列表未指定滚动条时，按当前滚动行为的平台选择默认滚动条。返回 [NoScrollbar] 可关闭。
  ScrollbarBuilder get scrollbarBuilder => (context) {
    // Scroll 在本层作用域内构建预设；双轴和编辑器用自身 context，不能继承外层单轴的覆盖。
    final host = context.widget is Builder ? Scroll.maybeOf(context) : null;
    final behavior = host?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidScrollbar(),
      .iOS => const IosScrollbar(),
      _ => const DesktopScrollbar(),
    };
  };

  /// 按平台选择可共享的刷新配置。主动操作使用本层 [ScrollState.showRefresh] 和 [ScrollState.closeRefresh]。
  RefresherBuilder get refresherBuilder => (context) {
    final host = context.widget is Builder ? Scroll.maybeOf(context) : null;
    final behavior = host?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      _ => const IosRefresher(),
    };
  };
}
