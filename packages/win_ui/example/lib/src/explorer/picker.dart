part of 'app.dart';

/// 文件选择器的筛选条件只决定哪些文件出现在列表中，目录始终保留。
enum FileFilter {
  all('所有文件 (*.*)'),
  text('文本文档 (*.txt; *.md; *.yaml)'),
  programs('程序 (*.exe; *.lnk)'),
  pictures('图像文件 (*.jpg; *.png)');

  const FileFilter(this.title);
  final String title;

  bool accepts(Entry file) => switch (this) {
    all => true,
    text => file.kind == .text,
    programs => file.kind == .app || file.kind == .shortcut,
    pictures => file.kind == .image,
  };
}

/// 和资源管理器共享目录树、文件视图、搜索、导航和虚拟磁盘，但不共享选区或历史。
/// 任何路径都只在当前桌面的 [FileStore] 内解析。
abstract final class VirtualFileDialog {
  static Future<Entry?> open(BuildContext context, {Entry? start, FileFilter filter = .all, String title = '打开'}) =>
      _show(context, _Pick.open, title, start: start, filter: filter);

  static Future<Entry?> folder(BuildContext context, {Entry? start, String title = '选择文件夹'}) =>
      _show(context, _Pick.folder, title, start: start);

  /// 保存发生在通过名称及覆盖确认之后，取消只关闭窗口。永不向只读文件或非文本内容写入。
  static Future<Entry?> saveText(BuildContext context, String text, {Entry? start, String name = '无标题.txt'}) =>
      _show(context, _Pick.save, '另存为', start: start, filter: .text, name: name, text: text);

  static Future<Entry?> _show(
    BuildContext context,
    _Pick mode,
    String title, {
    Entry? start,
    FileFilter filter = .all,
    String name = '',
    String text = '',
  }) {
    final session = DesktopSession.of(context);
    return WinDialog.show<Entry>(
      context,
      width: 794,
      builder: (context) => WinFluent(
        enabled: false,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.4,
          child: _Picker(
            mode: mode,
            title: title,
            session: session,
            start: start,
            filter: filter,
            name: name,
            text: text,
          ),
        ),
      ),
    );
  }
}

enum _Pick {
  open('打开(O)'),
  save('保存(S)'),
  folder('选择文件夹');

  const _Pick(this.action);
  final String action;
}

