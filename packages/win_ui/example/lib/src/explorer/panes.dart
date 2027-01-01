part of 'app.dart';

/// 同一个物理目录可能同时出现在快速访问、此电脑和 C:\Users 下。
/// 第一项是挂载点，第二项才是文件，避免同名/别名共用树节点状态。
typedef _TreeKey = (Entry, Entry);

class const _FolderTree({required final _ExplorerState owner}) extends StatefulWidget {
  @override
  State<_FolderTree> createState() => _FolderTreeState();
}

class _FolderTreeState extends State<_FolderTree> {
  _ExplorerState get owner => widget.owner;
  ExplorerModel get model => owner.model;
  FileStore get fs => owner.fs;
  late final _tree = TreeController(focusNode: owner.treeFocus);
  final _keys = <_TreeKey>{};
  Entry? _last;
  late bool _hidden;
  bool _secondary = false;

  @override
  void initState() {
    super.initState();
    _rebuild();
    _tree.expandedKeys = [(fs.quick, fs.quick), (fs.computer, fs.computer)];
    _select();
    fs.addListener(_rebuild);
  }

  @override
  void didUpdateWidget(_FolderTree oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_hidden != owner.prefs.showHidden) _rebuild();
    if (_last != model.folder) _select();
  }

  @override
  void dispose() {
    fs.removeListener(_rebuild);
    _tree.dispose();
    super.dispose();
  }

  TreeItem _item(Entry mount, Entry item) {
    final value = (mount, item);
    _keys.add(value);
    final nested = mount == fs.quick && item != fs.quick ? const <Entry>[] : model.childrenOf(item);
    return TreeItem(
      value: value,
      label: item.name,
      leading: FileSite(directory: item, child: ShellIcon.entry(item)),
      children: [for (final e in nested) _item(item == fs.computer ? e : mount, e)],
    );
  }

  void _rebuild() {
    _hidden = owner.prefs.showHidden;
    _keys.clear();
    _tree.items = [
      _item(fs.quick, fs.quick),
      _item(fs.computer, fs.computer),
      _item(fs.network, fs.network),
      if (!owner.picking) _item(fs.recycle, fs.recycle),
    ];
    if (_tree.selectedKey == null && _last != null) _select();
  }

  void _select() {
    final folder = model.folder;
    _last = folder;
    if ((_tree.selectedKey as _TreeKey?)?.$2 == folder) return;
    final trail = model.trail;
    final root = trail.first;
    final mount = root == fs.computer && trail.length >= 2 ? trail[1] : root;
    final key = (mount, folder);
    if (!_keys.contains(key)) {
      _tree.selectedKey = null;
      return;
    }
    _tree.expandedKeys = {
      ..._tree.expandedKeys,
      for (final entry in trail.take(trail.length - 1)) (entry == root ? root : mount, entry),
    };
    _tree.selectedKey = key;
  }

  void _open(TreeItem node) {
    final item = (node.value as _TreeKey).$2;
    if (!_secondary && (item != model.folder || model.searching)) model.navigate(item);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 7, bottom: 3),
    child: Div(
      event: .new(
        behavior: .deferToChild,
        onPointerDown: (e) => _secondary = e.buttons == kSecondaryButton,
        onPointerUp: (_) => scheduleMicrotask(() => _secondary = false),
        onPointerCancel: (_) => _secondary = false,
      ),
      child: Div(
        style: .new(
          vars: {Tokens.tree: WinTreeThemeData(rowHeight: 26, active: owner.treeFocus.hasFocus && owner.active)},
        ),
        child: Tree(
          controller: _tree,

          event: TreeEvent(
            onSelected: _open,
            onNodeTap: _open,
            onNodeSecondaryTap: (node, position) {
              owner.contextMenu((node.value as _TreeKey).$2, position, tree: true);
            },
          ),
          builder: (context, node) {
            final (mount, item) = node.value as _TreeKey;
            final pin = mount == fs.quick && item != mount;
            final text = Text(
              item.name,
              style: .new(fontSize: 13, color: owner.ink, maxLines: 1, textOverflow: .ellipsis),
            );
            return FileSite(
              directory: item,
              child: ExcludeSemantics(
                child: pin
                    ? Row(
                        children: [
                          Expanded(child: text),
                          WinIcon(.pin, size: 12, color: owner.muted),
                          const SizedBox(width: 7),
                        ],
                      )
                    : text,
              ),
            );
          },
        ),
      ),
    ),
  );
}

