import 'package:base_ui/base_ui.dart';
import 'package:example/src/commons/menu.dart';

import 'index.dart';

class HomePage extends StatefulWidget {
  const new({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _useFlutter = false;

  Widget _wrapDesktop(Widget desktop) {
    return ElContextMenu(menus: contextMenus, child: desktop);
  }

  @override
  Widget build(BuildContext context) => Win10System(
    wrapDesktop: _wrapDesktop,
    menuSwitch: Semantics(
      label: '使用 Flutter 官方菜单',
      toggled: _useFlutter,
      child: ElView(
        event: ElEvent(
          onTap: (_) => setState(() => _useFlutter = !_useFlutter),
        ),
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
                child: ElText(_useFlutter ? 'Flutter' : 'El'),
              ),
            ),
            ElView(
              style: ElStyle(
                width: 24,
                height: 12,
                padding: const EdgeInsets.all(2),
                alignment: _useFlutter
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                borderRadius: BorderRadius.circular(6),
                bgColor: _useFlutter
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
