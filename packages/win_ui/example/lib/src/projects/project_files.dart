import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:win_example/src/ui.dart';

import '../desktop/menu.dart';
import 'art.dart';

/// 这是一份内存中的项目目录。菜单和工具栏的所有操作都不读写本地文件。
class ProjectFiles extends StatefulWidget {
  const ProjectFiles({super.key, required this.changeVersion, required this.changeMode});
  final ValueChanged<bool> changeVersion, changeMode;
  @override
  State<ProjectFiles> createState() => _ProjectFilesState();
}

typedef _Entry = ({Kind kind, String name, String date, String size});

class const _MenuLabel(final String label) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 6,
    children: [
      Flexible(
        child: Text(label, style: .new(maxLines: 1, textOverflow: .ellipsis)),
      ),
      const WinIcon(.down, size: 10),
    ],
  );
}

enum _Sort {
  name('名称'),
  date('修改日期'),
  kind('类型');

  const _Sort(this.label);
  final String label;
}

class _ProjectFilesState extends State<ProjectFiles> {
  static const _items = <_Entry>[
    (kind: Kind.folder, name: '设计资料', date: '06/20  15:24', size: '—'),
    (kind: Kind.folder, name: '用户访谈', date: '06/18  11:30', size: '—'),
    (kind: Kind.folder, name: '归档', date: '05/21  10:08', size: '—'),
    (kind: Kind.text, name: '项目计划书.docx', date: '06/23  16:40', size: '48 KB'),
    (kind: Kind.table, name: '需求清单.xlsx', date: '06/22  14:26', size: '126 KB'),
    (kind: Kind.slide, name: '方案评审.pptx', date: '06/21  09:15', size: '3.8 MB'),
    (kind: Kind.text, name: '会议记录.docx', date: '06/19  16:45', size: '72 KB'),
    (kind: Kind.table, name: '项目预算.xlsx', date: '06/18  13:12', size: '93 KB'),
    (kind: Kind.slide, name: '季度汇报.pptx', date: '06/15  09:48', size: '6.4 MB'),
    (kind: Kind.text, name: '使用说明.docx', date: '06/10  11:05', size: '32 KB'),
    (kind: Kind.table, name: '版本记录.xlsx', date: '06/09  10:01', size: '51 KB'),
    (kind: Kind.text, name: '发布清单.docx', date: '06/08  13:35', size: '27 KB'),
  ];
  final _files = [..._items];
  final _stars = {_items[0], _items[5], _items[3]};
  final _removed = <({int index, _Entry item})>[];
  static const _rowPadding = EdgeInsets.all(6);
  final _table = FocusNode(canRequestFocus: false);
  final _showAll = FocusNode();
  final _rows = GlobalKey<ScrollState>();
  _Entry? _current = _items[3];
  String _query = '';
  String _notice = '';
  Kind? _type;
  bool _favorites = false;
  bool _compact = false;
  bool _details = true;
  _Sort? _sort;
  int _serial = 0;
  bool get _aero => (Div.of(context).getVar<bool>(#win7) ?? (Components.instance as WinComponents).win7);
  bool get _dark => ThemeModeProvider.isDark(context);
  Color get _line => Color(
    _dark
        ? 0xff414141
        : _aero
        ? 0xffbdcee0
        : 0xffdddddd,
  );
  Color get _muted => Color(
    _dark
        ? 0xffc6ced6
        : _aero
        ? 0xff405f83
        : 0xff565f6b,
  );
  Color get _blue => Color(
    _dark
        ? 0xff78cfff
        : _aero
        ? 0xff205683
        : 0xff0067b8,
  );
  Color get _paper => Color(_dark ? 0xff212121 : 0xffffffff);

  @override
  void dispose() {
    _table.dispose();
    _showAll.dispose();
    super.dispose();
  }

  List<_Entry> get _visible {
    final data = _files
        .where(
          (e) =>
              (!_favorites || _stars.contains(e)) &&
              (_type == null || e.kind == _type) &&
              e.name.toLowerCase().contains(_query.trim().toLowerCase()),
        )
        .toList();
    if (_sort != null) {
      data.sort(
        (a, b) => switch (_sort!) {
          .name => a.name.compareTo(b.name),
          .date => b.date.compareTo(a.date),
          .kind => a.kind == b.kind ? a.name.compareTo(b.name) : a.kind.index.compareTo(b.kind.index),
        },
      );
    }
    return data;
  }

  void _choose(_Entry? item) => setState(() {
    _current = item;
    _notice = '';
  });

  /// 筛选会默认选中首项，不能沿用旧偏移，否则菜单会操作一条看不见的记录。
  /// 文件等高，按索引比例分配滚动范围即可让首末项贴边，中间项也完整留在视口。
  void _revealRow([_Entry? item]) {
    if (_rows.currentState == null || !_rows.currentState!.hasDimensions) return;
    final position = _rows.currentState!;
    var offset = 0.0;
    if (item != null && position.maxScrollExtent > 0) {
      final visible = _visible;
      final index = visible.indexOf(item);
      if (index > 0) offset = position.maxScrollExtent * (index / (visible.length - 1));
    }
    if (position.offset != offset || position.isScrolling.value) position.jumpTo(offset);
  }

  void _filter({Kind? type, bool favorites = false, String? query}) => setState(() {
    _type = type;
    _favorites = favorites;
    _query = query ?? '';
    _notice = '';
    _current = _visible.firstOrNull;
    _revealRow();
  });

  void _reveal(_Entry item, String notice) {
    _type = null;
    _favorites = false;
    _query = '';
    _current = item;
    _notice = notice;
    if (_sort == null && _files.first == item) {
      _revealRow();
    } else {
      // 新建或撤销可能同时恢复完整文件集，等布局给出新滚动范围。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _current == item) _revealRow(item);
      });
    }
  }

