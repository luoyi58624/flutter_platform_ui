import '../commons/platform.dart' show PlatformFamily;
import '../cores/index.dart';
import '../official_widgets.dart';
import 'token.dart' show TokenExt, Tokens;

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

  /// 普通菜单行的品牌装饰，例如波纹；基础菜单继续持有事件和焦点。
  MenuItemBuilder? get menuItemBuilder => null;

  /// 菜单项、分组标题及分隔线的品牌默认样式。
  MenuItemStyleBuilder? get menuItemStyleBuilder => null;

  /// 触屏子菜单返回首行的图标；为空时保留父行原样。
  Object? get menuBackIcon => null;

  /// 预设的根样式。默认通过 [Style.vars] 声明基础颜色，在 [Style.onDark] 中仅覆盖变化的键。
  ///
  /// 品牌预设可用 `super.style.merge(...)` 保留中性配色，或返回完整的自定义样式。
  /// 文档和编辑器的选区配色统一通过 [Style.onSelection] 声明。
  Style get style => const Style(
    vars: TokenExt.lightColors,
    onDark: Style(vars: TokenExt.darkColors),
  );

  /// Windows、macOS 和 Linux 默认使用桌面预设。
  bool get isDesktop => PlatformFamily.current == .desktop;

  // 图标

  /// 默认按 [isDesktop] 选择图标集。可覆写此属性以固定预设或提供自定义图标。
  PlatformIcons? get icons => isDesktop ? const .desktop() : const .mobile();

  /// [AppBar.buildToolbar] 自动生成的返回或关闭按钮。默认只显示图标，读屏名称由品牌预设提供。
  BackButtonBuilder get backButtonBuilder => (context, {required close, required onTap}) {
    final icons = this.icons;
    if (icons == null) return const SizedBox.shrink();
    return Button(
      style: const Style(width: 48, height: '100%', cursor: SystemMouseCursors.click),
      onTap: onTap,
      child: close ? icons.close : icons.back,
    );
  };

  // 表单

  /// [Checkbox] 的默认标记，半选时传入 null。返回 null 时不提供外观。
  CheckboxBuilder? get checkboxBuilder => null;

  /// [Radio] 的默认标记，在交互区域内用 [Div.of] 读取状态。返回 null 时不提供外观。
  WidgetBuilder? get radioBuilder => null;

  /// [Slider] 的轨道、滑块和数值浮层。未提供时只保留布局与交互。
  SliderBuilder? get sliderBuilder => null;

  /// [Switch] 的轨道和滑块，异步切换期间可显示加载提示。
  SwitchBuilder? get switchBuilder => null;

  /// [Tag] 的预设样式，实例上的 [Tag.style] 优先。
  TagStyleBuilder? get tagStyleBuilder => null;

  /// [Drawer] 的面板样式与默认尺寸，不接管路由和滚动手势。
  DrawerStyleBuilder? get drawerStyleBuilder => null;

  // 菜单与下拉面板

  /// 普通菜单和选区右键菜单共用的样式，返回 null 时仅使用局部样式。
  MenuStyleBuilder? get menuStyleBuilder => Menu.defaultStyleBuilder;

  /// [Dropdown] 的面板过渡，覆写为 null 可关闭默认动画。
  DropdownTransitionBuilder? get dropdownTransitionBuilder => Dropdown.defaultTransitionBuilder;

  /// 锚定到元素的 [PopupMenu] 过渡，覆写为 null 可关闭默认动画。
  PopupMenuTransitionBuilder? get popupMenuTransitionBuilder => PopupMenu.defaultTransitionBuilder;

  /// 右键菜单的弹出过渡，覆写为 null 可关闭默认动画。
  ContextMenuTransitionBuilder? get contextMenuTransitionBuilder => ContextMenu.defaultTransitionBuilder;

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
