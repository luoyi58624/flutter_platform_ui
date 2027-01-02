part of 'app.dart';

class const _Address({super.key, required final _ExplorerState owner}) extends StatefulWidget {
  @override
  State<_Address> createState() => _AddressState();
}

class _AddressState extends State<_Address> {
  final _pathKey = GlobalKey<InputState>();
  final _path = ValueNotifier('');
  final _searchKey = GlobalKey<InputState>();
  final _pathFocus = FocusNode(debugLabel: '地址栏');
  final _searchFocus = FocusNode(debugLabel: '在当前文件夹搜索');
  bool _editing = false;
  String? _invalid;
  _ExplorerState get owner => widget.owner;
  ExplorerModel get model => owner.model;
  bool get hasFocus => _pathFocus.hasFocus || _searchFocus.hasFocus;

  @override
  void dispose() {
    _path.dispose();
    _pathFocus.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void edit() {
    _path.value = model.folder.path;
    setState(() {
      _editing = true;
      _invalid = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_editing) return;
      _pathFocus.requestFocus();
      _pathKey.currentState?.selectAll();
    });
  }

  void search() {
    _searchFocus.requestFocus();
    _searchKey.currentState?.selectAll();
  }

  void routeChanged() {
    if (_editing) _editing = false;
    _invalid = null;
  }

  void _submit(String text) {
    final entry = owner.fs.resolve(text, from: model.folder);
    if (entry == null || !owner.fs.available(entry)) {
      // 路径优先于同名应用；命令提示符继承当前位置，其他应用使用「运行」的虚拟启动协议。
      if (entry == null && _launch(text)) {
        setState(() => _editing = false);
        return;
      }
      setState(() => _invalid = 'Windows 找不到“$text”。请检查名称，然后重试。');
      _pathKey.currentState?.selectAll();
      return;
    }
    setState(() => _editing = false);
    owner.open(entry);
  }

  bool _launch(String text) {
    final input = text.trim().toLowerCase();
    if (input == 'cmd' || input == 'cmd.exe') {
      owner.session.launch(.terminal, file: model.folder, newWindow: true);
      return true;
    }
    return owner.session.execute(text);
  }

  KeyEventResult _keys(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent) return .ignored;
    final editing = _pathFocus.hasFocus;
    final state = editing ? _pathKey.currentState : _searchKey.currentState;
    if (state?.editingValue.value.composing.isCollapsed == false) return .ignored;
    if (editing && (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      // 不让默认 done 在无效地址时关闭输入连接和丢掉草稿。
      _submit(state?.text ?? '');
    } else if (Shortcut.escape.matches(e)) {
      if (editing) {
        setState(() => _editing = false);
      } else {
        model.search('');
        _searchKey.currentState?.clear();
      }
      owner.listFocus.requestFocus();
    } else if (const Shortcut(.f6).matches(e)) {
      if (editing) {
        search();
      } else {
        owner.listFocus.requestFocus();
      }
    } else {
      return .ignored;
    }
    return .handled;
  }

  List<MenuItem> get _history => [
    for (var i = model.history.length - 1; i >= 0; i--)
      MenuItem(
        leading: ShellIcon.entry(model.history[i].folder),
        title: model.history[i].label,
        selected: i == model.index,
        disabled: !owner.fs.available(model.history[i].folder),
        onPressed: () => model.goTo(i),
      ),
  ];

  List<MenuItem> _folders(Entry item) => [
    for (final child in model.childrenOf(item))
      MenuItem(
        leading: ShellIcon.entry(child),
        title: child.name,
        selected: model.trail.contains(child),
        onPressed: () => owner.open(child),
      ),
  ];