class const _Picker({
  required final _Pick mode,
  required final String title,
  required final DesktopSession session,
  required final Entry? start,
  required final FileFilter filter,
  required final String name,
  required final String text,
}) extends StatefulWidget {
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final _name = ValueNotifier('');
  final _focus = FocusNode(debugLabel: '文件名称');
  final _input = GlobalKey<InputState>();
  final _explorer = GlobalKey<_ExplorerState>();
  FileStore get fs => widget.session.files;
  bool get folder => widget.mode == .folder;
  bool get saving => widget.mode == .save;
  late FileFilter filter;
  late final ExplorerModel model;
  Entry? _known;
  String? _shown;
  bool _submitting = false;
  bool _accepted(Entry item) => !folder && filter.accepts(item);

  @override
  void initState() {
    super.initState();
    filter = widget.filter;
    model = ExplorerModel(fs, widget.session.prefs, start: widget.start ?? fs.documents, acceptFile: _accepted);
    model.addListener(_sync);
    _name.value = widget.name;
    _sync();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _selectName();
    });
  }

  @override
  void dispose() {
    model.removeListener(_sync);
    model.dispose();
    _focus.dispose();
    _name.dispose();
    super.dispose();
  }

  void _selectName() {
    _focus.requestFocus();
    _input.currentState?.selectAll();
  }

  /// 只同步真正改变的选择。其他窗口编辑同级文件时不能清空这里已输入的名称。
  void _sync() {
    final target = model.selected.firstOrNull ?? (folder ? model.folder : null);
    if (_known == target && _shown == target?.name) return;
    final retainDraft = _known == target && _shown != _name.value;
    _known = target;
    _shown = target?.name;
    if (retainDraft || target == null || target.folder && !folder) return;
    _name.value = target.kind == .location ? '' : target.name;
  }

  void _setFilter(FileFilter? value) {
    if (value == null || value == filter) return;
    setState(() => filter = value);
    model.refresh();
  }

  KeyEventResult _nameKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _input.currentState?.isComposing == true) return .ignored;
    // Ctrl+A、退格等只编辑文件名；地址、搜索和区域切换则属于整个文件对话框。
    if (const Shortcut(.keyL, control: true).matches(event) ||
        const Shortcut(.keyD, alt: true).matches(event) ||
        const Shortcut(.keyE, control: true).matches(event) ||
        const Shortcut(.keyF, control: true).matches(event) ||
        const Shortcut(.keyN, control: true, shift: true).matches(event) ||
        const Shortcut(.f3).matches(event) ||
        const Shortcut(.f4).matches(event) ||
        const Shortcut(.f6).matches(event)) {
      return _explorer.currentState?._keys(node, event) ?? .ignored;
    }
    return .ignored;
  }

  Future<void> _problem(String reason) async {
    await WinDialog.alert(context, title: widget.title, message: reason);
    if (mounted) _selectName();
  }

  /// 对于“快速访问”与搜索结果，必须使用实际父目录而非当前位置。
  Future<void> _submit([Entry? opened]) async {
    if (_submitting || ModalRoute.isCurrentOf(context) == false) return;
    _submitting = true;
    try {
      final selected = model.selected.firstOrNull;
      final raw = _name.value.trim();
      final quoted = raw.length >= 2 && raw.startsWith('"') && raw.endsWith('"');
      final input = (quoted ? raw.substring(1, raw.length - 1) : raw).replaceAll('/', '\\');
      if (opened == null && !folder && selected != null && selected.folder && !_focus.hasFocus) {
        model.navigate(selected);
        return;
      }
      if (input.isEmpty && opened == null && !folder) {
        _selectName();
        return;
      }
      if (input.contains('"')) throw const FileProblem('名称不能包含双引号。');
      final location = model.folder;
      final known = selected ?? (folder ? location : null);
      final match = known != null && known.name.toLowerCase() == input.toLowerCase() ? known : null;
      final direct = location.children.where((item) => item.name.toLowerCase() == input.toLowerCase()).firstOrNull;
      // 另存为“c”“d”或“桌面”时，不因地址栏别名跳到另一块磁盘。
      final path = !saving || input.contains('\\') || input.endsWith(':') || input == '.' || input == '..';
      var entry =
          opened ??
          match ??
          direct ??
          (input.isEmpty
              ? location
              : path
              ? fs.resolve(input, from: location)
              : null);
      if (entry == null && !saving && !quoted && filter == .text && !input.contains('.')) {
        entry = fs.resolve('$input.txt', from: location);
      }
      if (entry != null && (entry == fs.recycle || !fs.available(entry))) {
        throw const FileProblem('此位置不可用。请选择其他路径。');
      }
      if (folder) {
        if (entry == null || !entry.folder || entry.kind == .location) {
          throw const FileProblem('请选择磁盘或文件夹。');
        }
        Navigator.pop(context, entry);
      } else if (entry != null && entry.folder) {
        model.navigate(entry);
      } else if (!saving) {
        if (entry == null || !filter.accepts(entry)) {
          throw FileProblem('找不到符合当前文件类型的“$raw”。请检查文件名或更改文件类型。');
        }
        Navigator.pop(context, entry);
      } else {
        await _write(input, entry, quoted);
      }
    } on FileProblem catch (problem) {
      if (mounted) await _problem(problem.message);
    } finally {
      _submitting = false;
    }
  }

  Future<void> _write(String input, Entry? entry, bool quoted) async {
    final split = input.lastIndexOf('\\');
    final parent =
        entry?.parent ?? (split < 0 ? model.folder : fs.resolve(input.substring(0, split + 1), from: model.folder));
    if (parent == null || !parent.writable || !fs.available(parent)) {
      throw const FileProblem('路径不存在或无法写入。请选择可写的文件夹。');
    }
    var name = entry?.name ?? input.substring(split + 1);
    if (name.isEmpty) throw const FileProblem('请输入文件名。');
    if (entry == null && filter == .text && !quoted && !name.contains('.')) name += '.txt';
    final original = parent.children.where((file) => file.name.toLowerCase() == name.toLowerCase()).firstOrNull;
    final reason = fs.validateName(parent, name, except: original);
    if (reason != null) throw FileProblem(reason);
    if (original == null) {
      final result = fs.create(parent, name: name, kind: .text, text: widget.text);
      Navigator.pop(context, result);
      return;
    }
    if (original.readOnly || original.protected || original.kind != .text) {
      throw FileProblem('无法替换“${original.name}”。请选择其他文件名。');
    }
    final previous = original.text;
    final confirmed = await WinDialog.confirm(
      context,
      title: '确认另存为',
      message: '${original.name} 已存在。\n要替换它吗？',
      accept: '是(Y)',
      cancel: '否(N)',
      destructive: true,
    );
    if (!mounted || !confirmed) return;
    // 确认期间目标被重命名、移走、改写或卸载时，不覆盖旧句柄。
    if (!fs.available(parent) ||
        !parent.writable ||
        original.parent != parent ||
        original.name.toLowerCase() != name.toLowerCase() ||
        original.text != previous) {
      throw const FileProblem('目标已发生更改，请重新确认文件。');
    }
    fs.save(original, widget.text);
    Navigator.pop(context, original);
  }

  Widget _footer(BuildContext context, BoxConstraints box) {
    final compact = box.maxWidth < 530;
    final dark = widget.session.prefs.dark;
    final type = WinComboBox<FileFilter>(
      key: const ValueKey('picker-type'),
      placement: .bottomStart,
      value: filter,
      onChanged: _setFilter,
      options: [
        for (final f in {widget.filter, FileFilter.all}) SelectOption(value: f, label: f.title),
      ],
      style: const Style(fontSize: 12),
    );
    return Div(
      style: .new(
        bgColor: .new(dark ? 0xff282828 : 0xfff0f0f0),
        border: .only(borderTop: .new(borderColor: .new(dark ? 0xff434343 : 0xffd4d4d4))),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(compact ? 10 : 20, 10, compact ? 10 : 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (!compact) const SizedBox(width: 50),
                Text(folder ? '文件夹(F):' : '文件名(N):', style: .new(fontSize: 12)),
                const SizedBox(width: 6),
                Expanded(
                  child: WinInput(
                    key: _input,
                    focusNode: _focus,
                    modelValue: _name,
                    onKeyEvent: _nameKey,
                    autofocus: true,
                    onChanged: (_) {
                      if (model.current?.folder == true && !folder) model.select([]);
                    },
                    onSubmitted: (_) => _submit(),
                    style: const Style(fontSize: 12),
                  ),
                ),
                if (!compact && !folder) ...[const SizedBox(width: 8), SizedBox(width: 210, child: type)],
              ],
            ),
            if (compact && !folder && box.maxHeight > 235) ...[const SizedBox(height: 5), type],
            const SizedBox(height: 9),
            Row(
              children: [
                if (!compact)
                  WinCommandButton(
                    height: 26,
                    width: 98,
                    onPressed: () => _explorer.currentState?.toggleTree(),
                    child: const Text('导航窗格', style: .new(fontSize: 12)),
                  ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(
                        child: WinButton(
                          key: const ValueKey('picker-submit'),
                          onTap: (_) => _submit(),
                          child: widget.mode.action,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: WinButton(
                          key: const ValueKey('picker-cancel'),
                          onTap: (_) => Navigator.pop(context),
                          child: '取消',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => WinDialog(
    title: widget.title,
    scrollable: false,
    padding: EdgeInsets.zero,
    icon: const ShellIcon('folder', size: 16),
    child: SizedBox(
      height: 486,
      child: LayoutBuilder(
        builder: (context, box) => Column(
          children: [
            Expanded(
              child: ExplorerApp(key: _explorer, model: model, onFile: _submit),
            ),
            _footer(context, box),
          ],
        ),
      ),
    ),
  );
}

class const _PickCommands({required final _ExplorerState owner}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      bgColor: .new(owner.dark ? 0xff292929 : 0xfff5f6f7),
      border: .only(
        borderTop: .new(borderColor: owner.edge),
        borderBottom: .new(borderColor: owner.edge),
      ),
    ),
    child: SizedBox(
      height: 32,
      child: Row(
        children: [
          const SizedBox(width: 6),
          WinMenuButton(
            height: 26,
            width: 65,
            chevron: true,
            child: const Text('组织'),
            getItems: () => [
              MenuItem(title: '排序方式', children: owner.sortItems),
              MenuItem(
                title: '布局',
                children: [
                  MenuItem(title: '导航窗格', selected: owner.treeVisible, onPressed: owner.toggleTree),
                  MenuItem(
                    title: '预览窗格',
                    selected: owner.secondary == .preview,
                    onPressed: () => owner.setPane(.preview),
                  ),
                  MenuItem(
                    title: '详细信息窗格',
                    selected: owner.secondary == .details,
                    onPressed: () => owner.setPane(.details),
                  ),
                ],
              ),
              MenuItem(title: '刷新', onPressed: owner.model.refresh),
            ],
          ),
          WinCommandButton(
            key: const ValueKey('picker-new-folder'),
            height: 26,
            width: 94,
            onPressed: owner.model.folder.writable ? owner.commands.create : null,
            child: const Text('新建文件夹'),
          ),
          const Spacer(),
          WinMenuButton(
            height: 26,
            width: 48,
            chevron: true,
            tooltip: '更改视图',
            getItems: () => owner.viewItems,
            child: const WinIcon(.list, size: 16),
          ),
          if (MediaQuery.sizeOf(context).width >= 560)
            WinCommandButton(
              height: 26,
              width: 32,
              tooltip: '切换预览窗格',
              selected: owner.secondary == .preview,
              onPressed: () => owner.setPane(.preview),
              child: const WinIcon(.preview, size: 16),
            ),
          const SizedBox(width: 6),
        ],
      ),
    ),
  );
}
