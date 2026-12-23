import '../commons/platform.dart' show PlatformFamily;
import '../commons/token.dart' show DefaultTokens, Tokens;
import '../cores/index.dart';
import '../official_widgets.dart';

/// 构建右键菜单内容；`isAbove` 表示弹层位于触发点上方。
typedef ContextMenuContentBuilder = Widget Function(
  BuildContext context,
  List<MenuItem> items, {
  required bool isAbove,
});

/// 为子树安装组件预设，并将 [style] 合并到预设的根样式。
/// 嵌套时只使用最近的组件实现。只改变局部变量或选区颜色时，用 [Div] 即可。
///
/// 预设成员都以 getter 返回构造，未用到的组件实现才能被树摇剔除。
class ComponentProvider extends StatelessWidget {
  const ComponentProvider({super.key, required this.components, this.style, required this.child});

  /// 本层安装的组件预设。
  final Components components;

  /// 应用级样式覆盖。变量按键合并，暗色和选区样式分别合并，遵循 [Style.merge]。
  final Style? style;

  /// 使用本层预设的子树。
  final Widget child;

  /// 读取最近的组件预设，未安装时回落到无品牌的中性缺省值。
  static Components of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ComponentScope>()?.components ?? const Components();

  /// 合并后再用对应层的主题变量补齐根节点颜色。显式颜色只改变绘制，不反写变量。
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
  Widget build(BuildContext context) {
    return Div(
      style: _rootStyle(components.style.merge(style)),
      child: _ComponentScope(components: components, child: child),
    );
  }
}

/// 弹层捕获时直接携带原作用域的配置，保留弹层打开位置的组件实现。
class _ComponentScope extends InheritedTheme {
  const _ComponentScope({required this.components, required super.child});

  /// 弹层打开时所在作用域安装的组件预设。
  final Components components;

  @override
  bool updateShouldNotify(_ComponentScope oldWidget) => components != oldWidget.components;

  @override
  Widget wrap(BuildContext context, Widget child) => _ComponentScope(components: components, child: child);
}

/// 组件契约和中性缺省值，应用在 [ComponentProvider] 安装完整预设。
///
/// 预设按引用比较变化，请用 `const` 构造并复用同一实例，避免在 `build` 中每次新建导致依赖它的子树反复重建。
@immutable
class Components {
  const Components();

  /// 预设的根样式。默认通过 [Style.vars] 声明基础颜色，在 [Style.onDark] 中仅覆盖变化的键。
  ///
  /// 品牌预设可用 `super.style.merge(...)` 保留中性配色，或返回完整的自定义样式。
  /// 文档和编辑器的选区配色统一通过 [Style.onSelection] 声明。
  Style get style => const Style(
    vars: DefaultTokens.light,
    onDark: Style(vars: DefaultTokens.dark),
  );

  /// Windows、macOS 和 Linux 默认使用桌面预设。
  bool get isDesktop => PlatformFamily.current == .desktop;

  // 图标

  /// 默认按 [isDesktop] 选择图标集。可覆写此属性以固定预设或提供自定义图标。
  PlatformIcons? get icons => isDesktop ? const .desktop() : const .mobile();

  // 菜单

  /// 菜单样式，默认使用 [Menu.defaultStyleBuilder]；返回 null 时仅使用局部样式。
  MenuStyleBuilder? get menuStyleBuilder => Menu.defaultStyleBuilder;

  /// 右键菜单的弹出过渡，返回 null 将不应用动画
  ContextMenuTransitionBuilder? get contextMenuTransitionBuilder => ContextMenu.defaultTransitionBuilder;

  /// 选区右键菜单默认复用 [Menu] 的样式、键盘导航和快捷键；返回 null 可禁用。
  ContextMenuContentBuilder? get contextMenuContentBuilder =>
      (context, items, {required isAbove}) =>
          Menu(items: items, style: menuStyleBuilder?.call(context) ?? const MenuStyle());

  // 选区

  /// 选区和独立 [SelectionHandle] 共用的句柄样式。移动端默认启用，覆写为 null 可关闭。
  SelectionHandleStyle? get selectionHandleStyle => SelectionHandle.defaultStyle;

  /// 选区和独立 [Magnifier] 共用的镜框。移动端默认启用，覆写为 null 可关闭。
  MagnifierStyle? get magnifierStyle => Magnifier.defaultStyle;

  /// 选区浮动工具条，见 [FloatingToolbarBuilder]。
  FloatingToolbarBuilder? get floatingToolbarBuilder =>
      (context, items, {required isAbove}) => FloatingToolbar(items: items, isAbove: isAbove);

  /// 列表未指定刷新器时，按当前滚动行为的平台选择默认指示器。
  RefresherBuilder get refresherBuilder => (context) {
    final behavior = Scrollable.maybeOf(context)?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const AndroidRefresher(),
      _ => const IosRefresher(),
    };
  };
}
