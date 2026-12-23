import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../commons/theme.dart' show ElThemeType;
import '../commons/token.dart' show ElTokens;
import '../cores/index.dart';
import '../official_widgets.dart';

/// 选区句柄连接在选区上的位置。
enum ElHandleDirection {
  /// 选区左侧（起点）手柄。
  left,

  /// 选区折叠成光标时的居中手柄。
  center,

  /// 选区右侧（终点）手柄。
  right,
}

/// 构建右键菜单内容；`isAbove` 表示弹层位于触发点上方。
typedef ElContextMenuContentBuilder = Widget Function(
  BuildContext context,
  List<ElMenuItem> items, {
  required bool isAbove,
});

/// 解析文档和编辑器的缺省选区配色；组件上的 onSelection 优先。
typedef ElSelectionStyleBuilder = ElStyle Function(BuildContext context);

/// 选区句柄的外观：图形、尺寸和连接锚点。锚点是句柄自身坐标系里与文本连接的点，命中范围由宿主控制。
typedef ElHandleSpec = ({Widget child, Size size, Offset anchor});

/// 构建选区句柄；返回 null 表示不显示该句柄。`stemLength` 是文本行高，也即手柄杆长。
typedef ElHandleBuilder = ElHandleSpec? Function(
  BuildContext context, {
  required ElHandleDirection direction,
  required Color color,
  required double stemLength,
});

/// 绘制放大镜镜框内容；采样偏移以镜框中心为原点。
typedef ElMagnifierFrameBuilder = Widget Function({required Offset focalPointOffset, required double opacity});

/// 放大镜镜框的尺寸和绘制函数。
typedef ElMagnifierSpec = ({Size size, ElMagnifierFrameBuilder build});

/// 构建放大镜镜框。
typedef ElMagnifierBuilder = ElMagnifierSpec Function(BuildContext context);

/// 构建选区浮动工具条；`isAbove` 表示工具条位于选区上方。
typedef ElFloatingToolbarBuilder = Widget Function(
  BuildContext context,
  List<ElMenuItem> items, {
  required bool isAbove,
});

/// 为品牌注入组件实现。可以局部嵌套，但不要用它做局部主题覆写：每个 [ElComponents] 都代表一套整体实现，
/// 不会与祖先属性合并。
///
/// 预设成员都以 getter 返回构造，未用到的组件实现才能被树摇剔除。
class ElComponentProvider extends StatelessWidget {
  const ElComponentProvider({super.key, required this.components, required this.child});

  /// 本层安装的组件预设。
  final ElComponents components;

  /// 使用本层预设的子树。
  final Widget child;

  /// 读取最近的组件预设，未安装时回落到无品牌的中性缺省值。
  static ElComponents of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ElComponentScope>()?.components ?? const ElComponents();

  /// 把主题变量展开为文字色、图标色和背景色三项默认样式。
  static ElStyle _styleOf(Map<Object, Object> vars, {ElStyle? onDark}) => ElStyle(
    vars: vars,
    color: vars[ElTokens.textColor] as Color?,
    iconColor: vars[ElTokens.iconColor] as Color?,
    bgColor: vars[ElTokens.bgColor] as Color?,
    onDark: onDark,
  );

  @override
  Widget build(BuildContext context) {
    final theme = components.theme;
    final darkTheme = components.darkTheme;
    return ElView(
      style: _styleOf(theme, onDark: darkTheme.isEmpty ? null : _styleOf(darkTheme)),
      child: _ElComponentScope(components: components, child: child),
    );
  }
}

/// 弹层捕获时直接携带原作用域的配置，保留弹层打开位置的组件实现。
class _ElComponentScope extends InheritedTheme {
  const _ElComponentScope({required this.components, required super.child});

  /// 弹层打开时所在作用域安装的组件预设。
  final ElComponents components;

  @override
  bool updateShouldNotify(_ElComponentScope oldWidget) => components != oldWidget.components;

  @override
  Widget wrap(BuildContext context, Widget child) => _ElComponentScope(components: components, child: child);
}

/// 组件契约和中性缺省值，应用在 [ElComponentProvider] 安装完整预设。
///
/// 预设按引用比较变化，请用 `const` 构造并复用同一实例，避免在 `build` 中每次新建导致依赖它的子树反复重建。
@immutable
class ElComponents {
  const ElComponents({this.theme = _neutralTheme, this.darkTheme = _neutralDarkTheme});

  /// 中性亮色变量，未安装预设时使用。
  static const Map<Object, Object> _neutralTheme = {
    ElTokens.white: Color(0xffffffff),
    ElTokens.black: Color(0xff000000),
    ElTokens.bgColor: Color(0xffffffff),
    ElTokens.cardColor: Color(0xffeeeeee),
    ElTokens.textColor: Color(0xff242424),
    ElTokens.iconColor: Color(0xff242424),
    ElThemeType.primary: Color(0xff409eff),
    ElThemeType.secondary: Color(0xff409eff),
    ElThemeType.success: Color(0xff67c23a),
    ElThemeType.info: Color(0xff909399),
    ElThemeType.warning: Color(0xffe6a23c),
    ElThemeType.error: Color(0xfff56c6c),
  };

  /// 中性暗色变量，只覆盖需要变化的键。
  static const Map<Object, Object> _neutralDarkTheme = {
    ElTokens.bgColor: Color(0xff303438),
    ElTokens.cardColor: Color(0xff3a3e42),
    ElTokens.textColor: Color(0xfff1f2f3),
    ElTokens.iconColor: Color(0xfff1f2f3),
  };

  /// 预设的基础变量。[ElComponentProvider] 会把 [ElTokens.textColor]、[ElTokens.iconColor]、[ElTokens.bgColor] 同步为文字色、图标色和背景色。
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
  ElPlatformIcons? get icons => isDesktop ? const .desktop() : const .mobile();

  // 菜单

  /// 菜单样式，见 [ElMenuStyleBuilder]。
  ElMenuStyleBuilder? get menuStyleBuilder =>
      (context) => ElMenuStyle.defaultDesktopStyle;

  /// 右键菜单的弹出过渡，返回 null 将不应用动画
  ElContextMenuTransitionBuilder? get contextMenuTransitionBuilder => ElContextMenu.defaultTransitionBuilder;

  /// 选区右键菜单默认复用 [ElMenu] 的样式、键盘导航和快捷键；返回 null 可禁用。
  ElContextMenuContentBuilder? get contextMenuContentBuilder =>
      (context, items, {required isAbove}) =>
          ElMenu(items: items, style: menuStyleBuilder?.call(context) ?? const ElMenuStyle());

  // 选区

  /// 文档和编辑器的缺省选区配色，见 [ElSelectionStyleBuilder]。
  ElSelectionStyleBuilder? get selectionStyleBuilder => null;

  /// 选区句柄，见 [ElHandleBuilder]。
  ElHandleBuilder? get handleBuilder => null;

  /// 放大镜镜框，见 [ElMagnifierBuilder]。
  ElMagnifierBuilder? get magnifierBuilder => null;

  /// 选区浮动工具条，见 [ElFloatingToolbarBuilder]。
  ElFloatingToolbarBuilder? get floatingToolbarBuilder => null;

  /// 列表未指定刷新器时，按当前滚动行为的平台选择默认指示器。
  ElRefresherBuilder get refresherBuilder => (context) {
    final behavior = Scrollable.maybeOf(context)?.widget.scrollBehavior ?? ScrollConfiguration.of(context);
    return switch (behavior.getPlatform(context)) {
      .android || .fuchsia => const ElAndroidRefresher(),
      _ => const ElIosRefresher(),
    };
  };
}
