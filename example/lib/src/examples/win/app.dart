import 'package:base_ui/base_ui.dart';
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
    if (!_compact) return ElContextMenu(menus: contextMenus, child: desktop);
    return ElPopup.pointer(
      triggers: const {.rightClick},
      builder: (context) => ElMenu(
        items: contextMenus,
        style: ElComponentProvider.of(context)
            .menuStyleBuilder!(context)
            .merge(
              const ElMenuStyle(
                itemStyle: ElStyle(minHeight: 20),
                shortcutPolicy: .auto,
                minShortcutWidth: 0,
              ),
            ),
        onClose: ElPopup.of(context).close,
      ),
      child: desktop,
    );
  }

  @override
  Widget build(BuildContext context) => Win10System(
    wrapDesktop: _wrapDesktop,
    menuSwitch: Semantics(
      label: '使用紧凑菜单',
      toggled: _compact,
      child: ElView(
        event: ElEvent(onTap: (_) => setState(() => _compact = !_compact)),
        style: const ElStyle(
          width: 82,
          height: 40,
          alignment: .center,
          color: Color(0xffffffff),
          fontSize: 12,
          onHover: ElStyle(bgColor: Color(0x37ffffff)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 6,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ElText(_compact ? '紧凑' : '标准'),
              ),
            ),
            ElView(
              style: ElStyle(
                width: 24,
                height: 12,
                padding: const EdgeInsets.all(2),
                alignment: _compact
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                borderRadius: BorderRadius.circular(6),
                bgColor: _compact
                    ? const Color(0xff0078d7)
                    : const Color(0xff666666),
              ),
              child: const ElView(
                style: ElStyle(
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
    ),
  );
}
