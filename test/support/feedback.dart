import 'package:material2_ui/material2_ui.dart';

/// 仅用于模拟不同选区起手根的测试夹具，不是生产代码的配置入口。
class FeedbackProbe {
  const FeedbackProbe();
  Style get style => const Style();
  SelectionHandleStyle? get selectionHandleStyle => SelectionHandle.defaultStyle;
  MagnifierStyle? get magnifierStyle => Magnifier.defaultStyle;
  FloatingToolbarBuilder? get floatingToolbarBuilder =>
      (context, items, {required isAbove}) => FloatingToolbar(items: items, isAbove: isAbove);
  MenuStyleBuilder? get menuStyleBuilder =>
      (_) => MaterialMenuStyle.resolve();
}

class ProbeScope extends StatelessWidget {
  const ProbeScope({super.key, required this.components, required this.child});
  final FeedbackProbe components;
  final Widget child;

  static FeedbackProbe of(BuildContext context) => (ComponentProvider.of(context) as _ProbeComponents).probe;

  @override
  Widget build(BuildContext context) => ComponentProvider(components: _ProbeComponents(components), child: child);
}

/// 旧探针定制的是 M2 菜单行；通过真实的组件作用域适配选区菜单契约。
class _ProbeComponents extends M2Components {
  const _ProbeComponents(this.probe);
  final FeedbackProbe probe;

  @override
  bool operator ==(Object other) => other is _ProbeComponents && probe == other.probe;

  @override
  int get hashCode => probe.hashCode;

  @override
  SelectionHandleStyle? get selectionHandleStyle => probe.selectionHandleStyle;

  @override
  MagnifierStyle? get magnifierStyle => probe.magnifierStyle;

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder {
    final builder = probe.floatingToolbarBuilder;
    return builder == null ? null : (context, state) => MaterialSelectionMenus.toolbarWith(state, builder: builder);
  }

  @override
  SelectionMenuBuilder get contextMenuBuilder =>
      (context, state) => SelectionMenuPositioned(
        state: state,
        builder: (context, placement) => Menu(
          items: MaterialSelectionMenus.items(context, state),
          style: probe.menuStyleBuilder?.call(context) ?? const MenuStyle(),
          onClose: state.close,
        ),
      );
}
