import '../../../flutter_widgets.dart';
import '../../styles/style/style.dart' show Style;
import '../div/index.dart' show Div;
import 'components.dart';
import 'token.dart' show Tokens;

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
  static Components of(BuildContext context) => maybeOf(context) ?? const Components();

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

/// 浮层只捕获组件预设；样式由 Div 自行捕获，避免重新安装根样式覆盖局部变量。
class _ComponentScope extends InheritedTheme {
  const _ComponentScope({required this.components, required super.child});

  final Components components;

  @override
  bool updateShouldNotify(_ComponentScope oldWidget) => components != oldWidget.components;

  @override
  Widget wrap(BuildContext context, Widget child) => _ComponentScope(components: components, child: child);
}
