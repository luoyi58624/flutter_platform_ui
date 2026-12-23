import 'package:base_ui/base_ui.dart';
import 'package:example/src/commons/menu.dart';

class HomePage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return ElContextMenu(
      menus: contextMenus,
      child: ElDocsSelection(
        child: ElScroll(
          children: [
            ElView(
              style: .new(
                width: 300,
                height: 300,
                bgColor: ElView.of(context).getVar(ElThemeType.primary),
              ),
            ),
            ...List.generate(100, (index) => ElText(_str)),
          ],
        ),
      ),
    );
  }
}

String get _str => '''
class HomePage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return ElContextMenu(
      menus: contextMenus,
      child: ElScroll(
        children: [
          ElView(
            style: .new(
              width: 300,
              height: 300,
              bgColor: ElView.of(context).getVar(ElThemeType.primary),
            ),
          ),
          ElDocsSelection(child: ElText()),
        ],
      ),
    );
  }
}
''';
