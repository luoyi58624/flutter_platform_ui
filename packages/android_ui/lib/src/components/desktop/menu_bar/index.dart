import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show MenuBar, MenuBarItemState;

import '../../../commons/row_ink.dart';
import '../../data/menu/index.dart';

part 'm2.dart';
part 'm3.dart';

/// Material 菜单栏：共享键盘、展开状态与点击波纹。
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

extension on AndroidMenuBar {
  Style _itemStyle(BuildContext context, MenuBarItemState item) {
    final vars = Div.of(context);
    // 根项与栏面在同一次 build 中构造，此时 context 仍在栏面外侧。
    final bar = style?.resolveEnvironment(context);
    final backdrop = vars.currentBgColor;
    final surface = bar?.bgColor == null ? backdrop : Color.alphaBlend(bar!.bgColor!, backdrop);
    final shared = vars.getStyle(Tokens.menuBarItem);
    final fill =
        item.item.style?.resolveEnvironment(context).bgColor ??
        itemStyle?.resolveEnvironment(context).bgColor ??
        shared?.resolveEnvironment(context).bgColor;
    final ink = bar?.color ?? vars.currentColor;
    final colors = context.useM3
        ? _m3BarItem(vars, surface, fill, ink, item.expanded)
        : _m2BarItem(vars, surface, fill, ink, item.expanded, bar?.color == null);
    return colors.style.merge(
      const Style(
        minHeight: 48,
        padding: .symmetric(horizontal: 16),
        alignment: .center,
        userSelect: .none,
        fontSize: 14,
        lineHeight: 20 / 14,
        letterSpacing: .1,
        fontWeight: .w500,
      ),
    );
  }
}