  Widget _breadcrumb(double height) {
    if (_editing) {
      return Input(
        key: _pathKey,
        focusNode: _pathFocus,
        autofocus: true,
        modelValue: _path,
        themeData: WinInputThemeData(
          prefix: ShellIcon.entry(model.folder),
          suffix: _invalid == null
              ? null
              : Tooltip(
                  message: _invalid!,
                  child: const WinIcon(.info, color: Color(0xffbc2319)),
                ),
          error: _invalid != null,
        ),
        onChanged: (_) {
          if (_invalid != null) setState(() => _invalid = null);
        },
        onKeyEvent: _keys,
        onSubmitted: _submit,
        onBlur: (_) {
          if (mounted && _editing) setState(() => _editing = false);
        },
        style: WinBreadcrumb.editorStyle(height: height, fontSize: 13),
      );
    }
    final border = Color(owner.dark ? 0xff676767 : 0xffa0a0a0);
    return Div(
      style: .new(
        options: WinComponents.nativeEdges,
        clipBehavior: .hardEdge,
        height: height,
        border: .all(borderColor: border),
      ),
      child: Row(
        children: [
          Expanded(
            child: WinBreadcrumb(
              key: const ValueKey('explorer-breadcrumb'),
              fontSize: 13,
              height: height,
              leading: ShellIcon.entry(model.folder),
              onEdit: edit,
              items: [
                for (final item in model.trail)
                  WinBreadcrumbItem(
                    label: item.name,
                    icon: ShellIcon.entry(item),
                    onPressed: () => owner.open(item),
                    children: _folders(item),
                  ),
                if (model.searching) WinBreadcrumbItem(label: model.title, onPressed: search),
              ],
            ),
          ),
          WinMenuButton(
            style: .new(width: 20, height: height),
            getItems: () => [
              for (final item in {
                ...model.history.reversed.map((v) => v.folder),
                ...owner.fs.pinned,
                ...owner.fs.drives,
              })
                if (owner.fs.available(item))
                  MenuItem(leading: ShellIcon.entry(item), title: item.path, onPressed: () => owner.open(item)),
            ],
            semanticLabel: '最近使用的位置',
            child: WinIcon(.down, size: 11, color: owner.muted),
          ),
          WinCommandButton(
            key: const ValueKey('explorer-refresh'),
            style: .new(
              width: 26,
              height: height,
              options: WinComponents.nativeLines,
              border: .only(borderLeft: .new(borderColor: border)),
            ),
            tooltip: '刷新 (F5)',
            onPressed: model.refresh,
            child: WinIcon(.refresh, size: 14, color: owner.ink),
          ),
        ],
      ),
    );
  }

  Widget _action(WinSymbol icon, String key, String tooltip, VoidCallback? onPressed) => WinCommandButton(
    key: ValueKey('explorer-$key'),
    tooltip: tooltip,
    onPressed: onPressed,
    style: const .new(width: 30, height: 26),
    child: WinIcon(icon, size: 17, color: owner.ink),
  );

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final height = math.max(26.0, scaler.scale(13) * 1.35 + 6).ceilToDouble();
    return LayoutBuilder(
      builder: (context, box) {
        final narrow = box.maxWidth < 485;
        final searchWidth = narrow ? math.max(76.0, box.maxWidth * .27) : (box.maxWidth * .225).clamp(142.0, 325.0);
        return Padding(
          padding: const EdgeInsets.fromLTRB(3, 6, 8, 6),
          child: Row(
            children: [
              _action(
                .back,
                'back',
                model.canBack ? '返回到 ${model.history[model.previous].label} (Alt+←)' : '后退',
                model.canBack ? model.back : null,
              ),
              if (!narrow) ...[
                _action(
                  .forward,
                  'forward',
                  model.canForward ? '前进到 ${model.history[model.next].label} (Alt+→)' : '前进',
                  model.canForward ? model.forward : null,
                ),
                WinMenuButton(
                  style: const .new(width: 16, height: 25),
                  tooltip: '最近访问的位置',
                  disabled: model.history.length <= 1,
                  getItems: () => _history,
                  child: WinIcon(.down, size: 11, color: owner.ink),
                ),
              ],
              _action(.parent, 'up', model.up == null ? '向上' : '向上一级 (Alt+↑)', model.up == null ? null : model.ascend),
              const SizedBox(width: 3),
              Expanded(key: const ValueKey('explorer-address-frame'), child: _breadcrumb(height)),
              SizedBox(width: narrow ? 6 : 10),
              SizedBox(
                width: searchWidth,
                child: Input(
                  key: _searchKey,
                  focusNode: _searchFocus,
                  value: model.query,
                  placeholder: narrow ? '搜索' : '在“${model.folder.name}”中搜索',
                  themeData: WinInputThemeData(
                    clearable: true,
                    suffix: model.searching
                        ? null
                        : Div(
                            event: .new(behavior: .opaque, onTap: (_) => search()),
                            child: WinIcon(.search, size: 14, color: owner.muted),
                          ),
                  ),
                  onKeyEvent: _keys,
                  onChanged: model.search,
                  onSubmitted: (text) {
                    model.search(text);
                    owner.session.rememberFileSearch(text);
                    if (model.rows.isNotEmpty) model.point(model.rows.first);
                    owner.focusList();
                  },
                  style: Style(
                    height: height,
                    fontSize: 13,
                    lineHeight: 1.35,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
