part of 'app.dart';

class const _QuickCommands({required final ExplorerModel model, required final GlobalKey<_ExplorerState> owner})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final fs = model.files;
    final tint = model.prefs.accentOnWindows ? const Color(0xffffffff) : model.prefs.foreground;
    Widget divider() => Div(
      style: .new(bgColor: tint.withValues(alpha: .26)),
      child: const SizedBox(width: 1, height: 16),
    );
    final tools = model.searching
        ? _Tab.search
        : model.trash
        ? _Tab.trash
        : model.archive != null || model.count == 1 && model.current?.kind == .archive
        ? _Tab.archive
        : null;
    return LayoutBuilder(
      builder: (context, box) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          divider(),
          WinCommandButton(
            style: const .new(height: 24, width: 22),
            tooltip: '属性 (Alt+Enter)',
            onPressed: () => owner.currentState?.commands.properties(),
            child: const WinStockIcon(.properties),
          ),
          WinCommandButton(
            key: const ValueKey('quick-new-folder'),
            style: const .new(height: 24, width: 22),
            tooltip: '新建文件夹 (Ctrl+Shift+N)',
            onPressed: model.folder.writable ? () => owner.currentState?.commands.create() : null,
            child: const ShellIcon('folder', size: 16),
          ),
          WinMenuButton(
            style: const .new(width: 20, height: 24),
            tooltip: '快速访问工具栏',
            items: [
              MenuItem(title: fs.undoLabel, disabled: !fs.canUndo, onPressed: fs.undo, shortcut: Shortcut.undo),
              MenuItem(title: fs.redoLabel, disabled: !fs.canRedo, onPressed: fs.redo, shortcut: Shortcut.redo),
              const MenuItem.divider(),
              MenuItem(title: '新建窗口', onPressed: () => owner.currentState?.newWindow()),
              MenuItem(title: '更改文件夹和搜索选项', onPressed: () => owner.currentState?._ribbon.currentState?.options()),
            ],
            child: WinIcon(.down, size: 10, color: tint),
          ),
          divider(),
          const SizedBox(width: 7),
          if (tools != null && box.maxWidth >= 354)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 9),
              child: WinCommandButton(
                key: ValueKey('ribbon-context-${tools.name}'),
                onPressed: () => owner.currentState?._ribbon.currentState?.show(tools),
                style: .new(
                  height: 28,
                  width: tools == .archive ? 142 : 100,
                  bgColor: tools.contextColor(model.prefs.dark),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(switch (tools) {
                    .archive => '压缩的文件夹工具',
                    .trash => '回收站工具',
                    _ => '搜索工具',
                  }, style: .new(fontSize: 12, color: model.prefs.foreground)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum _Tab {
  home('主页'),
  share('共享'),
  view('查看'),
  pc('计算机'),
  trash('管理'),
  archive('提取'),
  search('搜索');

  const _Tab(this.text);
  final String text;

  Color? contextColor(bool dark) => switch (this) {
    .archive => Color(dark ? 0xff6c5040 : 0xffffd59e),
    .trash || .search => Color(dark ? 0xff6c4051 : 0xffffd1e9),
    _ => null,
  };
}

class const _Ribbon({super.key, required final _ExplorerState owner, required final Widget child})
    extends StatefulWidget {
  @override
  State<_Ribbon> createState() => _RibbonState();
}

class _RibbonState extends State<_Ribbon> {
  _ExplorerState get owner => widget.owner;
  ExplorerModel get model => owner.model;
  FileStore get fs => model.files;
  DesktopPreferences get prefs => owner.prefs;
  FileCommands get commands => owner.commands;
  Color get ink => owner.ink;
  Color get _blue => Color(owner.dark ? 0xff6cb9ff : 0xff1872b5);
  Color get _surface => Color(owner.dark ? 0xff292929 : 0xfff5f6f7);
  _Tab? _tab;
  bool _pinned = false;
  bool _wasSearching = false;
  Entry? get _archive => commands.single?.kind == .archive ? commands.single : model.archive;
  List<_Tab> get _tabs => [
    if (model.computer) _Tab.pc else ...[_Tab.home, if (!model.trash) _Tab.share],
    _Tab.view,
    if (model.trash) _Tab.trash,
    if (!model.trash && _archive != null) _Tab.archive,
    if (model.searching) _Tab.search,
  ];

  void toggle() => setState(() {
    _pinned = !_pinned;
    _tab = _pinned
        ? _tab ??
              (model.searching
                  ? .search
                  : model.archive != null
                  ? .archive
                  : _tabs.first)
        : null;
  });
  bool dismiss() {
    if (_tab == null || _pinned) return false;
    setState(() => _tab = null);
    return true;
  }

  void show(_Tab item) {
    if (_tabs.contains(item)) setState(() => _tab = item);
  }

  /// 临时展开时，提交命令先收起面板，不遮住新建项目的行内编辑器。固定时保留功能区。
  VoidCallback? _invoke(VoidCallback? action) => action == null
      ? null
      : () {
          dismiss();
          action();
        };

  Future<void> options() async {
    var computer = prefs.openThisPC,
        single = prefs.singleClick,
        recent = prefs.showRecent,
        extensions = prefs.showExtensions,
        hidden = prefs.showHidden;
    final yes = await WinDialog.show<bool>(
      context,
      width: 408,
      builder: (context) => StatefulBuilder(
        builder: (context, change) => WinDialog(
          title: '文件夹选项',
          icon: const ShellIcon('folder', size: 16),
          actions: [
            Button(autofocus: true, onTap: (_) => Navigator.pop(context, true), child: '确定'),
            Button(onTap: (_) => Navigator.pop(context, false), child: '取消'),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('打开文件资源管理器时打开:'),
              const SizedBox(height: 8),
              Radio.toggle(
                toggleable: false,
                value: !computer,
                label: '快速访问',
                onChanged: (_) => change(() => computer = false),
              ),
              const SizedBox(height: 6),
              Radio.toggle(
                toggleable: false,
                value: computer,
                label: '此电脑',
                onChanged: (_) => change(() => computer = true),
              ),
              const SizedBox(height: 18),
              const Text('打开项目的方式'),
              const SizedBox(height: 8),
              Radio.toggle(
                toggleable: false,
                value: single,
                label: '通过单击打开项目',
                onChanged: (_) => change(() => single = true),
              ),
              const SizedBox(height: 6),
              Radio.toggle(
                toggleable: false,
                value: !single,
                label: '通过双击打开项目',
                onChanged: (_) => change(() => single = false),
              ),
              const SizedBox(height: 18),
              Checkbox.toggle(value: recent, label: '在“快速访问”中显示最近使用的文件', onChanged: (v) => change(() => recent = v)),
              const SizedBox(height: 7),
              Checkbox.toggle(value: extensions, label: '显示文件扩展名', onChanged: (v) => change(() => extensions = v)),
              const SizedBox(height: 7),
              Checkbox.toggle(value: hidden, label: '显示隐藏的文件和文件夹', onChanged: (v) => change(() => hidden = v)),
            ],
          ),
        ),
      ),
    );
    if (!mounted || yes != true) return;
    prefs.update((p) {
      p.openThisPC = computer;
      p.singleClick = single;
      p.showRecent = recent;
      p.showExtensions = extensions;
      p.showHidden = hidden;
    });
  }

  void _settings(String page) => owner.session.launch(.settings, page: page);
  void _help() => owner.session.launch(.edge, page: 'explorer');

  List<MenuItem> _fileMenu() => [
    MenuItem(
      title: '打开新窗口(N)',
      shortcut: const Shortcut(.keyN, control: true),
      leading: const ShellIcon('explorer', size: 16),
      onPressed: owner.newWindow,
    ),
    MenuItem(
      title: '打开命令提示符(P)',
      leading: const ShellIcon('terminal', size: 16),
      onPressed: () => owner.session.launch(.terminal, file: model.folder, newWindow: true),
    ),
    MenuItem(title: '更改文件夹和搜索选项(O)', leading: const WinIcon(.settings), onPressed: options),
    const MenuItem.divider(),
    MenuItem(
      title: '常用位置',
      children: [
        for (final item in [fs.quick, fs.computer, ...fs.pinned, fs.recycle])
          MenuItem(title: item.name, leading: ShellIcon.entry(item), onPressed: () => owner.open(item)),
      ],
    ),
    MenuItem(title: '帮助(H)', onPressed: _help, shortcut: const Shortcut(.f1)),
    const MenuItem.divider(),
    MenuItem(
      title: '关闭(C)',
      shortcut: const Shortcut(.keyW, control: true),
      leading: const WinIcon(.close),
      onPressed: owner.window?.close,
    ),
  ];

  /// “复制到/移动到”直接调用共享存储，不破坏原来的剪贴板。
  List<MenuItem> _destinations({required bool move}) => [
    for (final target in {...fs.favorites, ...fs.pinned, ...fs.drives})
      MenuItem(
        title: target.name,
        leading: ShellIcon.entry(target),
        disabled: model.selected.any((e) => e == target || target.ancestors.contains(e) || move && e.parent == target),
        onPressed: () => commands.sendTo(target, move: move),
      ),
  ];

  Widget _group(String label, List<Widget> children) => Div(
    style: .new(
      height: 89,
      padding: const .symmetric(horizontal: 5),
      options: WinComponents.nativeLines,
      border: .only(borderRight: .new(borderColor: owner.edge)),
    ),
    child: Column(
      children: [
        SizedBox(
          height: 69,
          child: Row(mainAxisSize: MainAxisSize.min, children: children),
        ),
        const Spacer(),
        Text(label, style: .new(color: owner.muted, fontSize: 11, lineHeight: 1.15, maxLines: 1)),
        const SizedBox(height: 2),
      ],
    ),
  );

  Widget _big(
    String label,
    WinSymbol symbol,
    VoidCallback? onPressed, {
    Color? color,
    List<MenuItem>? items,
    Widget? icon,
    bool selected = false,
    String? tooltip,
  }) {
    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child:
                icon ??
                switch (symbol) {
                  .pin => const WinStockIcon(.pin, size: 30),
                  .unpin => const WinStockIcon(.unpin, size: 30),
                  .copy => const WinStockIcon(.copy, size: 30),
                  .paste => const WinStockIcon(.paste, size: 30),
                  .document => const WinStockIcon(.document, size: 30),
                  _ => WinIcon(symbol, size: 27, color: color ?? _blue),
                },
          ),
        ),
        SizedBox(height: items != null && label.contains('\n') ? 2 : 4),
        Text(
          label,
          style: .new(
            fontSize: 11.5,
            lineHeight: 1.2,
            color: ink,
            textAlign: .center,
            maxLines: 2,
            textOverflow: .ellipsis,
          ),
        ),
        if (items != null) WinIcon(.down, size: 9, color: ink),
      ],
    );
    final width = math.max(52.0, label.split('\n').map((s) => s.length * 13.0 + 10).reduce(math.max));
    if (items != null) {
      return WinMenuButton(
        key: ValueKey('ribbon-$label'),
        style: .new(height: 67, width: width),
        tooltip: tooltip,
        items: items,
        disabled: onPressed == null && items.isEmpty,
        semanticLabel: label,
        child: child,
      );
    }
    return WinCommandButton(
      key: ValueKey('ribbon-$label'),
      style: .new(height: 67, width: width),
      tooltip: tooltip,
      selected: selected,
      onPressed: _invoke(onPressed),
      child: child,
    );
  }

  Widget _small(String label, WinSymbol icon, VoidCallback? action, {bool selected = false, double width = 104}) =>
      WinCommandButton(
        key: ValueKey('ribbon-$label'),
        style: .new(width: width, height: 22),
        selected: selected,
        onPressed: _invoke(action),
        child: Row(
          children: [
            const SizedBox(width: 4),
            WinIcon(icon, color: _blue, size: 14),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: .new(fontSize: 12, color: ink, maxLines: 1, textOverflow: .ellipsis),
              ),
            ),
          ],
        ),
      );

  Widget _stack(List<Widget> children) => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: children,
  );

  List<Widget> _home() {
    final cmd = commands;
    final item = cmd.single;
    final pin = item?.folder == true ? item! : model.folder;
    final pinned = fs.pinned.contains(pin);
    return [
      Stack(
        children: [
          _group('剪贴板', [
            _big(
              pinned ? '取消固定' : '固定到\n快速访问',
              pinned ? .unpin : .pin,
              pin.kind == .folder ? () => fs.pin(pin, !pinned) : null,
            ),
            _big('复制', .copy, cmd.canCopy ? cmd.copy : null, tooltip: '复制 (Ctrl+C)'),
            _big('粘贴', .paste, cmd.canPaste ? cmd.paste : null, tooltip: '粘贴 (Ctrl+V)'),
            _stack([
              _small('剪切', .cut, cmd.editable ? () => cmd.copy(cut: true) : null),
              _small('撤销', .undo, fs.canUndo ? fs.undo : null),
              _small('重做', .redo, fs.canRedo ? fs.redo : null),
            ]),
          ]),
          Positioned(
            right: 2,
            bottom: 0,
            child: WinCommandButton(
              key: const ValueKey('ribbon-clipboard-history'),
              tooltip: '剪贴板历史记录 (Ctrl+Alt+V)',
              style: const .new(width: 20, height: 18),
              onPressed: _invoke(() => owner.session.show(.clipboard)),
              child: WinIcon(.paste, size: 12, color: owner.muted),
            ),
          ),
        ],
      ),
      _group('组织', [
        _big(
          '移动到',
          .folder,
          null,
          icon: const WinStockIcon(.moveTo, size: 30),
          items: cmd.editable ? _destinations(move: true) : [],
        ),
        _big(
          '复制到',
          .copy,
          null,
          icon: const WinStockIcon(.copyTo, size: 30),
          items: cmd.canCopy ? _destinations(move: false) : [],
        ),
        _big(
          '删除',
          .close,
          cmd.editable || model.trash && model.count > 0 ? cmd.remove : null,
          icon: const WinStockIcon(.remove, size: 30),
        ),
        _big('重命名', .rename, item != null && cmd.editable ? () => owner.rename(item) : null),
      ]),
      _group('新建', [
        _big(
          '新建\n文件夹',
          .newFolder,
          model.folder.writable ? cmd.create : null,
          icon: const ShellIcon('folder', size: 30),
          tooltip: '新建文件夹 (Ctrl+Shift+N)',
        ),
        _big('新建项目', .document, null, items: model.folder.writable ? cmd.newItems : []),
      ]),
      _group('打开', [
        _big('属性', .check, cmd.properties, icon: const WinStockIcon(.properties, size: 30)),
        _big('打开', .forward, item == null ? null : () => owner.open(item)),
      ]),
      _selectGroup(),
    ];
  }

  Widget _selectGroup() => _group('选择', [
    _stack([
      _small('全部选择', .check, model.selectAll),
      _small('全部取消', .close, () => model.select([])),
      _small('反向选择', .sync, model.invert),
    ]),
  ]);

  List<Widget> _view() {
    Widget mode(ExplorerLayout v) => _small(
      v.title,
      switch (v) {
        .details => .details,
        .list => .list,
        .content => .document,
        .tiles => .tiles,
        _ => .picture,
      },
      () => owner.changeView(v),
      selected: !model.grouped && model.layout == v,
      width: 96,
    );
    Widget check(String label, bool value, ValueChanged<bool> onChanged) => SizedBox(
      height: 22,
      width: 138,
      child: Checkbox.toggle(value: value, label: label, onChanged: onChanged),
    );
    return [
      _group('窗格', [
        _big('导航\n窗格', .list, owner.toggleTree, selected: owner.treeVisible),
        _stack([
          _small('预览窗格', .preview, () => owner.setPane(.preview), selected: owner.secondary == .preview),
          _small('详细信息窗格', .details, () => owner.setPane(.details), selected: owner.secondary == .details),
        ]),
      ]),
      _group('布局', [
        _stack([mode(.huge), mode(.small), mode(.tiles)]),
        _stack([mode(.large), mode(.list), mode(.content)]),
        _stack([mode(.medium), mode(.details)]),
      ]),
      _group('当前视图', [_big('排序方式', .list, null, items: owner.sortItems), _big('刷新', .refresh, model.refresh)]),
      _group('显示/隐藏', [
        _stack([
          check('项目复选框', owner.checks, (_) => owner.toggleChecks()),
          check('文件扩展名', prefs.showExtensions, (v) => prefs.update((p) => p.showExtensions = v)),
          check('隐藏的项目', prefs.showHidden, (v) => prefs.update((p) => p.showHidden = v)),
        ]),
      ]),
      _group('选项', [_big('选项', .settings, options)]),
    ];
  }

  Future<void> _share() async {
    final folder = fs.network.children.first.children.first;
    final result = await commands.sendTo(folder);
    if (mounted && result != null && result.isNotEmpty) {
      owner.session.notice('共享文档', '已将 ${result.length} 个项目复制到网络中的共享文档。', source: .explorer);
    }
  }

  List<Widget> _groups(_Tab tab) {
    final cmd = commands;
    final single = cmd.single;
    return switch (tab) {
      .home => _home(),
      .view => _view(),
      .pc => [
        _group('位置', [
          _big('属性', .check, cmd.properties, color: const Color(0xffd44b34)),
          _big('打开', .folder, single == null ? null : () => owner.open(single)),
          _big('重命名', .rename, single == null || !cmd.editable ? null : () => owner.rename(single)),
        ]),
        _group('网络', [
          _big('网络', .globe, () => owner.open(fs.network)),
          _big('网络\n设置', .ethernet, () => _settings('network')),
        ]),
        _group('系统', [
          _big('打开设置', .settings, () => owner.session.launch(.settings)),
          _stack([
            _small('卸载或更改程序', .tiles, () => _settings('apps'), width: 126),
            _small('系统属性', .info, () => _settings('about'), width: 126),
            _small('管理', .graph, () => owner.session.launch(.tasks), width: 126),
          ]),
        ]),
      ],
      .share => [
        _group('发送', [
          _big('共享到\n网络文件夹', .share, cmd.canCopy ? _share : null),
          _big(
            '压缩',
            .folder,
            cmd.canCopy && model.folder.writable ? cmd.compress : null,
            icon: const ShellIcon('archive', size: 30),
          ),
          _big('发送到', .forward, null, items: cmd.canCopy ? _destinations(move: false) : []),
          _big('桌面\n快捷方式', .document, single == null || single.kind == .shortcut ? null : cmd.makeShortcut),
        ]),
        _group('共享位置', [
          _big('共享文档', .folder, () => owner.open(fs.network.children.first.children.first)),
          _big('网络设置', .ethernet, () => _settings('network')),
        ]),
      ],
      .trash => [
        _group('管理', [
          _big(
            '清空\n回收站',
            .delete,
            fs.recycle.children.isEmpty ? null : () => cmd.purge(fs.recycle.children.toList()),
            icon: const ShellIcon('recycle', size: 32),
          ),
          _big('还原选定\n的项目', .undo, model.count == 0 ? null : cmd.restore),
          _big(
            '还原所有\n项目',
            .sync,
            fs.recycle.children.isEmpty
                ? null
                : () => owner.session.attempt(() => fs.restore(fs.recycle.children.toList())),
          ),
        ]),
        _selectGroup(),
      ],
      .archive => [
        _group('解压缩', [
          _big(
            '全部提取',
            .folder,
            _archive!.children.isEmpty ? null : () => cmd.onExtract!(_archive!),
            icon: const ShellIcon('archive', size: 30),
          ),
        ]),
        if (model.archive != null)
          _group('提取到', [
            _big('复制到', .copy, null, items: cmd.canCopy ? _destinations(move: false) : []),
            _big('复制', .copy, cmd.canCopy ? cmd.copy : null),
          ]),
        if (model.folder.kind == .archive)
          _group('添加', [_big('粘贴', .paste, cmd.canPaste ? cmd.paste : null, tooltip: '将复制的文件添加到压缩文件夹 (Ctrl+V)')]),
        _group('打开', [
          _big('打开', .forward, single == null ? null : () => owner.open(single)),
          _big('属性', .check, cmd.properties, icon: const WinStockIcon(.properties, size: 30)),
        ]),
      ],
      .search => _searchCommands(),
    };
  }

  Widget _label(_Tab item) {
    final selected = _tab == item;
    final width = item == _Tab.pc ? 68.0 : 56.0;
    return WinCommandButton(
      key: ValueKey('ribbon-tab-${item.name}'),
      style: .new(
        height: 23,
        width: width,
        bgColor: selected ? _surface : item.contextColor(owner.dark),
        onHover: .new(bgColor: .new(owner.dark ? 0xff354755 : 0xffe5f3ff)),
      ),
      onPressed: () => setState(() => _tab = selected && !_pinned ? null : item),
      child: Text(item.text, style: .new(fontSize: 12, color: ink)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    if (model.searching && !_wasSearching && _pinned) _tab = .search;
    _wasSearching = model.searching;
    if (_tab != null && !tabs.contains(_tab)) _tab = _pinned ? tabs.first : null;
    final size = MediaQuery.sizeOf(context);
    final extent = math.min(96.0, math.max(38.0, size.height - 150));
    final ribbon = TapRegion(
      onTapOutside: (_) => dismiss(),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.1,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Div(
              style: .new(
                height: 24,
                options: WinComponents.nativeLines,
                border: .only(borderBottom: .new(borderColor: owner.edge)),
              ),
              child: Row(
                children: [
                  WinMenuButton(
                    key: const ValueKey('explorer-file-menu'),
                    getItems: _fileMenu,
                    style: const .new(
                      width: 56,
                      height: 23,
                      bgColor: .new(0xff0067b9),
                      onHover: .new(bgColor: .new(0xff1878cc)),
                      onTap: .new(bgColor: .new(0xff005a9f)),
                    ),
                    child: const Text('文件', style: .new(fontSize: 12, color: .new(0xffffffff))),
                  ),
                  Expanded(
                    child: Scroll(
                      scrollAxis: .horizontal,
                      children: [
                        Row(children: [for (final t in tabs) _label(t)]),
                      ],
                    ),
                  ),
                  WinCommandButton(
                    key: const ValueKey('ribbon-pin'),
                    style: const .new(height: 23, width: 25),
                    tooltip: _pinned ? '最小化功能区 (Ctrl+F1)' : '展开功能区 (Ctrl+F1)',
                    onPressed: toggle,
                    child: WinIcon(_pinned ? .up : .down, size: 13, color: owner.muted),
                  ),
                  WinCommandButton(
                    style: const .new(height: 23, width: 26),
                    onPressed: _help,
                    tooltip: '帮助 (F1)',
                    child: WinIcon(.help, size: 16, color: _blue),
                  ),
                ],
              ),
            ),
            if (_tab != null)
              Div(
                style: .new(
                  height: extent,
                  width: '100%',
                  bgColor: _surface,
                  options: WinComponents.nativeLines,
                  border: .only(borderBottom: .new(borderColor: owner.edge)),
                  boxShadow: _pinned
                      ? null
                      : const [BoxShadow(color: Color(0x30000000), blurRadius: 5, offset: Offset(0, 3))],
                ),
                child: Scroll(
                  scrollAxis: .horizontal,
                  children: [
                    Scroll(
                      children: [
                        Padding(
                          padding: const .symmetric(vertical: 3),
                          child: Row(mainAxisSize: .min, children: _groups(_tab!)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    // Windows 临时功能区浮在地址栏和列表之上。点击外部关闭时不能让已按下的行在
    // 两次点击之间移动；只有显式固定功能区才占用客户区的垂直空间。
    return Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 24 + (_pinned ? extent : 0)),
          child: widget.child,
        ),
        Div(
          style: .new(alignment: .topCenter, width: '100%', height: '100%'),
          child: ribbon,
        ),
      ],
    );
  }
}