  void _create(Kind kind) => setState(() {
    final suffix = switch (kind) {
      .folder => '',
      .text => '.docx',
      .slide => '.pptx',
      .table => '.xlsx',
    };
    final item = (
      kind: kind,
      name: '新建${kind.label} (${++_serial})$suffix',
      date: '今天',
      size: kind == Kind.folder ? '—' : '0 KB',
    );
    _files.insert(0, item);
    _reveal(item, '已新建 ${item.name}');
  });

  /// 只找文件区里已经挂载的行，排除同一上下文菜单下的浮层命令。
  FocusNode? _rowNode(_Entry item) {
    final key = ValueKey(item.name);
    for (final node in _table.traversalDescendants) {
      final context = node.context;
      if (context?.findAncestorWidgetOfExactType<ContextMenu>()?.key == key &&
          context?.findAncestorWidgetOfExactType<ListTile>() != null) {
        return node;
      }
    }
    return null;
  }

  /// 在原行和命令面板退场之前交接焦点。相邻项按当前筛选、排序计算，而不是按存储顺序。
  void _chooseSuccessor(_Entry item) {
    final visible = _visible;
    final index = visible.indexOf(item);
    final next = visible.elementAtOrNull(index + 1) ?? (index > 0 ? visible[index - 1] : null);
    _current = next;
    if (!_table.hasFocus) return;
    if (next == null) {
      _showAll.requestFocus();
      return;
    }
    _rowNode(next)?.requestFocus();
  }

