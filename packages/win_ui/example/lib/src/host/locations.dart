part of 'explorer.dart';

/// 只装载本机返回的挂载点。展开侧栏不会预先遍历用户目录。
class const _Locations({required final _ExplorerState owner}) extends StatefulWidget {
  @override
  State<_Locations> createState() => _LocationsState();
}

class _LocationsState extends State<_Locations> {
  final _tree = TreeController();
  static const _root = 'computer';
  List<HostLocation>? _locations;
  final _branches = <String, HostBranch>{};
  int _revision = -1;
  HostFolder get model => widget.owner.model;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Locations oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  /// 未展开的节点只放一个不可操作的占位项，使树能显示展开箭头，绝不递归扫描磁盘。
  TreeItem _node(HostBranch key, String name, String icon) {
    _branches.putIfAbsent(key.path, () => key);
    final children = model.children(key);
    return .new(
      value: key,
      label: name,
      leading: ShellIcon(icon, size: 16),
      children: children == null
          ? [.new(value: (key, 'pending'), disabled: true, label: model.unavailable(key) ? '无法访问' : '正在读取…')]
          : [
              for (final child in children)
                if (model.showHidden || !child.hidden && !child.system)
                  _node((origin: key.origin, path: LocalPath.child(key.path, child.name)), child.name, 'folder'),
            ],
    );
  }

  void _sync() {
    final locations = model.locations;
    if (_locations != locations || _revision != model.treeRevision) {
      final firstLoad = _locations?.isNotEmpty != true;
      _locations = locations;
      _revision = model.treeRevision;
      _branches.clear();
      _tree.items = [
        .new(
          value: _root,
          label: '此电脑',
          leading: const ShellIcon('computer', size: 16),
          children: [
            for (final drive in [false, true])
              for (final location in locations)
                if (location.drive == drive)
                  _node((origin: location.kind, path: location.path), location.name, location.icon),
          ],
        ),
      ];
      if (firstLoad && locations.isNotEmpty) _tree.expandedKeys = [_root];
    }
    // 从地址栏跳转时仅选中最近的可见祖先。若同一路径有两个入口，尽量保留原分支。
    final selected = _tree.selectedKey;
    if (_tree.isExpanded(_root)) {
      for (var path = model.path; path != null; path = LocalPath.parent(path)) {
        if (selected is HostBranch && selected.path == path && _tree.visibleIndexOf(selected) != null) return;
        if (_branches[path] case final key?) {
          _tree.selectedKey = key;
          return;
        }
      }
    }
    _tree.selectedKey = _root;
  }

  void _open(TreeItem item) {
    final location = item.value;
    if (location != _root && location is! HostBranch) return;
    final path = location is HostBranch ? location.path : null;
    if (model.path != path) model.open(path);
  }

  void _expand(TreeItem item, bool expanded) {
    final key = item.value;
    if (key is HostBranch) {
      if (expanded) {
        model.expand(key);
      } else {
        model.collapse(key);
      }
    } else if (key == _root && !expanded) {
      _tree.collapseAll();
      model.collapse(null);
    }
  }

  @override
  void dispose() {
    model.collapse(null, notify: false);
    _tree.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const .only(top: 7, bottom: 3),
    child: Div(
      style: .new(vars: {Tokens.tree: WinTreeThemeData(rowHeight: 26, active: false)}),
      child: Tree(
        controller: _tree,

        event: .new(onSelected: _open, onNodeTap: _open, onExpansionChanged: _expand),
      ),
    ),
  );
}

/// 和模拟桌面共用选中项、系统图标和容量条，容量未知（如空光驱）不画假读数。
class const _Home({required final _ExplorerState owner}) extends StatefulWidget {
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  _ExplorerState get owner => widget.owner;
  final _folded = <bool>{};
  HostLocation? _selected;
  int _columns = 1;

  Widget _label(String text, {bool detail = false}) => Text(
    text,
    style: .new(
      fontSize: 13,
      lineHeight: 1.3,
      color: detail ? owner.muted : owner.ink,
      maxLines: 1,
      textOverflow: .ellipsis,
    ),
  );

