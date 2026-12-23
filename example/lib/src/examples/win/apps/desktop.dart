part of '../index.dart';

class _Explorer extends StatefulWidget {
  const _Explorer({required this.apps, required this.initial});
  final _Programs apps;
  final _Entry initial;
  @override
  State<_Explorer> createState() => _ExplorerState();
}

class _ExplorerState extends State<_Explorer> {
  static const _folders = <_Entry, List<_Entry>>{
    .computer: [.user, .folder, .docs, .downloads, .pictures, .music, .videos, .network, .recycle],
    .folder: [.docs, .pictures, .downloads, .document, .wallpaper, .notepad, .code],
    .user: [.docs, .downloads, .pictures, .music, .videos],
    .docs: [.document, .word, .excel, .powerpoint],
    .downloads: [.wallpaper, .flutter],
    .pictures: [.wallpaper, .photos],
    .network: [],
    .recycle: [],
    .videos: [],
    .music: [],
  };
  late final _history = [widget.initial];
  bool _grid = false;

  void _visit(_Entry entry) {
    if (!_folders.containsKey(entry)) {
      widget.apps.open(entry);
    } else if (_history.last != entry) {
      setState(() => _history.add(entry));
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = _history.last;
    final items = _folders[location]!;
    final path = location == _Entry.folder ? '快速访问' : location.title;
    return _workspace(
      [
        _action(
          '←',
          () => setState(() {
            if (_history.length > 1) {
              _history.removeLast();
            } else {
              _history[0] = _Entry.computer;
            }
          }),
          key: const ValueKey('explorer-back'),
        ),
        _action('此电脑', () => _visit(.computer)),
        _action('快速访问', () => _visit(.folder)),
        _action(_grid ? '详细信息' : '大图标', () => setState(() => _grid = !_grid)),
      ],
      LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (box.maxWidth >= 500)
              ElView(
                style: const ElStyle(width: 156, bgColor: Color(0xfff8f8f8)),
                child: ElScroll(
                  children: [
                    for (final entry in const [
                      _Entry.user,
                      _Entry.docs,
                      _Entry.downloads,
                      _Entry.pictures,
                      _Entry.network,
                      _Entry.recycle,
                    ])
                      _appRow(entry, () => _visit(entry)),
                  ],
                ),
              ),
            Expanded(
              child: ElScroll(
                key: ValueKey(location),
                children: [
                  _heading(path, detail: items.isEmpty ? '此位置为空' : '${items.length} 个项目'),
                  if (_grid)
                    Wrap(
                      children: [
                        for (final item in items)
                          ElView(
                            style: const ElStyle(
                              width: 104,
                              height: 94,
                              alignment: .center,
                              onHover: ElStyle(bgColor: Color(0xffe5f3ff)),
                            ),
                            event: ElEvent(onTap: (_) => _visit(item)),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 4,
                              children: [item.icon(46), _label(item.caption, size: 12)],
                            ),
                          ),
                      ],
                    )
                  else
                    for (final item in items)
                      _appRow(
                        item,
                        () => _visit(item),
                        key: ValueKey('file-${item.name}'),
                        trailing: _label(
                          _folders.containsKey(item)
                              ? '文件夹'
                              : switch (item) {
                                  _Entry.document => '文本文件',
                                  _Entry.wallpaper => '图片',
                                  _ => '应用',
                                },
                          color: _muted,
                          size: 11,
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskManager extends StatelessWidget {
  const _TaskManager(this.windows);
  final WinWindowController windows;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: windows,
    builder: (context, _) => ElScroll(
      children: [
        _heading('应用 (${windows.windows.length})', detail: '选择窗口可切换到前台'),
        for (final w in windows.windows)
          _appRow(
            w.id as _Entry,
            w.activate,
            subtitle: w.minimized
                ? '已最小化'
                : w == windows.active
                ? '前台'
                : '运行中',
            trailing: _action('结束任务', w.close, key: ValueKey('end-${(w.id as _Entry).name}')),
          ),
      ],
    ),
  );
}

class _Settings extends StatelessWidget {
  const _Settings(this.apps);
  final _Programs apps;
  @override
  Widget build(BuildContext context) {
    final prefs = apps.preferences;
    Widget toggle(String title, bool enabled, VoidCallback change) => ElView(
      key: ValueKey("toggle-$title"),
      style: const ElStyle(
        height: 50,
        alignment: .centerLeft,
        padding: EdgeInsets.symmetric(horizontal: 16),
        onHover: ElStyle(bgColor: _paper),
      ),
      event: ElEvent(onTap: (_) => change()),
      child: Row(
        children: [
          Expanded(child: _label(title)),
          _label(enabled ? '开' : '关', color: _muted),
          ElView(
            style: ElStyle(
              width: 42,
              height: 20,
              margin: const EdgeInsets.only(left: 10),
              padding: const EdgeInsets.all(3),
              alignment: enabled ? .centerRight : .centerLeft,
              borderRadius: BorderRadius.circular(12),
              bgColor: enabled ? _blue : _muted,
            ),
            child: ElView(
              style: ElStyle(
                width: 14,
                height: 14,
                bgColor: const Color(0xffffffff),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
    return ValueListenableBuilder(
      valueListenable: prefs,
      builder: (context, p, _) => ElScroll(
        children: [
          _heading('个性化', detail: '更改当前桌面的外观'),
          ElView(
            style: ElStyle(
              height: 110,
              margin: const EdgeInsets.symmetric(horizontal: 16),
              bgColor: _blue,
              backgroundImage: p.wallpaper
                  ? const DecorationImage(image: AssetImage('assets/desktop.jpg'), fit: BoxFit.cover)
                  : null,
            ),
          ),
          toggle('使用桌面壁纸', p.wallpaper, () => prefs.value = (wallpaper: !p.wallpaper, icons: p.icons, clock: p.clock)),
          toggle('显示桌面图标', p.icons, () => prefs.value = (wallpaper: p.wallpaper, icons: !p.icons, clock: p.clock)),
          toggle('显示日期和时间', p.clock, () => prefs.value = (wallpaper: p.wallpaper, icons: p.icons, clock: !p.clock)),
          _appRow(.manager, () => apps.open(.manager), subtitle: '管理已打开的应用'),
        ],
      ),
    );
  }
}

class _Store extends StatefulWidget {
  const _Store(this.apps);
  final _Programs apps;
  @override
  State<_Store> createState() => _StoreState();
}

class _StoreState extends State<_Store> {
  static const _catalog = <String, List<_Entry>>{
    '首页': [
      .flutter,
      .calculator,
      .notepad,
      .edge,
      .photos,
      .mail,
      .code,
      .webstorm,
      .studio,
      .git,
      .github,
      .calendar,
      .terminal,
      .word,
      .excel,
      .powerpoint,
    ],
    '开发工具': [.flutter, .code, .webstorm, .studio, .git, .github, .terminal],
    '效率': [.calculator, .notepad, .calendar, .word, .excel, .powerpoint, .mail],
  };
  String _tab = '首页';

  @override
  Widget build(BuildContext context) {
    final stress = _tab == '百万列表';
    final entries = _catalog[_tab] ?? _catalog['首页']!;
    return _workspace(
      [
        for (final name in [..._catalog.keys, '百万列表'])
          _action(name, () => setState(() => _tab = name), active: name == _tab),
      ],
      ElScroll.sliver(
        key: ValueKey('catalog-$_tab'),
        slivers: [
          if (!stress)
            SliverToBoxAdapter(
              child: ElView(
                style: const ElStyle(
                  height: 128,
                  bgColor: Color(0xff003a68),
                  padding: EdgeInsets.all(18),
                  alignment: .centerLeft,
                  backgroundImage: DecorationImage(image: AssetImage('assets/desktop.jpg'), fit: BoxFit.cover),
                ),
                event: ElEvent(onTap: (_) => widget.apps.open(.flutter)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: [
                    _label('探索 base_ui', size: 24, bold: true, color: const Color(0xffffffff)),
                    _label('打开交互式组件展厅   →', color: const Color(0xffffffff)),
                  ],
                ),
              ),
            ),
          ElSliverList.builder(
            itemCount: stress ? 1000000 : entries.length,
            itemBuilder: (context, index) {
              final app = entries[index % entries.length];
              return _appRow(
                app,
                () => widget.apps.open(app),
                subtitle: stress ? '第 ${index + 1} 项 / 1,000,000' : '已安装',
                trailing: _label('打开', color: _blue),
              );
            },
          ),
        ],
      ),
    );
  }
}
