import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../commons/theme.dart' show ThemeType;
import '../commons/token.dart' show Tokens;
import '../cores/index.dart';
import '../cores/magnifier/magnifier_android.dart' show buildAndroidMagnifier;
import '../cores/magnifier/magnifier_ios.dart' show buildIosMagnifier;
import '../official_widgets.dart';

/// 选区句柄连接在选区上的位置。
enum HandleDirection {
  /// 选区左侧（起点）手柄。
  left,

  /// 选区折叠成光标时的居中手柄。
  center,

  /// 选区右侧（终点）手柄。
  right,
}

/// 构建右键菜单内容；`isAbove` 表示弹层位于触发点上方。
typedef ContextMenuContentBuilder = Widget Function(
  BuildContext context,
  List<MenuItem> items, {
  required bool isAbove,
});

/// 解析文档和编辑器的缺省选区配色；组件上的 onSelection 优先。
typedef SelectionStyleBuilder = Style Function(BuildContext context);

/// 选区句柄的外观：图形、尺寸和连接锚点。锚点是句柄自身坐标系里与文本连接的点，命中范围由宿主控制。
typedef HandleSpec = ({Widget child, Size size, Offset anchor});

/// 构建选区句柄；返回 null 表示不显示该句柄。`stemLength` 是文本行高，也即手柄杆长。
typedef HandleBuilder = HandleSpec? Function(
  BuildContext context, {
  required HandleDirection direction,
  required Color color,
  required double stemLength,
});

/// 绘制放大镜镜框内容；采样偏移以镜框中心为原点。
typedef MagnifierFrameBuilder = Widget Function({required Offset focalPointOffset, required double opacity});

/// 放大镜镜框的尺寸和绘制函数。
typedef MagnifierSpec = ({Size size, MagnifierFrameBuilder build});

/// 构建放大镜镜框。
typedef MagnifierBuilder = MagnifierSpec Function(BuildContext context);

/// 为品牌注入组件实现。可以局部嵌套，但不要用它做局部主题覆写：每个 [Components] 都代表一套整体实现，
/// 不会与祖先属性合并。
///
/// 预设成员都以 getter 返回构造，未用到的组件实现才能被树摇剔除。
class ComponentProvider extends StatelessWidget {
  const ComponentProvider({super.key, required this.components, required this.child});

  /// 本层安装的组件预设。
  final Components components;

  /// 使用本层预设的子树。
  final Widget child;

  /// 读取最近的组件预设，未安装时回落到无品牌的中性缺省值。
  static Components of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ComponentScope>()?.components ?? const Components();

  /// 把主题变量展开为文字色、图标色和背景色三项默认样式。
  static Style _styleOf(Map<Object, Object> vars, {Style? onDark}) => Style(
    vars: vars,
    color: vars[Tokens.textColor] as Color?,
    iconColor: vars[Tokens.iconColor] as Color?,
    bgColor: vars[Tokens.bgColor] as Color?,
    onDark: onDark,
  );

  @override
  Widget build(BuildContext context) {
    final theme = components.theme;
    final darkTheme = components.darkTheme;
    return Div(
      style: _styleOf(theme, onDark: darkTheme.isEmpty ? null : _styleOf(darkTheme)),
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
  const Components({this.theme = _neutralTheme, this.darkTheme = _neutralDarkTheme});

  /// 中性亮色变量，未安装预设时使用。
  static const Map<Object, Object> _neutralTheme = {
    Tokens.white: Color(0xffffffff),
    Tokens.black: Color(0xff000000),
    Tokens.bgColor: Color(0xffffffff),
    Tokens.cardColor: Color(0xffeeeeee),
    Tokens.textColor: Color(0xff242424),
    Tokens.iconColor: Color(0xff242424),
    ThemeType.primary: Color(0xff409eff),
    ThemeType.secondary: Color(0xff409eff),
    ThemeType.success: Color(0xff67c23a),
    ThemeType.info: Color(0xff909399),
    ThemeType.warning: Color(0xffe6a23c),
    ThemeType.error: Color(0xfff56c6c),
  };

  /// 中性暗色变量，只覆盖需要变化的键。
  static const Map<Object, Object> _neutralDarkTheme = {
    Tokens.bgColor: Color(0xff303438),
    Tokens.cardColor: Color(0xff3a3e42),
    Tokens.textColor: Color(0xfff1f2f3),
    Tokens.iconColor: Color(0xfff1f2f3),
  };

  /// 预设的基础变量。[ComponentProvider] 会把 [Tokens.textColor]、[Tokens.iconColor]、[Tokens.bgColor] 同步为文字色、图标色和背景色。
  final Map<Object, Object> theme;

  /// 暗色模式下覆盖的变量，未声明的键沿用 [theme]；为空时不启用暗色覆写。
  final Map<Object, Object> darkTheme;

  /// Windows、macOS 和 Linux 默认使用桌面预设。
  bool get isDesktop => switch (defaultTargetPlatform) {
    .windows || .macOS || .linux => true,
    _ => false,
  };

  // 图标

  /// 默认按 [isDesktop] 选择图标集。可覆写此属性以固定预设或提供自定义图标。
  PlatformIcons? get icons => isDesktop ? const .desktop() : const .mobile();

  // 菜单

  /// 菜单样式，见 [MenuStyleBuilder]。
  MenuStyleBuilder? get menuStyleBuilder =>
      (context) => MenuStyle.defaultDesktopStyle;

  /// 右键菜单的弹出过渡，返回 null 将不应用动画
  ContextMenuTransitionBuilder? get contextMenuTransitionBuilder => ContextMenu.defaultTransitionBuilder;

  /// 选区右键菜单默认复用 [Menu] 的样式、键盘导航和快捷键；返回 null 可禁用。
  ContextMenuContentBuilder? get contextMenuContentBuilder =>
      (context, items, {required isAbove}) =>
          Menu(items: items, style: menuStyleBuilder?.call(context) ?? const MenuStyle());

  // 选区

  /// 文档和编辑器的缺省选区配色，见 [SelectionStyleBuilder]。
  SelectionStyleBuilder? get selectionStyleBuilder => null;

  /// 选区句柄，见 [HandleBuilder]。
  HandleBuilder? get handleBuilder => null;

  /// 选区和独立 [Magnifier] 共用的镜框。移动端默认启用，覆写为 null 可关闭。
  MagnifierBuilder? get magnifierBuilder => switch (defaultTargetPlatform) {
    .iOS => buildIosMagnifier,
    .android || .fuchsia => buildAndroidMagnifier,
    _ => null,
  };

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