  void _sortBy(_Sort? sort) {
    if (_sort == sort) return;
    setState(() => _sort = sort);
    // VirtualList 按键迁移后会保留旧视口锚点。等该帧校正结束再定位当前行。
    final item = _current;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _current == item) _revealRow(item);
    });
  }

  void _delete(_Entry item) => setState(() {
    final index = _files.indexOf(item);
    if (index < 0) return;
    _chooseSuccessor(item);
    _removed.add((index: index, item: item));
    _files.removeAt(index);
    _notice = '已删除 ${item.name}';
  });
  void _undo() => setState(() {
    if (_removed.isEmpty) return;
    final last = _removed.removeLast();
    _files.insert(last.index, last.item);
    _reveal(last.item, '已恢复 ${last.item.name}');
  });
  void _star(_Entry item) => setState(() {
    if (_favorites && _stars.contains(item)) _chooseSuccessor(item);
    if (!_stars.add(item)) _stars.remove(item);
    _notice = _stars.contains(item) ? '已添加到收藏夹' : '已取消收藏';
  });

  List<MenuItem> get _new => [
    for (final k in Kind.values) MenuItem(title: k.label, leading: k.glyph(16), onPressed: () => _create(k)),
  ];
  List<MenuItem> get _sorting => [
    for (final s in _Sort.values) ShellMenu.choice(title: s.label, selected: _sort == s, onPressed: () => _sortBy(s)),
    const MenuItem.divider(),
    ShellMenu.choice(title: '默认顺序', selected: _sort == null, onPressed: () => _sortBy(null)),
  ];
  List<MenuItem> get _view => [
    MenuItem(title: '排序方式', children: _sorting),
    const MenuItem.divider(),
    MenuItem(title: '紧凑列表', selected: _compact, onPressed: () => setState(() => _compact = !_compact)),
    MenuItem(title: '详细信息', selected: _details, onPressed: () => setState(() => _details = !_details)),
  ];
  List<MenuItem> _actions(_Entry? item) => [
    MenuItem(
      title: _stars.contains(item) ? '取消收藏' : '添加到收藏夹',
      leading: const WinIcon(.favorite),
      disabled: item == null,
      onPressed: item == null ? null : () => _star(item),
    ),
    MenuItem(
      title: '删除',
      leading: const WinIcon(.delete),
      shortcut: ShellMenu.delete,
      disabled: item == null,
      onPressed: item == null ? null : () => _delete(item),
    ),
    MenuItem(
      title: '撤销删除',
      leading: const WinIcon(.undo),
      shortcut: Shortcut.undo,
      disabled: _removed.isEmpty,
      onPressed: _undo,
    ),
  ];
  List<MenuItem> _context(_Entry item) => [
    MenuItem(title: '查看', children: _view),
    MenuItem(title: '排序方式', children: _sorting),
    const MenuItem.divider(),
    ..._actions(item),
    const MenuItem.divider(),
    MenuItem(title: '新建', children: _new),
    MenuItem(
      title: '属性',
      leading: const WinIcon(.info),
      onPressed: () => setState(() {
        _current = item;
        _details = true;
        _notice = '${item.kind.label} · ${item.date} · ${item.size}';
      }),
    ),
  ];
  List<MenuItem> get _themes => [
    for (final aero in [true, false])
      ShellMenu.choice(
        title: aero ? 'Windows 7' : 'Windows 10',
        selected: _aero == aero,
        onPressed: () => widget.changeVersion(aero),
      ),
    const MenuItem.divider(),
    MenuItem(title: '深色模式', selected: _dark, onPressed: () => widget.changeMode(!_dark)),
  ];
  @override
  Widget build(BuildContext context) {
    final data = _visible;
    // 窗口尺寸变化只调整排版。不要为正在执行的命令换一份 children，
    // 否则菜单栏会按「旧命令已被替换」关闭面板，打断键盘导航。
    final actions = _actions(_current);
    final file = MenuItem(
      title: '文件(F)',
      children: [
        MenuItem(title: '新建', children: _new),
        const MenuItem.divider(),
        ...actions,
      ],
    );
    final edit = MenuItem(title: '编辑(E)', children: actions);
    final view = MenuItem(title: '查看(V)', children: _view);
    final appearance = MenuItem(title: '外观(T)', children: _themes);
    return Builder(
      builder: (context) {
        final size = MediaQuery.sizeOf(context);
        final textScale = MediaQuery.textScalerOf(context).scale(13) / 13;
        final narrow = size.width < 640 * textScale.clamp(1, 1.6);
        final tiny = size.width < 480 * textScale.clamp(1, 1.6);
        final keyboard = MediaQuery.viewInsetsOf(context).bottom;
        final height = size.height - keyboard - MediaQuery.paddingOf(context).vertical;
        final compactHeight = height < 470;
        final host = WinWindow.maybeOf(context);
        // 菜单、工具栏、列头、至少一行结果和状态栏共需五行文字及边距。
        // 可用高度不足时保留菜单和搜索框，把列头和状态栏的位置留给结果。
        final tightSearch = height < 100 + 80 * textScale;
        return Div(
          style: .new(bgColor: _paper),
          child: SafeArea(
            minimum: EdgeInsets.only(bottom: keyboard),
            child: Column(
              children: [
                // 同一帧可能还会移除状态栏，固定工具栏位置以保留选区、组字和焦点。
                if (compactHeight || host != null)
                  const SizedBox.shrink()
                else
                  _caption(tiny, tight: size.width < 244 * textScale),
                SizedBox(
                  width: double.infinity,
                  child: MenuBar(
                    style: .new(vars: {Tokens.menuBarItem: WinMenuBarThemeData(globalShortcuts: host?.active ?? true)}),
                    items: [file, if (!tiny) edit, view, appearance],
                  ),
                ),
                _toolbar(narrow, tiny, fixedSearch: !narrow && size.width >= 860, tight: tightSearch),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!narrow) _sidebar(size.width >= 900 ? 190 : 150),
                      Expanded(
                        child: Focus(
                          focusNode: _table,
                          canRequestFocus: false,
                          includeSemantics: false,
                          child: _list(
                            data,
                            narrow,
                            size.width >= 1020,
                            textScale,
                            showHeader: !tightSearch && (data.isNotEmpty || !compactHeight),
                          ),
                        ),
                      ),
                      if (_details && size.width >= 1020) _inspector(_current),
                    ],
                  ),
                ),
                if (!tightSearch) _status(data.length, narrow),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _caption(bool tiny, {required bool tight}) => Div(
    style: .new(
      minHeight: 44,
      padding: .symmetric(horizontal: tight ? 10 : 14, vertical: 6),
      bgColor: _dark ? const Color(0xff272727) : _paper,
      gradient: !_aero
          ? null
          : LinearGradient(
              angle: 180,
              colors: _dark
                  ? const [Color(0xff334b61), Color(0xff233443)]
                  : const [Color(0xffc8e5ff), Color(0xffeaf5ff), Color(0xffb1d3ef)],
            ),
    ),
    child: Row(
      spacing: tight ? 6 : 10,
      children: [
        // 大字号小窗口优先保留标题和切换按钮，隐藏重复的文件夹装饰。
        if (!tight) Kind.folder.glyph(22),
        Expanded(
          child: Text(
            tiny ? '文档' : '项目资料库',
            style: .new(fontWeight: .w500, maxLines: 1, textOverflow: .ellipsis),
          ),
        ),
        if (!tiny) ...[
          Radio.toggle(
            toggleable: false,
            key: const Key('win7'),
            label: 'Windows 7',
            value: _aero,
            onChanged: (_) => widget.changeVersion(true),
          ),
          Radio.toggle(
            toggleable: false,
            key: const Key('win10'),
            label: 'Windows 10',
            value: !_aero,
            onChanged: (_) => widget.changeVersion(false),
          ),
          Div(style: .new(width: 1, height: 16, bgColor: _line)),
        ] else
          Button(
            key: const Key('swap'),
            onTap: (_) => widget.changeVersion(!_aero),
            style: tight
                ? const Style(minWidth: 64, padding: EdgeInsets.symmetric(horizontal: 4, vertical: 3), fontSize: 12)
                : null,
            semanticLabel: _aero ? '切到 Windows 10' : '切到 Windows 7',
            child: tight ? (_aero ? 'Win10' : 'Win7') : (_aero ? '切到 Win10' : '切到 Win7'),
          ),
        Switch(key: const Key('dark'), label: '深色', value: _dark, onChanged: widget.changeMode),
      ],
    ),
  );

  Widget _toolbar(bool narrow, bool tiny, {required bool fixedSearch, required bool tight}) => Div(
    style: .new(
      padding: .symmetric(horizontal: 10, vertical: tight ? 4 : 10),
      bgColor: _dark ? const Color(0xff2d2d2d) : const Color(0xfff6f6f6),
      gradient: !_aero || _dark
          ? null
          : const LinearGradient(
              angle: 180,
              colors: [Color(0xfffbfdff), Color(0xffe8f2fc), Color(0xffe1edf9), Color(0xffeff6fd)],
              stops: [0, .49, .5, 1],
            ),
      options: _aero ? null : WinComponents.nativeLines,
      border: .only(
        borderTop: .new(borderColor: _line),
        borderBottom: .new(borderColor: _line),
      ),
    ),
    child: Row(
      spacing: 8,
      children: [
        PopupMenu(
          key: const Key('new'),
          menus: _new,
          child: const Button(type: .primary, style: Style(minWidth: 60), child: _MenuLabel('新建')),
        ),
        if (!tiny)
          PopupMenu(
            key: const Key('sort'),
            menus: _sorting,
            child: Button(child: _MenuLabel(_sort?.label ?? '排序方式')),
          ),
        if (!narrow) ...[
          Button(key: const Key('undo'), disabled: _removed.isEmpty, onTap: (_) => _undo(), child: '撤销删除'),
          const Spacer(),
          Checkbox.toggle(
            key: const Key('compact'),
            label: '紧凑列表',
            value: _compact,
            onChanged: (v) => setState(() => _compact = v),
          ),
          const SizedBox(width: 4),
        ],
        // flex 为零时使用固定宽度。保留同一个输入根、组字候选、选区和撤销栈。
        Expanded(
          key: const Key('search-slot'),
          flex: fixedSearch ? 0 : 3,
          child: SizedBox(width: 280, child: _search()),
        ),
      ],
    ),
  );

  Widget _search() => Input(
    key: const Key('search'),
    placeholder: '搜索项目文档',
    value: _query,
    themeData: WinInputThemeData(clearable: true, prefix: WinIcon(.search, color: _muted)),
    onChanged: (value) => _filter(query: value, type: _type, favorites: _favorites),
  );

  Widget _sidebar(double width) {
    Widget link(String label, Widget icon, {Kind? type, bool pinned = false}) => ListTile(
      title: label,
      leading: icon,
      selected: _type == type && _favorites == pinned,
      style: _compact ? const .new(minHeight: 26, padding: .symmetric(horizontal: 8, vertical: 2)) : null,
      onTap: (_) => _filter(type: type, favorites: pinned),
    );
    return Div(
      style: .new(
        width: width,
        padding: const .symmetric(vertical: 14, horizontal: 6),
        options: _aero ? null : WinComponents.nativeLines,
        border: .only(borderRight: .new(borderColor: _line)),
      ),
      child: Scroll(
        children: [
          link('项目文档', WinIcon(.folder, size: 19, color: _blue)),
          link('收藏夹', const WinIcon(.favorite, size: 19, color: Color(0xffefaf20)), pinned: true),
          Div(
            style: .new(height: 1, margin: const .all(10), bgColor: _line, width: '100%'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 0, 8),
            child: Text('文件类型', style: .new(color: _blue)),
          ),
          for (final k in Kind.values) link(k.label, k.glyph(18), type: k),
        ],
      ),
    );
  }

  Widget _list(List<_Entry> data, bool narrow, bool wide, double textScale, {required bool showHeader}) {
    Map<Key, int>? indices;
    // 放大文字后仍要读出 KB / MB，表头和数据行共用同一个自适应列宽。
    final sizeWidth = (textScale * 52).clamp(64.0, 104.0);

    // 连续「新建」的文件只有编号不同。名字列放不下时先保留编号；
    // 不改变筛选、菜单、读屏所用的全名，也不让文本换行破坏等高滚动。
    Widget fileName(String name) {
      Text line(String value) => Text(value, style: .new(maxLines: 1, textOverflow: .ellipsis));
      final number = name.lastIndexOf(' (');
      if (number < 0) return line(name);
      final end = name.indexOf(')', number) + 1;
      return LayoutBuilder(
        builder: (context, bounds) {
          if (bounds.maxWidth >= 13 * textScale * end) return line(name);
          return Div(
            // 内核的 exclude 会排除节点自身。由外层保留完整名称，只隐藏拆分过的可见文字。
            semantics: .new(label: name),
            child: Div(
              semantics: const .new(exclude: true),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: line(name.substring(0, number))),
                  Div(
                    style: .new(maxWidth: bounds.maxWidth),
                    child: line(name.substring(number, end)),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    Widget columns(String name, String date, String kind, String size, {bool header = false, bool starred = false}) {
      Widget cell(String value, {bool alignEnd = false}) => Text(
        value,
        style: .new(
          color: header ? _blue : _muted,
          textOverflow: .ellipsis,
          maxLines: 1,
          textAlign: alignEnd ? TextAlign.end : null,
        ),
      );
      return Row(
        spacing: 10,
        children: [
          Expanded(
            flex: 7,
            child: Row(
              children: [
                Flexible(child: header ? cell(name) : fileName(name)),
                if (starred)
                  const Padding(
                    padding: EdgeInsets.only(left: 6),
                    child: WinIcon(.favorite, size: 14, color: Color(0xffe6a015)),
                  ),
              ],
            ),
          ),
          if (!narrow) Expanded(flex: 5, child: cell(date)),
          if (wide) Expanded(flex: 4, child: cell(kind)),
          SizedBox(width: sizeWidth, child: cell(size, alignEnd: true)),
        ],
      );
    }

    return Column(
      children: [
        // 矮窗的空结果无需列标题，优先让重新显示文件的动作完整可见。
        if (showHeader)
          Div(
            style: .new(
              padding: const EdgeInsets.fromLTRB(43, 10, 15, 10),
              options: _aero ? null : WinComponents.nativeLines,
              border: .only(borderBottom: .new(borderColor: _line)),
            ),
            child: columns('名称', '修改日期', '类型', '大小', header: true),
          ),
        if (data.isEmpty)
          Expanded(
            child: Center(
              child: Scroll(
                primary: false,
                children: [
                  Wrap(
                    direction: showHeader ? Axis.vertical : Axis.horizontal,
                    alignment: .center,
                    crossAxisAlignment: .center,
                    spacing: 12,
                    children: [
                      Text(showHeader ? '此视图没有匹配的文件' : '无匹配项', style: .new(color: _muted)),
                      Button(focusNode: _showAll, onTap: (_) => _filter(), child: '查看全部'),
                    ],
                  ),
                ],
              ),
            ),
          )
        else
          Expanded(
            child: KeyedSubtree(
              key: const ValueKey('project-rows'),
              child: Scroll(
                keepOffset: false,
                key: _rows,
                children: [
                  VirtualList.builder(
                    padding: _rowPadding,
                    itemCount: data.length,
                    // 仅设置 key 无法让懒列表在重排时迁移已有行，菜单退场后会找不到原焦点。
                    findChildIndexCallback: (key) =>
                        (indices ??= {for (var i = 0; i < data.length; i++) ValueKey(data[i].name): i})[key],
                    itemBuilder: (context, index) {
                      final item = data[index];
                      return ContextMenu(
                        key: ValueKey(item.name),
                        getMenus: () => _context(item),
                        onOpenChanged: (open) {
                          if (open && mounted && item != _current) _choose(item);
                        },
                        child: Div(
                          event: .new(
                            behavior: .deferToChild,
                            onPointerDown: (e) {
                              if (e.buttons == kSecondaryMouseButton && _current != item) _choose(item);
                            },
                          ),
                          child: ListTile(
                            selected: item == _current,
                            style: _compact
                                ? const .new(minHeight: 26, padding: .symmetric(horizontal: 8, vertical: 2))
                                : null,
                            leading: item.kind.glyph(),
                            title: columns(
                              item.name,
                              item.date,
                              item.kind.label,
                              item.size,
                              starred: _stars.contains(item),
                            ),
                            onTap: (_) => _choose(item),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _inspector(_Entry? entry) => Div(
    style: .new(
      width: 224,
      padding: const .symmetric(horizontal: 20, vertical: 14),
      options: _aero ? null : WinComponents.nativeLines,
      border: .only(borderLeft: .new(borderColor: _line)),
    ),
    child: entry == null
        ? const Text('未选中任何项目')
        : Scroll(
            children: [
              Text('详细信息', style: .new(color: _blue)),
              Padding(
                padding: const EdgeInsets.only(top: 30, bottom: 18),
                child: Center(child: entry.kind.glyph(84)),
              ),
              Text(
                entry.name,
                style: .new(fontSize: 15, fontWeight: .w600, textAlign: .center),
              ),
              const SizedBox(height: 6),
              Text(
                entry.kind.label,
                style: .new(color: _muted, textAlign: .center),
              ),
              Div(
                style: .new(height: 1, bgColor: _line, margin: const .symmetric(vertical: 20), width: '100%'),
              ),
              for (final meta in [('修改日期', entry.date), ('大小', entry.size)])
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(meta.$1, style: .new(color: _muted)),
                      Text(meta.$2),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Button(
                key: const Key('star'),
                onTap: (_) => _star(entry),
                block: true,
                child: _stars.contains(entry) ? '取消收藏' : '添加到收藏夹',
              ),
              const SizedBox(height: 14),
              PopupMenu(
                menus: _context(entry),
                child: const Button(block: true, child: _MenuLabel('更多操作')),
              ),
            ],
          ),
  );

  Widget _status(int count, bool narrow) => Div(
    style: .new(
      padding: const .symmetric(horizontal: 14, vertical: 6),
      bgColor: .new(
        _dark
            ? 0xff292929
            : _aero
            ? 0xffeaf4fd
            : 0xfff5f5f5,
      ),
      options: _aero ? null : WinComponents.nativeLines,
      border: .only(borderTop: .new(borderColor: _line)),
    ),
    child: Row(
      spacing: 14,
      children: [
        Text('$count 个项目', key: const Key('count')),
        Expanded(
          child: Text(
            _notice.isNotEmpty ? _notice : _current?.name ?? '未选择',
            key: const Key('status'),
            style: .new(color: _blue, maxLines: 1, textOverflow: .ellipsis),
          ),
        ),
        if (!narrow) Text('右键或长按查看操作    ·    Alt + F 文件菜单', style: .new(color: _muted)),
      ],
    ),
  );
}
