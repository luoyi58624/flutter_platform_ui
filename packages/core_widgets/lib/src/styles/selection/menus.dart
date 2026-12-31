import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';

import '../../base_widgets/app/index.dart' show Components;
import '../menu/platform.dart';
import 'menu_state.dart';

/// 文档和编辑器共用的选区菜单。选区宿主负责管理浮层和命令的有效期。
abstract final class SelectionMenus {
  /// 右键菜单保留禁用项和快捷键。关闭只影响当前展示。
  static Widget contextMenu(BuildContext context, SelectionMenuState state) => SelectionMenuPositioned(
    state: state,
    builder: (context, placement) => Menu(
      items: items(context, state),
      style: PlatformMenuStyle.resolve(),
      itemStyleBuilder: PlatformMenuStyle.itemStyle,
      backIcon: Components.instance.icons.back,
      onClose: state.close,
    ),
  );

  /// 触屏工具栏只展示可执行的命令。
  static Widget toolbar(BuildContext context, SelectionMenuState state) =>
      toolbarWith(state, items: items(context, state));

  /// 自定义命令或按钮布局，沿用选区的锚点、避让和上下方向。
  static Widget toolbarWith(
    SelectionMenuState state, {
    required List<MenuItem> items,
    FloatingToolbarBuilder? builder,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    return SelectionMenuPositioned(
      state: state,
      builder: (context, placement) =>
          builder?.call(context, items, isAbove: placement.isAbove) ??
          FloatingToolbar(items: items, isAbove: placement.isAbove),
    );
  }

  /// 构建本地化的标准命令。平台可在首位、复制之后和末尾插入附加操作。
  static List<MenuItem> items(
    BuildContext context,
    SelectionMenuState state, {
    MenuItem? leading,
    MenuItem? afterCopy,
    Iterable<MenuItem> trailing = const [],
  }) {
    final labels =
        Localizations.of<WidgetsLocalizations>(context, WidgetsLocalizations) ?? const DefaultWidgetsLocalizations();
    final toolbar = state.type == .floatingToolbar;
    MenuItem standard(String title, Shortcut shortcut, bool enabled, VoidCallback run) => MenuItem(
      title: title,
      shortcut: toolbar ? null : shortcut,
      disabled: !enabled,
      onPressed: enabled ? run : null,
    );
    return List.unmodifiable([
      ?leading,
      if (toolbar ? state.canCut : state.supportsCut)
        standard(labels.cutButtonLabel, Shortcut.cut, state.canCut, state.cut),
      if (!toolbar || state.canCopy) standard(labels.copyButtonLabel, Shortcut.copy, state.canCopy, state.copy),
      ?afterCopy,
      if (toolbar ? state.canPaste : state.supportsPaste)
        standard(labels.pasteButtonLabel, Shortcut.paste, state.canPaste, state.paste),
      if (!toolbar || state.canSelectAll)
        standard(labels.selectAllButtonLabel, Shortcut.selectAll, state.canSelectAll, state.selectAll),
      ...trailing,
    ]);
  }
}
