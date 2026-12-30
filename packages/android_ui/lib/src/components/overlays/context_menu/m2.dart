part of 'index.dart';

extension on AndroidContextMenu {
  Widget _menu(BuildContext context, List<MenuItem> items) => Menu.popup(
    context,
    items: items,
    itemBuilder: itemBuilder ?? (usePlatformStyle ? null : AndroidMenuItem.decorate),
    itemStyleBuilder: itemStyleBuilder ?? (usePlatformStyle ? AndroidMenuStyle.itemStyle : AndroidMenuItem.styleFor),
    backIcon: backIcon ?? ComponentProvider.of(context).icons.back,
    style: usePlatformStyle ? AndroidMenuStyle.resolve(style) : AndroidMenu.styleFor(context, style: style),
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
  );
}
