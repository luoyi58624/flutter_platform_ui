import '../../../flutter_widgets.dart';
import 'components.dart';

/// 为子树提供一整份组件实现。最近的预设生效，成员为 null 不再向上查找。
///
/// 继承 [InheritedTheme]，让跨选区宿主和浮层保留起手位置的预设。
class ComponentProvider extends InheritedTheme {
  const ComponentProvider({super.key, required this.components, required super.child});

  /// 本层使用的实现，建议复用 const 实例。
  final Components components;

  /// 订阅最近的预设，没有安装时返回 null。
  static Components? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ComponentProvider>()?.components;

  /// 订阅最近的预设；未安装时使用 [Components] 的默认实现。
  static Components of(BuildContext context) => maybeOf(context) ?? const Components();

  @override
  bool updateShouldNotify(ComponentProvider oldWidget) => components != oldWidget.components;

  @override
  Widget wrap(BuildContext context, Widget child) => ComponentProvider(components: components, child: child);
}