  Widget _tile(HostLocation location, double width, double height) {
    final total = location.total;
    final free = location.free;
    final used = total != null && total > 0 && free != null ? (1 - free / total).clamp(0.0, 1.0) : null;
    void open() => owner._navigate(location.path);
    final single = owner.session.prefs.singleClick;
    return SizedBox(
      width: width,
      height: height,
      child: WinSelectionItem(
        key: ValueKey('host-location-${location.path}'),
        selected: _selected == location,
        active: owner.window.active,
        semanticLabel: location.name,
        onSelect: () {
          owner._home.requestFocus();
          setState(() => _selected = location);
          if (single) open();
        },
        onOpen: single ? null : open,
        child: Padding(
          padding: const .symmetric(horizontal: 6),
          child: Row(
            children: [
              ShellIcon(location.icon, size: 48),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  mainAxisAlignment: .center,
                  crossAxisAlignment: .stretch,
                  children: [
                    _label(location.name),
                    if (used != null) ...[
                      const SizedBox(height: 3),
                      Div(
                        semantics: .new(mergeDescendants: true, label: '已用空间'),
                        child: Progress(
                          max: 1,
                          value: used,
                          color: .new(used >= .9 ? 0xffc7221b : 0xff26a0da),
                          trackColor: .new(owner.dark ? 0xff484848 : 0xffe6e6e6),
                          style: .new(height: 14),
                        ),
                      ),
                      const SizedBox(height: 2),
                      _label('${HostFormat.bytes(free)} 可用，共 ${HostFormat.bytes(total)}', detail: true),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _group(bool drive, List<HostLocation> locations) {
    final folded = _folded.contains(drive);
    final title = drive ? '设备和驱动器' : '文件夹';
    final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        WinCommandButton(
          height: 22 * scale + 10,
          style: const .new(width: '100%', padding: .zero),
          onPressed: () => setState(() {
            if (!_folded.remove(drive)) _folded.add(drive);
          }),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                WinIcon(folded ? .right : .down, size: 12, color: owner.muted),
                const SizedBox(width: 5),
                Div(
                  style: .new(maxWidth: math.max(0, box.maxWidth - 32)),
                  child: Text(
                    '$title (${locations.length})',
                    style: .new(color: owner.link, fontSize: 16, maxLines: 1, textOverflow: .ellipsis),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Div(style: .new(height: 1, bgColor: owner.edge)),
                ),
              ],
            ),
          ),
        ),
        if (!folded)
          Padding(
            padding: const .only(left: 16, bottom: 10),
            child: LayoutBuilder(
              builder: (context, box) {
                final width = math.min(box.maxWidth, 266 * scale);
                _columns = width > 0 ? math.max(1, (box.maxWidth / width).floor()) : 1;
                final height = math.max(64.0, 36 * scale + 25);
                return Wrap(children: [for (final location in locations) _tile(location, width, height)]);
              },
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = owner._matchingLocations;
    if (all.isEmpty) return Center(child: Text(owner.model.loading ? '正在读取…' : '没有匹配的位置。'));
    final groups = {
      for (final drive in [false, true]) drive: all.where((e) => e.drive == drive).toList(),
    };
    final visible = [
      for (final group in groups.entries)
        if (!_folded.contains(group.key)) ...group.value,
    ];
    return Focus(
      focusNode: owner._home,
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent || visible.isEmpty || HardwareKeyboard.instance.isAltPressed) return .ignored;
        final index = _selected == null ? -1 : visible.indexOf(_selected!);
        final change = switch (event.logicalKey) {
          LogicalKeyboardKey.arrowLeft => -1,
          LogicalKeyboardKey.arrowRight => 1,
          LogicalKeyboardKey.arrowUp => -_columns,
          LogicalKeyboardKey.arrowDown => _columns,
          _ => 0,
        };
        if (change != 0) {
          setState(() => _selected = visible[index < 0 ? 0 : (index + change).clamp(0, visible.length - 1)]);
        } else if (event.logicalKey == .enter && index >= 0) {
          owner._navigate(visible[index].path);
        } else {
          return .ignored;
        }
        return .handled;
      },
      child: WinScrollFrame(
        child: Scroll(
          primary: false,
          padding: const .fromLTRB(9, 4, 12, 10),
          children: <Widget>[
            for (final group in groups.entries)
              if (group.value.isNotEmpty) _group(group.key, group.value),
          ],
        ),
      ),
    );
  }
}
