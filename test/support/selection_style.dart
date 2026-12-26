import 'package:core_widgets/cores.dart';
import 'package:core_widgets/style.dart';
import 'package:material2_ui/material2_ui.dart';

/// 在真实选区样式上定制菜单行和工具栏内容，便于测试不同的起手文档。
class SelectionStyleProbe extends M2SelectionStyle {
  const SelectionStyleProbe();

  FloatingToolbarBuilder? get toolbarContentBuilder =>
      (context, items, {required isAbove}) => FloatingToolbar(items: items, isAbove: isAbove);
  MenuStyleBuilder? get menuStyleBuilder =>
      (_) => MaterialMenuStyle.resolve();

  @override
  SelectionMenuBuilder? get floatingToolbarBuilder {
    final builder = toolbarContentBuilder;
    return builder == null ? null : (context, state) => MaterialSelectionMenus.toolbarWith(state, builder: builder);
  }

  @override
  SelectionMenuBuilder get contextMenuBuilder =>
      (context, state) => SelectionMenuPositioned(
        state: state,
        builder: (context, placement) => Menu(
          items: MaterialSelectionMenus.items(context, state),
          style: menuStyleBuilder?.call(context) ?? const MenuStyle(),
          onClose: state.close,
        ),
      );
}
