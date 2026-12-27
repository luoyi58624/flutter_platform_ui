import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderMetaData;
import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/catalog.dart';
import '../desktop/menu.dart';
import '../desktop/preferences.dart';
import '../desktop/session.dart';
import '../desktop/wallpaper.dart';
import '../files/commands.dart';
import '../files/drag.dart';
import '../files/store.dart';
import '../files/transfer_dialog.dart';
import 'model.dart';

part 'address.dart';
part 'archive.dart';
part 'details.dart';
part 'icons.dart';
part 'panes.dart';
part 'picker.dart';
part 'ribbon.dart';
part 'search.dart';
part 'surface.dart';

/// 一个窗口一份历史与选区。所有磁盘写入都经过 FileStore，另一个打开的窗口会立即收到变化。
class const ExplorerApp({
  super.key,
  final AppInstance? instance,
  required final ExplorerModel model,
  final ValueChanged<Entry>? onFile,
}) extends StatefulWidget {
  static WindowContent open(DesktopSession session, AppInstance instance) {
    final target = instance.file;
    final reveal = instance.route.value == 'select' && target != null && target.browsable;
    final model = ExplorerModel(session.files, session.prefs, start: reveal ? target.parent : target);
    if (reveal) model.select([target]);
    final key = GlobalKey<_ExplorerState>();
    instance.file = model.folder;
    return WindowContent(
      title: model.title,
      icon: ListenableBuilder(listenable: model, builder: (_, _) => ShellIcon.entry(model.folder)),
      caption: ListenableBuilder(
        listenable: model,
        builder: (context, _) => _QuickCommands(model: model, owner: key),
      ),
      child: ExplorerApp(key: key, instance: instance, model: model),
      onClosed: model.dispose,
    );
  }

  @override
  State<ExplorerApp> createState() => _ExplorerState();
}

class _ExplorerState extends State<ExplorerApp> {
  late DesktopSession session;
  ExplorerModel get model => widget.model;
  FileStore get fs => model.files;
  DesktopPreferences get prefs => model.prefs;
  WinWindow? get window => widget.instance?.window;
  bool get picking => widget.onFile != null;
  bool get active => window?.active ?? true;
  bool get closed => window?.closed ?? false;
  bool get dark => prefs.dark;
  Color get ink => prefs.foreground;
  Color get muted => Color(dark ? 0xffc3c3c3 : 0xff676767);
  Color get paper => Color(dark ? 0xff202020 : 0xffffffff);
  Color get edge => Color(dark ? 0xff464646 : 0xffdadada);
  bool get single => !picking && (prefs.singleClick || prefs.tabletMode);
  // 图标网格由 Flutter Focus 托管，详细列表由基础表格托管，不跨宿主复用按键回调。
  final _gridFocus = FocusNode(debugLabel: '资源管理器图标');
  late final _detailsFocus = FocusNode(debugLabel: '资源管理器文件', onKeyEvent: _historyKey);
  late final treeFocus = FocusNode(debugLabel: '资源管理器导航', onKeyEvent: _historyKey);
  FocusNode get listFocus => !model.grouped && model.layout == .details ? _detailsFocus : _gridFocus;
  final _address = GlobalKey<_AddressState>();
  final _contextMenu = GlobalKey<PopupState>();
  final _ribbon = GlobalKey<_RibbonState>();
  final _surface = GlobalKey<_SurfaceState>();
  final _root = FocusNode(debugLabel: '资源管理器');
  final _columnWidths = <Object, double>{};
  final _collapsed = <String>{};
  bool treeVisible = true, checks = false;
  double treeWidth = 200, previewWidth = 262;
  SecondaryPane secondary = .none;
  Entry? editing;
  Entry? _contextTree;
  late int _navigation;
  String _typeAhead = '';
  Duration? _typedAt;