class const _Secondary({required final _ExplorerState owner}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final model = owner.model;
    final entry = model.count == 1 ? model.selected.first : null;
    final preview = owner.secondary == .preview;
    Widget row(String label, String data) => Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Text([Text('$label: ', style: .new(color: owner.muted)), data]),
    );
    if (preview && entry != null && entry.kind == .image) {
      return Center(child: WallpaperPicture.entry(entry));
    }
    if (preview && (entry == null || entry.text.isEmpty)) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Text(entry == null ? '选择要预览的文件。' : '没有可用的预览。', style: .new(color: owner.muted)),
        ),
      );
    }
    if (preview) {
      return Scroll(
        children: [
          Padding(
            padding: const .all(14),
            child: Text(entry!.text, style: .new(fontSize: 13, lineHeight: 1.5, color: owner.ink)),
          ),
        ],
      );
    }
    return Scroll(
      children: [
        Padding(
          padding: const .fromLTRB(18, 12, 14, 12),
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Center(child: _FileImage(item: entry ?? model.folder, size: 72)),
              const SizedBox(height: 8),
              Text(
                entry?.name ?? (model.count == 0 ? model.folder.name : '${model.count} 个项目'),
                style: .new(fontSize: 16),
              ),
              const SizedBox(height: 6),
              Text(
                entry?.type ?? (model.count == 0 ? '${model.rows.length} 个项目' : '已选择多个项目'),
                style: .new(color: owner.muted),
              ),
              const SizedBox(height: 16),
              if (entry != null) ...[
                if (entry.parent != null) row('位置', entry.parent!.path),
                row('修改日期', entry.timeText),
                if (entry.folder) row('包含', '${entry.count} 个项目'),
                if (entry.kind == .drive) ...[
                  row('总大小', FileStore.formatBytes(entry.driveBytes)),
                  row('可用空间', FileStore.formatBytes(entry.freeBytes)),
                ] else
                  row('大小', FileStore.formatBytes(entry.bytes)),
                if (entry.readOnly || entry.hidden)
                  row('属性', '${entry.readOnly ? "只读 " : ""}${entry.hidden ? "隐藏" : ""}'),
              ],
              if (model.count > 1) row('总大小', FileStore.formatBytes(model.selected.fold(0, (n, e) => n + e.bytes))),
              if (model.count > 0)
                WinCommandButton(style: const .new(height: 26), onPressed: owner.commands.properties, child: '属性'),
            ],
          ),
        ),
      ],
    );
  }
}

class const _Status({required final _ExplorerState owner}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final model = owner.model;
    final count = model.count;
    final files = model.selected.where((e) => !e.folder).toList();
    final amount = files.isEmpty ? '' : FileStore.formatBytes(files.fold(0, (n, e) => n + e.bytes));
    final mode = model.layout;
    final color = Color(owner.dark ? 0xffe5e5e5 : 0xff222222);
    Widget button(String text, WinSymbol symbol, ExplorerLayout layout) => WinCommandButton(
      key: ValueKey('view-${layout.name}'),
      style: const .new(width: 25, height: 22),
      selected: mode == layout && !model.grouped,
      tooltip: text,
      onPressed: () => owner.changeView(layout),
      child: WinIcon(symbol, size: 16, color: color),
    );
    Widget divider() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Div(
        style: .new(bgColor: owner.edge),
        child: const SizedBox(width: 1, height: 14),
      ),
    );
    return Div(
      style: .new(
        height: math.max(24, MediaQuery.textScalerOf(context).scale(12) * 1.4 + 5),
        padding: const .only(left: 13, right: 2),
        bgColor: .new(owner.dark ? 0xff252525 : 0xffffffff),
        options: WinComponents.nativeLines,
        border: .only(borderTop: .new(borderColor: owner.edge)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Div(
              style: .new(fontSize: 12, color: color, maxLines: 1, textOverflow: .ellipsis),
              child: Row(
                children: [
                  Flexible(child: Text('${model.rows.length} 个项目')),
                  divider(),
                  if (count > 0) ...[
                    Flexible(flex: 2, child: Text('选中 $count 个项目')),
                    if (amount.isNotEmpty) ...[const SizedBox(width: 12), Flexible(child: Text(amount))],
                  ],
                ],
              ),
            ),
          ),
          button('显示每个项目的详细信息 (Ctrl+Shift+6)', .details, .details),
          button('使用大图标显示项目 (Ctrl+Shift+2)', .picture, .large),
        ],
      ),
    );
  }
}
