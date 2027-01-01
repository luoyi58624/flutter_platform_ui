import 'package:win_example/src/ui.dart';

import 'layout.dart';

/// 同一份命令驱动菜单栏、工具栏下拉和右键菜单。只操作当前样例中的临时条目。
class const MenuSample({super.key}) extends StatefulWidget {
  @override
  State<MenuSample> createState() => _Menus();
}

class _Menus extends State<MenuSample> {
  final _files = <int, String>{1: '工作计划.txt', 2: '使用说明.txt', 3: '本周安排.txt'};
  int _serial = 3;
  int? _current = 1;
  int _order = 0;
  String? _copy;
  bool _icons = true;
  final _focus = FocusNode();
  static const _orderNames = ['创建顺序', '名称', '名称（降序）'];

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _new(String type) => setState(() {
    _current = ++_serial;
    _files[_serial] = '$type ($_serial).txt';
  });

  void _duplicate() {
    if (_current != null) setState(() => _copy = _files[_current]);
  }

  void _paste() {
    final file = _copy;
    if (file != null) _new('${file.substring(0, file.length - 4)} - 副本');
  }

  void _delete() {
    if (_current == null) return;
    setState(() {
      _files.remove(_current);
      _current = _files.keys.firstOrNull;
    });
  }

  List<MenuItem> _newItems() => [
    for (final title in ['文本文档', '会议记录', '备忘录'])
      .new(title: title, leading: const WinStockIcon(.text), onPressed: () => _new(title)),
  ];

  List<MenuItem> _sortItems() => [
    for (final (i, label) in _orderNames.indexed)
      .new(title: label, selected: _order == i, onPressed: () => setState(() => _order = i)),
  ];

  List<MenuItem> _editItems() => [
    .new(title: '复制(C)', disabled: _current == null, shortcut: .copy, onPressed: _duplicate),
    .new(title: '粘贴(P)', disabled: _copy == null, shortcut: .paste, onPressed: _paste),
    const .divider(),
    .new(title: '删除(D)', disabled: _current == null, shortcut: const .new(.delete), onPressed: _delete),
  ];

  List<MenuItem> _viewItems() => [
    .new(title: '排序方式(O)', children: _sortItems()),
    .new(title: '显示图标(I)', selected: _icons, onPressed: () => setState(() => _icons = !_icons)),
  ];

  List<MenuItem> _contextMenu() => [
    ..._viewItems(),
    const .divider(),
    .new(title: '新建(W)', children: _newItems()),
    const .divider(),
    ..._editItems(),
  ];

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (!_focus.hasFocus) return .ignored;
    for (final item in _editItems()) {
      if (!item.disabled && item.shortcut?.matches(event) == true) {
        item.onPressed?.call();
        return .handled;
      }
    }
    return .ignored;
  }

  @override
  Widget build(BuildContext context) {
    final entries = _files.entries.toList();
    if (_order != 0) entries.sort((a, b) => a.value.compareTo(b.value) * (_order == 1 ? 1 : -1));
    final dark = ThemeModeProvider.isDark(context);
    final window = WinWindow.of(context);
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _key,
      child: Column(
        crossAxisAlignment: .stretch,
        spacing: 10,
        children: [
          Div(
            style: .new(bgColor: .new(dark ? 0xff252525 : 0xffffffff)),
            child: MenuBar(
              style: .new(vars: {Tokens.menuBarItem: WinMenuBarThemeData(globalShortcuts: window.active)}),
              items: [
                .new(
                  title: '文件(F)',
                  children: [
                    .new(title: '新建(N)', children: _newItems()),
                    const .divider(),
                    .new(title: '关闭窗口(X)', onPressed: window.close),
                  ],
                ),
                .new(title: '编辑(E)', children: _editItems()),
                .new(title: '查看(V)', children: _viewItems()),
              ],
            ),
          ),
          DemoCommands([
            WinMenuButton(
              key: const ValueKey('menu-new'),
              chevron: true,
              style: const .new(height: 28),
              getItems: _newItems,
              child: const Row(mainAxisSize: .min, spacing: 6, children: [WinIcon(.add), Text('新建')]),
            ),
            PopupMenu(
              key: const ValueKey('menu-order'),
              getMenus: _sortItems,
              child: Button(child: _orderNames[_order]),
            ),
          ]),
          ContextMenu(
            key: const ValueKey('sample-context'),
            getMenus: _contextMenu,
            child: SizedBox(
              height: 174,
              child: WinListBox<int>(
                focusNode: _focus,
                autofocus: true,
                options: [
                  for (final file in entries)
                    .new(value: file.key, label: file.value, leading: _icons ? const WinStockIcon(.text) : null),
                ],
                selected: {?_current},
                onChanged: (v) => setState(() => _current = v.firstOrNull),
              ),
            ),
          ),
          Text('在列表中右键打开菜单，或按 Alt+F 进入菜单栏。共 ${entries.length} 个文件。'),
          if (_copy != null) DemoLine('已复制：$_copy'),
        ],
      ),
    );
  }
}
