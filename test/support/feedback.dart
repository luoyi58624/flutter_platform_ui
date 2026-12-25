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

class ProbeScope extends InheritedTheme {
  const ProbeScope({super.key, required this.components, required super.child});
  final FeedbackProbe components;

  static FeedbackProbe of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ProbeScope>()?.components ?? const FeedbackProbe();

  @override
  bool updateShouldNotify(ProbeScope oldWidget) => components != oldWidget.components;

  @override
  Widget wrap(BuildContext context, Widget child) => ProbeScope(components: components, child: child);

  static void install() {
    SelectionGlobalConfig.handleStyleResolver = (context) => of(context).selectionHandleStyle;
    SelectionGlobalConfig.magnifierStyleResolver = (context) => of(context).magnifierStyle;
    SelectionGlobalConfig.floatingToolbarBuilder = (context, state) {
      final builder = of(context).floatingToolbarBuilder;
      return builder == null ? const SizedBox.shrink() : MaterialSelectionMenus.toolbarWith(state, builder: builder);
    };
    SelectionGlobalConfig.contextMenuBuilder = (context, state) => SelectionMenuPositioned(
      state: state,
      builder: (context, placement) => Menu(
        items: MaterialSelectionMenus.items(context, state),
        style: of(context).menuStyleBuilder?.call(context) ?? const MenuStyle(),
        onClose: state.close,
      ),
    );
  }
}
