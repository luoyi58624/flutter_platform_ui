import 'package:core_widgets/base_widgets.dart' show Components, ContextMenu;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:example/src/commons/menu.dart';

import 'index.dart';

class HomePage extends StatefulWidget {
  const new({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _compact = false;

  Widget _wrapDesktop(Widget desktop) {
    if (!_compact) {
      return ContextMenu(
        menus: contextMenus,
        style: PlatformMenuStyle.resolve(),
        itemStyleBuilder: PlatformMenuStyle.itemStyle,
        backIcon: Components.instance.icons.back,
        child: desktop,
      );
    }
    return Popup.pointer(
      triggers: const {.rightClick},
      builder: (context) => Menu(
        items: contextMenus,
        style: PlatformMenuStyle.resolve(
          const MenuStyle(itemStyle: Style(minHeight: 20), shortcutPolicy: .auto, minShortcutWidth: 0),
        ),
        onClose: Popup.of(context).close,
      ),
      child: desktop,
    );
  }

  @override
  Widget build(BuildContext context) => Win10System(
    wrapDesktop: _wrapDesktop,
    menuSwitch: Div(
      semantics: Semantics(label: '使用紧凑菜单', toggled: _compact),
      event: Event(onTap: (_) => setState(() => _compact = !_compact)),
      style: const Style(
        width: 82,
        height: 40,
        alignment: .center,
        color: Color(0xffffffff),
        fontSize: 12,
        onHover: Style(bgColor: Color(0x37ffffff)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 6,
        children: [
          Flexible(
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(_compact ? '紧凑' : '标准')),
          ),
          Div(
            style: Style(
              width: 24,
              height: 12,
              padding: const EdgeInsets.all(2),
              alignment: _compact ? Alignment.centerRight : Alignment.centerLeft,
              borderRadius: BorderRadius.circular(6),
              bgColor: _compact ? const Color(0xff0078d7) : const Color(0xff666666),
            ),
            child: const Div(
              style: Style(
                width: 8,
                height: 8,
                borderRadius: BorderRadius.all(Radius.circular(4)),
                bgColor: Color(0xffffffff),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