  FileCommands get commands => FileCommands(
    context: context,
    session: session,
    location: model.folder,
    selected: model.selected,
    open: open,
    onExtract: (entry) => ArchiveDialog.show(context, session, entry),
    rename: rename,
    select: select,
  );

  FilePasteTarget? _pasteTarget() {
    if (!mounted || closed || editing != null) return null;
    final folder = model.folder;
    if (!folder.writable && (folder.kind != .archive || folder.readOnly || folder.inTrash)) return null;
    return (folder: folder, paste: commands.paste);
  }

  @override
  void initState() {
    super.initState();
    _navigation = model.routeRevision;
    if (!picking) widget.instance?.pasteTarget = _pasteTarget;
    model.addListener(_update);
    _gridFocus.addListener(_focusChanged);
    _detailsFocus.addListener(_focusChanged);
    treeFocus.addListener(_focusChanged);
    if (!picking) focusList();
    if (model.current case final entry?) reveal(entry);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    session = DesktopSession.of(context);
  }

  @override
  void dispose() {
    if (widget.instance?.pasteTarget == _pasteTarget) widget.instance?.pasteTarget = null;
    model.removeListener(_update);
    _gridFocus.dispose();
    _detailsFocus.dispose();
    treeFocus.dispose();
    _root.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  void _update() {
    if (!mounted || closed) return;
    if (_navigation != model.routeRevision) {
      _navigation = model.routeRevision;
      editing = null;
      _typeAhead = '';
      _collapsed.clear();
      widget.instance?.file = model.folder;
      _address.currentState?.routeChanged();
      if (!treeFocus.hasFocus && !(_address.currentState?.hasFocus ?? false)) focusList();
    }
    if (editing != null && !model.rows.contains(editing)) editing = null;
    if (window case final target? when model.title != target.title) target.title = model.title;
    setState(() {});
  }

  /// 外部命令和弹层关闭后才恢复文件列表焦点，不能抢走另一扇窗口的输入法。
  void focusList() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          !closed &&
          active &&
          editing == null &&
          listFocus.context != null &&
          ModalRoute.isCurrentOf(context) != false) {
        listFocus.requestFocus();
      }
    });
  }

  void select(List<Entry> entries) {
    if (!mounted || closed) return;
    if (model.searching && entries.any((e) => !model.rows.contains(e))) model.search('');
    model.select(entries);
    if (model.current case final entry?) reveal(entry);
  }

  void reveal(Entry entry) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && model.rows.contains(entry)) _surface.currentState?.reveal(entry);
    });
  }

  void point(Entry e, {bool keyboard = false, bool toggle = false}) {
    if (editing == e) return;
    final keys = HardwareKeyboard.instance;
    final ctrl = keys.isControlPressed || toggle;
    final shift = keys.isShiftPressed && !toggle;
    if (!keyboard) listFocus.requestFocus();
    model.point(e, control: ctrl, shift: shift, keyboard: keyboard);
    if (!keyboard && single && !ctrl && !shift) open(e);
  }

  void open(Entry e) {
    if (picking && (e == fs.recycle || !fs.available(e))) return;
    if (e.parent == fs.recycle) {
      model.select([e]);
      commands.properties();
    } else if (fs.available(e) && (e.folder || !picking && e.browsable)) {
      model.navigate(e);
      focusList();
    } else if (picking) {
      widget.onFile!(e);
    } else {
      session.openEntry(e);
    }
  }

  void rename(Entry entry) {
    if (editing == entry || !model.rows.contains(entry) || entry.readOnly || entry.protected || entry.inTrash) return;
    setState(() => editing = entry);
    reveal(entry);
  }

  void endRename() {
    if (!mounted) return;
    setState(() => editing = null);
    if (!(_address.currentState?.hasFocus ?? false) && !treeFocus.hasFocus) focusList();
  }

  void setPane(SecondaryPane value) => setState(() => secondary = value == secondary ? .none : value);
  void toggleTree() => setState(() => treeVisible = !treeVisible);
  void toggleChecks() => setState(() => checks = !checks);
  void newWindow() => session.launch(.explorer, file: model.folder, newWindow: true);
  void changeView(ExplorerLayout? layout) {
    model.changeView(layout);
    focusList();
    if (model.current case final entry?) reveal(entry);
  }

  List<MenuItem> get viewItems => [
    if (model.computer || model.quick)
      ShellMenu.choice(title: '按类别分组', selected: model.grouped, onPressed: () => changeView(null)),
    for (final v in ExplorerLayout.values)
      ShellMenu.choice(title: v.title, selected: !model.grouped && model.layout == v, onPressed: () => changeView(v)),
  ];
  List<MenuItem> get sortItems => [
    for (final col in model.columns)
      ShellMenu.choice(
        title: col.label,
        selected: model.sort == col,
        onPressed: () => model.order(col, ascending: model.ascending),
      ),
    const MenuItem.divider(),
    ShellMenu.choice(
      title: '递增(A)',
      selected: model.ascending,
      onPressed: () => model.order(model.sort, ascending: true),
    ),
    ShellMenu.choice(
      title: '递减(D)',
      selected: !model.ascending,
      onPressed: () => model.order(model.sort, ascending: false),
    ),
  ];

  void contextMenu(Entry? item, Offset position, {bool tree = false}) {
    if (tree) {
      _contextTree = item;
    } else {
      _contextTree = null;
      listFocus.requestFocus();
      if (item == null || !model.contains(item)) model.select([?item]);
    }
    _contextMenu.currentState?.open(position: position);
  }

  List<MenuItem> _menuItems() {
    final node = _contextTree;
    if (picking) {
      final entry = node ?? model.current;
      return [
        if (entry != null) ...[
          MenuItem(title: '打开(O)', onPressed: () => open(entry)),
          if (node == null && commands.editable)
            MenuItem(title: '重命名(M)', onPressed: () => rename(entry), shortcut: const Shortcut(.f2)),
        ] else ...[
          MenuItem(title: '查看(V)', children: viewItems),
          MenuItem(title: '排序方式(O)', children: sortItems),
          MenuItem(title: '刷新(E)', onPressed: model.refresh, shortcut: const Shortcut(.f5)),
          if (model.folder.writable) MenuItem(title: '新建文件夹(N)', onPressed: commands.create),
        ],
        const MenuItem.divider(),
        MenuItem(title: '属性(R)', onPressed: () => _properties(entry ?? model.folder)),
      ];
    }
    if (node != null) {
      return [
        MenuItem(title: '打开(O)', style: ShellMenu.defaultAction, onPressed: () => open(node)),
        MenuItem(
          title: '在新窗口中打开(E)',
          onPressed: () => session.launch(.explorer, file: node, newWindow: true),
        ),
        if (node.kind == .folder)
          MenuItem(
            title: fs.pinned.contains(node) ? '从“快速访问”取消固定' : '固定到“快速访问”',
            leading: const WinIcon(.pin),
            onPressed: () => fs.pin(node, !fs.pinned.contains(node)),
          ),
        if (node.writable && fs.clipboard.isNotEmpty)
          MenuItem(title: '粘贴(P)', onPressed: () => commands.pasteInto(node)),
        const MenuItem.divider(),
        MenuItem(title: '属性(R)', onPressed: () => _properties(node)),
      ];
    }
    if (model.count != 0) {
      return [
        if (model.searching && model.count == 1 && model.selected.first.parent != null && !model.trash)
          MenuItem(title: '打开文件所在的位置(I)', onPressed: () => locate(model.selected.first)),
        ...commands.selectionItems,
      ];
    }
    return [
      MenuItem(title: '查看(V)', children: viewItems),
      MenuItem(title: '排序方式(O)', children: sortItems),
      MenuItem(title: '刷新(E)', onPressed: model.refresh, shortcut: const Shortcut(.f5)),
      const MenuItem.divider(),
      if (model.trash) ...[
        MenuItem(
          title: '清空回收站(B)',
          disabled: fs.recycle.children.isEmpty,
          onPressed: () => commands.purge(fs.recycle.children.toList()),
          leading: const ShellIcon('recycle', size: 16),
        ),
      ] else
        ...commands.backgroundItems,
      const MenuItem.divider(),
      MenuItem(title: '属性(R)', onPressed: commands.properties, shortcut: const Shortcut(.enter, alt: true)),
    ];
  }

  void locate(Entry e) {
    model.navigate(e.parent!);
    select([e]);
    focusList();
  }

  void _properties(Entry e) => FileCommands(
    context: context,
    session: session,
    location: e,
    selected: [e],
    open: open,
    rename: rename,
    select: select,
  ).properties();

  bool _type(KeyEvent e) {
    final ch = e.character;
    final keys = HardwareKeyboard.instance;
    if (ch == null ||
        ch.trim().isEmpty ||
        keys.isControlPressed ||
        keys.isAltPressed ||
        keys.isMetaPressed ||
        !listFocus.hasPrimaryFocus ||
        model.rows.isEmpty) {
      return false;
    }
    final fresh = _typedAt == null || e.timeStamp - _typedAt! > const Duration(seconds: 1);
    _typedAt = e.timeStamp;
    _typeAhead = (fresh ? '' : _typeAhead) + ch.toLowerCase();
    final index = model.current == null ? -1 : model.rows.indexOf(model.current!);
    Entry? candidate(String value) {
      for (var i = 0; i < model.rows.length; i++) {
        final item = model.rows[(index + i + 1) % model.rows.length];
        if (item.name.toLowerCase().startsWith(value)) return item;
      }
      return null;
    }

    var item = candidate(_typeAhead);
    if (item == null) {
      _typeAhead = ch.toLowerCase();
      item = candidate(_typeAhead);
    }
    if (item == null) return false;
    model.point(item);
    reveal(item);
    return true;
  }

  /// Alt+方向键属于地址历史，需先于表格或树的普通方向键处理。
  KeyEventResult _historyKey(FocusNode node, KeyEvent e) =>
      HardwareKeyboard.instance.isAltPressed ? _keys(node, e) : .ignored;

  KeyEventResult _keys(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent || editing != null || !active) return .ignored;
    if (const Shortcut(.keyL, control: true).matches(e) ||
        const Shortcut(.keyD, alt: true).matches(e) ||
        const Shortcut(.f4).matches(e)) {
      _address.currentState?.edit();
    } else if (const Shortcut(.keyE, control: true).matches(e) ||
        const Shortcut(.keyF, control: true).matches(e) ||
        const Shortcut(.f3).matches(e)) {
      _address.currentState?.search();
    } else if (!picking && const Shortcut(.keyW, control: true).matches(e)) {
      window?.close();
    } else if (!picking && const Shortcut(.keyN, control: true).matches(e)) {
      newWindow();
    } else if (!picking && const Shortcut(.f1, control: true).matches(e)) {
      _ribbon.currentState?.toggle();
    } else if (_address.currentState?.hasFocus ?? false) {
      return .ignored;
    } else if (const Shortcut(.arrowLeft, alt: true).matches(e) || const Shortcut(.backspace).matches(e)) {
      model.back();
    } else if (const Shortcut(.arrowRight, alt: true).matches(e)) {
      model.forward();
    } else if (const Shortcut(.arrowUp, alt: true).matches(e)) {
      model.ascend();
    } else if (const Shortcut(.keyP, alt: true).matches(e)) {
      setPane(.preview);
    } else if (const Shortcut(.keyP, alt: true, shift: true).matches(e)) {
      setPane(.details);
    } else if (const Shortcut(.f5).matches(e)) {
      model.refresh();
    } else if (!picking && const Shortcut(.f1).matches(e)) {
      session.launch(.edge, page: 'explorer');
    } else if (Shortcut.escape.matches(e)) {
      if (_surface.currentState?.cancel() ?? false) return .handled;
      if (_ribbon.currentState?.dismiss() ?? false) return .handled;
      if (model.searching) {
        model.search('');
      } else if (picking) {
        return .ignored;
      } else if (fs.clipboard.isNotEmpty) {
        fs.clearClipboard();
      } else {
        model.select([]);
      }
    } else if (const Shortcut(.f6).matches(e)) {
      if (listFocus.hasFocus && treeVisible && treeFocus.context != null) {
        treeFocus.requestFocus();
      } else if (treeFocus.hasFocus) {
        _address.currentState?.edit();
      } else {
        listFocus.requestFocus();
      }
    } else if (!picking && Shortcut.selectAll.matches(e)) {
      model.selectAll();
    } else if (const Shortcut(.space, control: true).matches(e) && model.current != null) {
      point(model.current!, toggle: true);
    } else if (HardwareKeyboard.instance.isControlPressed &&
        HardwareKeyboard.instance.isShiftPressed &&
        e.logicalKey.keyId >= LogicalKeyboardKey.digit1.keyId &&
        e.logicalKey.keyId <= LogicalKeyboardKey.digit8.keyId) {
      changeView(ExplorerLayout.values[e.logicalKey.keyId - LogicalKeyboardKey.digit1.keyId]);
    } else if (picking &&
        !const Shortcut(.enter).matches(e) &&
        !const Shortcut(.f2).matches(e) &&
        !const Shortcut(.keyN, control: true, shift: true).matches(e) &&
        !const Shortcut(.enter, alt: true).matches(e)) {
      return _type(e) ? .handled : .ignored;
    } else if (!commands.key(e) && !_type(e)) {
      return .ignored;
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => _body(context, box.biggest));

  Widget _body(BuildContext context, Size size) {
    final active = picking || WinWindow.of(context).active;
    Widget content = _Surface(key: _surface, owner: this, active: active);
    if (secondary != .none && size.width >= 510) {
      content = WinSplitView(
        trailing: true,
        extent: previewWidth,
        minimum: 145,
        minimumRemaining: 210,
        resetExtent: 262,
        onChanged: (v) => setState(() => previewWidth = v),
        pane: _Secondary(owner: this),
        child: content,
      );
    }
    if (treeVisible && size.width >= 455) {
      content = WinSplitView(
        extent: treeWidth,
        minimum: 110,
        minimumRemaining: secondary != .none && size.width >= 510 ? 360 : 222,
        resetExtent: 200,
        onChanged: (v) => setState(() => treeWidth = v),
        pane: _FolderTree(owner: this),
        child: content,
      );
    }
    content = Column(
      children: [
        _Address(key: _address, owner: this),
        if (picking && size.height > 172) _PickCommands(owner: this),
        Expanded(
          child: WinContextMenu(
            // 右键由命中的行决定选区，长按、菜单键和 Shift+F10 交给命令面板。
            triggers: const {.longPress},
            popupKey: _contextMenu,
            style: ShellMenu.fileStyle(context),
            getItems: _menuItems,
            onOpenChanged: (open) {
              if (!open) _contextTree = null;
            },
            child: content,
          ),
        ),
        if (!picking) _Status(owner: this),
      ],
    );
    if (!picking) content = _Ribbon(key: _ribbon, owner: this, child: content);
    return Div(
      style: .new(
        color: ink,
        fontSize: 13,
        lineHeight: 1.3,
        textOptions: .new(leadingDistribution: .even),
      ),
      child: Focus(
        focusNode: _root,
        canRequestFocus: false,
        onKeyEvent: _keys,
        child: Div(
          style: .new(bgColor: paper),
          child: Div(
            event: .new(
              behavior: .deferToChild,
              onPointerDown: (e) {
                if (e.buttons == kBackMouseButton) model.back();
                if (e.buttons == kForwardMouseButton) model.forward();
              },
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
