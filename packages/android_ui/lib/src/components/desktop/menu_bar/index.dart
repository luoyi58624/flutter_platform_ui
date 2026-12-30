import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show MenuBar, MenuBarItemState;

import '../../../commons/row_ink.dart';
import '../../data/menu/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 2 菜单栏：48 最小热区、14/500 文字、主色展开态与单份点击波纹。
class AndroidMenuBar extends MenuBar {
  const AndroidMenuBar({
    super.key,
    required super.items,
    super.disabled,
    super.autofocus,
    super.style,
    super.itemStyle,
    super.menuStyle,
    super.itemKey,
    super.viewportPadding,
    super.hoverIntent,
    super.transition,
  });

  @override
  Style buildItemStyle(BuildContext context, MenuBarItemState item) => _itemStyle(context, item);
  @override
  Widget decorateItem(BuildContext context, MenuBarItemState item, Div row) => AndroidRowInk.ripple(row);

  @override
  Widget buildMenu(
    BuildContext context,
    MenuItem item,
    VoidCallback close,
    KeyEventResult Function(KeyEvent) onUnhandledKey,
  ) => AndroidMenu(
    items: item.children,
    style: (menuStyle ?? const MenuStyle()).merge(item.submenuStyle),
    onClose: close,
    onUnhandledKey: onUnhandledKey,
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
  );
}
