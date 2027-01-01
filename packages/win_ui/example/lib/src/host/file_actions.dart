part of 'explorer.dart';

/// 菜单、工具栏与按键统一走这些命令。确认期间冻结源、目标及时间戳，
/// 从不通过地址栏文本、模拟文件系统或剪贴板中的命令行执行操作。
extension _FileActions on _ExplorerState {
  bool get _here => model.path != null && model.error == null && !busy;
  bool get _hasItems => _here && model.selection.isNotEmpty;
  bool get _one => _hasItems && model.selection.length == 1;

  bool _stillHere(int route) => interactive && model.route == route;

  HostItem _target(HostEntry entry) {
    if (entry.reparse || entry.created == null || entry.created! <= 0) {
      throw const MachineProblem('无法操作链接、云端占位文件或无法确认身份的项目。');
    }
    return (path: LocalPath.child(model.path!, entry.name), created: entry.created!);
  }

  void _focusFiles() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && window.active && _list.context != null) _list.requestFocus();
    });
  }

  /// 明确的文档类型直接走系统关联；启动程序、快捷方式和未知关联前再次确认。
  Future<void> _openFile(HostEntry entry) => command('打开文件', (api) async {
    final item = _target(entry);
    final route = model.route;
    const documents = {
      '.txt',
      '.md',
      '.log',
      '.pdf',
      '.png',
      '.jpg',
      '.jpeg',
      '.gif',
      '.bmp',
      '.webp',
      '.wav',
      '.mp3',
      '.mp4',
      '.mov',
      '.mkv',
      '.docx',
      '.xlsx',
      '.pptx',
    };
    if (!documents.contains(entry.extension)) {
      final yes = await WinDialog.confirm(
        context,
        title: '打开本机文件',
        message: 'Windows 将使用系统关联打开此项目，可能会运行程序。请确认你信任其来源。\n\n${item.path}',
        accept: '打开',
        destructive: true,
      );
      if (!yes || !_stillHere(route)) return;
    }
    await api.openFile(item);
  });

  Future<void> _create(bool directory) => command('新建项目', (api) async {
    final path = model.path;
    if (path == null) return;
    final route = model.route;
    final name = await WinDialog.prompt(
      context,
      title: directory ? '新建文件夹' : '新建文本文档',
      message: '位置：$path',
      initialValue: directory ? '新建文件夹' : '新建文本文档.txt',
      accept: '创建',
      maxLength: 255,
      validate: LocalPath.validateName,
    );
    if (name == null || !_stillHere(route)) return;
    await api.create(path, name, directory: directory);
    if (mounted && route == model.route) model.revealAfterRefresh([name]);
    _focusFiles();
  });

  Future<void> _rename() => command('重命名', (api) async {
    final entry = model.current;
    if (entry == null || model.selection.length != 1) return;
    final route = model.route;
    final item = _target(entry);
    final name = await WinDialog.prompt(
      context,
      title: '重命名',
      message: '为“${entry.name}”输入新名称：',
      initialValue: entry.name,
      maxLength: 255,
      validate: LocalPath.validateName,
    );
    if (name == null || name == entry.name || !_stillHere(route)) return;
    if (entry.extension.isNotEmpty && !name.toLowerCase().endsWith(entry.extension)) {
      if (!mounted) return;
      final yes = await WinDialog.confirm(
        context,
        title: '重命名',
        message: '如果改变文件扩展名，可能会导致文件不可用。\n确实要将“${entry.name}”改为“$name”吗？',
        accept: '是',
        destructive: true,
      );
      if (!yes || !_stillHere(route)) return;
    }
    await api.rename(item, name);
    if (mounted && model.route == route) model.revealAfterRefresh([name]);
    _focusFiles();
  });

  Future<void> _copy(bool cut) => command(cut ? '剪切' : '复制', (api) async {
    final items = model.chosen.map(_target).toList();
    if (items.isEmpty) return;
    await api.copyFiles(items, cut: cut);
    _focusFiles();
  });

  String _preview(List<String> paths) {
    final first = paths.take(4).join('\n');
    return paths.length <= 4 ? first : '$first\n… 共 ${paths.length} 个项目';
  }

  Future<void> _paste() => command('粘贴', (api) async {
    final path = model.path;
    if (path == null) return;
    final route = model.route;
    final clip = await api.inspectPaste();
    if (!mounted || !_stillHere(route) || clip.paths.isEmpty) return;
    final operation = clip.move ? '移动' : '复制';
    final yes = await WinDialog.confirm(
      context,
      title: '$operation到此文件夹',
      message: '将以下本机项目$operation到 $path：\n\n${_preview(clip.paths)}\n\n重名时保留两份，不覆盖已有文件。',
      accept: operation,
      destructive: clip.move,
    );
    if (!yes || !_stillHere(route)) return;
    List<String> names = [];
    try {
      names = await api.paste(path, clip);
    } finally {
      if (mounted && model.route == route) model.revealAfterRefresh(names);
      _focusFiles();
    }
  });

  Future<void> _recycle() => command('删除项目', (api) async {
    final items = model.chosen.map(_target).toList();
    if (items.isEmpty) return;
    final route = model.route;
    final yes = await WinDialog.confirm(
      context,
      title: '删除项目',
      message:
          '确定要将以下 ${items.length} 个本机项目移到 Windows 回收站吗？\n\n'
          '${_preview(items.map((item) => item.path).toList())}',
      accept: '移到回收站',
      destructive: true,
    );
    if (!yes || !_stillHere(route)) return;
    try {
      final folder = model.path!;
      final ticket = await api.recycle(items);
      _undo = ticket == null ? null : (ticket: ticket, folder: folder, count: items.length);
    } finally {
      if (mounted && model.route == route) model.refresh();
      _focusFiles();
    }
  });

  Future<void> _restore() => command('撤销删除', (api) async {
    final undo = _undo;
    if (undo == null) return;
    final yes = await WinDialog.confirm(
      context,
      title: '撤销删除',
      message: '要从 Windows 回收站还原最近删除的 ${undo.count} 个项目吗？\n\n原位置：${undo.folder}',
      accept: '还原',
    );
    if (!yes || !interactive) return;
    final names = await api.restore(undo.ticket);
    _undo = null;
    if (mounted && model.path == undo.folder) model.revealAfterRefresh(names);
    _focusFiles();
  });

  MenuItem get _undoMenu => .new(title: '撤销删除(U)', disabled: busy, onPressed: _restore);

  bool _fileKey(LogicalKeyboardKey key, HardwareKeyboard keys) {
    if (busy || keys.isAltPressed) return false;
    if (keys.isControlPressed && key == .keyN && !keys.isShiftPressed) {
      session.launch(.explorer, newWindow: true);
      return true;
    }
    if (!_here) return false;
    if (keys.isControlPressed) {
      if (key == .keyN && keys.isShiftPressed) {
        unawaited(_create(true));
      } else if (key == .keyA) {
        model.selectAll();
      } else if (key == .keyV) {
        unawaited(_paste());
      } else if (key == .keyZ && _undo != null) {
        unawaited(_restore());
      } else if (_hasItems && (key == .keyC || key == .keyX)) {
        unawaited(_copy(key == .keyX));
      } else {
        return false;
      }
    } else if (key == .f2 && _one) {
      unawaited(_rename());
    } else if (key == .delete && _hasItems) {
      unawaited(_recycle());
    } else {
      return false;
    }
    return true;
  }

  MenuItem get _newMenu => .new(
    title: '新建(W)',
    disabled: !_here,
    children: [
      .new(title: '文件夹(F)', leading: const ShellIcon('folder', size: 16), onPressed: () => _create(true)),
      const .divider(),
      .new(title: '文本文档(T)', leading: const ShellIcon('text', size: 16), onPressed: () => _create(false)),
    ],
  );

  List<MenuItem> _editMenu() => [
    if (_undo != null) ...[_undoMenu, const .divider()],
    .new(title: '剪切(T)', disabled: !_hasItems, onPressed: () => _copy(true)),
    .new(title: '复制(C)', disabled: !_hasItems, onPressed: () => _copy(false)),
    .new(title: '粘贴(P)', disabled: !_here, onPressed: _paste),
    const .divider(),
    .new(title: '删除(D)', disabled: !_hasItems, onPressed: _recycle),
    .new(title: '重命名(M)', disabled: !_one, onPressed: _rename),
  ];

  Widget _fileBar(double width) {
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    final labels = width > 520 * scale;
    final height = math.max(30.0, 20 * scale + 8);
    Widget button(WinSymbol glyph, String text, String key, VoidCallback? run) => WinCommandButton(
      tooltip: '$text ($key)',
      style: .new(height: height, width: labels ? null : 32),
      onPressed: run,
      child: Row(
        mainAxisSize: .min,
        children: [
          WinIcon(
            glyph,
            size: 16,
            color: run == null
                ? muted.withValues(alpha: .55)
                : glyph == .delete
                ? const .new(0xffc42b1c)
                : link,
          ),
          if (labels) ...[const SizedBox(width: 6), Text(text, style: const .new(fontSize: 13))],
        ],
      ),
    );
    return Div(
      style: .new(
        padding: const .symmetric(horizontal: 4, vertical: 2),
        bgColor: .new(dark ? 0xff333333 : 0xfff5f6f7),
        options: WinComponents.nativeLines,
        border: .only(
          borderTop: .new(borderColor: edge),
          borderBottom: .new(borderColor: edge),
        ),
      ),
      child: Row(
        children: [
          button(.newFolder, '新建文件夹', 'Ctrl+Shift+N', _here ? () => _create(true) : null),
          const SizedBox(width: 5),
          button(.cut, '剪切', 'Ctrl+X', _hasItems ? () => _copy(true) : null),
          button(.copy, '复制', 'Ctrl+C', _hasItems ? () => _copy(false) : null),
          button(.paste, '粘贴', 'Ctrl+V', _here ? _paste : null),
          const SizedBox(width: 5),
          button(.delete, '删除', 'Del', _hasItems ? _recycle : null),
          button(.rename, '重命名', 'F2', _one ? _rename : null),
        ],
      ),
    );
  }
}
