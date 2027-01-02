import 'package:flutter/services.dart';
import 'package:win_example/src/ui.dart';

import '../desktop/catalog.dart';
import '../desktop/menu.dart';
import '../desktop/session.dart';
import 'store.dart';
import 'transfer_dialog.dart';

part 'properties.dart';

/// 桌面、资源管理器和功能区共享同一组命令。菜单打开时取选择快照，避免右键操作旧项。
class const FileCommands({
  required final BuildContext context,
  required final DesktopSession session,
  required final Entry location,
  required final List<Entry> selected,
  required final ValueChanged<Entry> open,
  final ValueChanged<Entry>? onExtract,
  required final ValueChanged<Entry> rename,
  required final ValueChanged<List<Entry>> select,
}) {
  FileStore get files => session.files;
  Entry? get single => selected.length == 1 ? selected.first : null;
  bool get editable =>
      selected.isNotEmpty && selected.every((item) => !item.protected && !item.readOnly && !item.inTrash);
  bool get canCopy =>
      selected.isNotEmpty && selected.every((item) => item.kind != .drive && item.kind != .location && !item.inTrash);
  bool get canPaste {
    if (location.kind == .archive && !location.readOnly) {
      final items = files.clipboard;
      return items.isNotEmpty && !items.any(files.isCut);
    }
    return location.writable && files.clipboard.isNotEmpty;
  }

  /// 直接使用本窗口的选区快照，不借用系统或示例剪贴板。
  void compress() {
    if (!location.writable || !canCopy) return;
    final item = session.attempt(() => files.compress(selected, location));
    if (item == null) return;
    select([item]);
    rename(item);
  }

  void create([FileKind kind = FileKind.folder]) {
    final entry = session.attempt(() => files.create(location, kind: kind));
    if (entry == null) return;
    select([entry]);
    rename(entry);
  }

  void copy({bool cut = false}) {
    if (cut ? !editable : !canCopy) return;
    session.attempt(() => files.copy(selected, cut: cut));
  }

  Future<void> paste() async {
    if (!canPaste) return;
    if (location.kind == .archive) {
      final added = session.attempt(() => files.appendToArchive(location, files.clipboard));
      if (added != null) select(added);
      return;
    }
    final result = await pasteInto(location);
    if (context.mounted && result != null && result.isNotEmpty) select(result);
  }

  Future<List<Entry>?> pasteInto(Entry folder) => FileDelivery.run(context, session, () => files.planPaste(folder));

  Future<List<Entry>?> sendTo(Entry folder, {bool move = false}) =>
      FileDelivery.run(context, session, () => files.planTransfer(selected, folder, move: move));

  void remove() {
    if (selected.isEmpty) return;
    if (selected.every((e) => e.parent == files.recycle)) {
      purge(selected);
    } else if (editable) {
      session.attempt(() => files.recycleItems(selected));
      select([]);
    }
  }

  Future<void> purge(List<Entry> entries) async {
    if (entries.isEmpty) return;
    final answer = await WinDialog.confirm(
      context,
      title: '永久删除',
      message: '确定要永久删除这 ${entries.length} 个项目吗？此操作无法撤销。',
      icon: const ShellIcon('recycle', size: 34),
      accept: '是(Y)',
      cancel: '否(N)',
      destructive: true,
    );
    if (!answer || !context.mounted) return;
    session.attempt(() => files.purge(entries));
    select([]);
  }

  void restore() {
    session.attempt(() => files.restore(selected));
    select([]);
  }

  void makeShortcut() {
    final item = single;
    if (item == null || item.kind == .shortcut) return;
    final name = files.unique(files.desktop, '${item.stem} - 快捷方式.lnk');
    session.attempt(() => files.create(files.desktop, kind: .shortcut, name: name, target: item.target ?? item.path));
  }

  /// 全局快捷键应在编辑器之外调用；所有编辑键优先留给当前输入框。
  bool key(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (Shortcut.undo.matches(event)) {
      files.undo();
    } else if (Shortcut.redo.matches(event) || const Shortcut(.keyY, control: true).matches(event)) {
      files.redo();
    } else if (Shortcut.copy.matches(event)) {
      copy();
    } else if (Shortcut.cut.matches(event)) {
      copy(cut: true);
    } else if (Shortcut.paste.matches(event)) {
      paste();
    } else if (ShellMenu.delete.matches(event)) {
      remove();
    } else if (const Shortcut(.f2).matches(event)) {
      if (single != null && editable) rename(single!);
    } else if (const Shortcut(.keyN, control: true, shift: true).matches(event)) {
      if (location.writable) create();
    } else if (const Shortcut(.enter, alt: true).matches(event)) {
      properties();
    } else if (const Shortcut(.enter).matches(event) && single != null) {
      open(single!);
    } else {
      return false;
    }
    return true;
  }

  List<MenuItem> get newItems => [
    MenuItem(title: '文件夹(F)', leading: const ShellIcon('folder', size: 16), onPressed: create),
    const MenuItem.divider(),
    MenuItem(title: '文本文档', leading: const WinStockIcon(.text), onPressed: () => create(.text)),
    MenuItem(title: '压缩(zipped)文件夹', leading: const ShellIcon('archive', size: 16), onPressed: () => create(.archive)),
  ];

  List<MenuItem> get backgroundItems => [
    MenuItem(title: '粘贴(P)', disabled: !canPaste, onPressed: paste, shortcut: Shortcut.paste),
    if (files.canUndo) MenuItem(title: files.undoLabel, shortcut: Shortcut.undo, onPressed: files.undo),
    if (files.canRedo) MenuItem(title: files.redoLabel, shortcut: Shortcut.redo, onPressed: files.redo),
    if (location.writable) ...[const MenuItem.divider(), MenuItem(title: '新建(W)', children: newItems)],
  ];

  List<MenuItem> get selectionItems {
    final item = single;
    final handlers = item == null ? const <DeskApp>[] : session.prefs.handlers(item.kind);
    if (selected.isEmpty) return const [];
    if (selected.every((entry) => entry.parent == files.recycle)) {
      return [
        MenuItem(title: '还原(E)', onPressed: restore, leading: const WinIcon(.undo)),
        const MenuItem.divider(),
        MenuItem(title: '删除(D)', onPressed: remove, shortcut: ShellMenu.delete),
        MenuItem(title: '属性(R)', onPressed: properties),
      ];
    }
    return [
      if (item != null) ...[
        // Enter 在文件列表由 key() 处理，在菜单内必须留给当前聚焦的行（包括子菜单）。
        MenuItem(title: '打开(O)', style: ShellMenu.defaultAction, onPressed: () => open(item)),
        if (handlers.isNotEmpty)
          MenuItem(
            title: '打开方式(H)',
            children: [
              for (final app in handlers)
                MenuItem(
                  title: app.title,
                  leading: app.icon(16),
                  onPressed: () => session.openEntry(item, using: app),
                ),
              const MenuItem.divider(),
              MenuItem(
                title: '更改默认应用(C)...',
                onPressed: () => session.launch(.settings, page: 'defaults'),
              ),
            ],
          ),
        if (item.kind == .archive && onExtract != null)
          MenuItem(
            title: '全部提取(A)...',
            disabled: item.children.isEmpty,
            onPressed: () => onExtract!(item),
            leading: const ShellIcon('archive', size: 16),
          ),
        if (item.browsable)
          MenuItem(
            title: '在新窗口中打开(E)',
            onPressed: () => session.launch(.explorer, file: item, newWindow: true),
          ),
        if (item == files.recycle)
          MenuItem(
            title: '清空回收站(B)',
            disabled: item.children.isEmpty,
            onPressed: () => purge(item.children.toList()),
            leading: const ShellIcon('recycle', size: 16),
          ),
        if (item.folder && item.kind == .folder)
          MenuItem(
            title: files.pinned.contains(item) ? '从“快速访问”取消固定' : '固定到“快速访问”',
            onPressed: () => files.pin(item, !files.pinned.contains(item)),
            leading: const WinIcon(.pin, size: 14),
          ),
        const MenuItem.divider(),
      ],
      if (canCopy) ...[
        MenuItem(title: '剪切(T)', disabled: !editable, onPressed: () => copy(cut: true), shortcut: Shortcut.cut),
        MenuItem(title: '复制(C)', onPressed: copy, shortcut: Shortcut.copy),
        MenuItem(
          title: '发送到(N)',
          children: [
            if (item != null && item.kind != .shortcut)
              MenuItem(title: '桌面快捷方式', onPressed: makeShortcut, leading: const ShellIcon('desktop', size: 16)),
            if (location.writable)
              MenuItem(title: '压缩(zipped)文件夹', onPressed: compress, leading: const ShellIcon('archive', size: 16)),
            MenuItem(
              title: '文档',
              leading: const ShellIcon('documents', size: 16),
              onPressed: () => sendTo(files.documents),
            ),
          ],
        ),
        const MenuItem.divider(),
      ],
      if (editable) ...[
        MenuItem(title: '删除(D)', onPressed: remove, shortcut: ShellMenu.delete),
        MenuItem(
          title: '重命名(M)',
          disabled: item == null,
          onPressed: item == null ? null : () => rename(item),
          shortcut: const Shortcut(.f2),
        ),
        const MenuItem.divider(),
      ],
      MenuItem(title: '属性(R)', onPressed: properties, shortcut: const Shortcut(.enter, alt: true)),
    ];
  }

  Future<void> properties() => showProperties(context, session, selected.isEmpty ? [location] : selected.toList());

  /// 从桌面、文件夹或进程窗口打开同一份属性表。调用方可以附加专用页签。
  static Future<void> showProperties(
    BuildContext context,
    DesktopSession session,
    List<Entry> items, {
    ({String title, Widget content})? extra,
  }) async {
    await WinDialog.show<bool>(
      context,
      width: 408,
      builder: (_) => _FileProperties(session: session, items: items, extra: extra),
    );
  }
}

/// 列表和桌面统一使用的行内重命名框。选中文件主名，保留扩展名，Esc 不写入。
class const FileNameEditor({super.key, required final Entry entry, required final VoidCallback onEnd})
    extends StatefulWidget {
  @override
  State<FileNameEditor> createState() => _NameState();
}

class _NameState extends State<FileNameEditor> {
  final _field = GlobalKey<InputState>();
  final _focus = FocusNode(debugLabel: '重命名');
  late final _initial = widget.entry.name;
  late final _draft = ValueNotifier(_initial);
  bool _done = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      _field.currentState?.setSelection(TextSelection(baseOffset: 0, extentOffset: widget.entry.stem.length));
    });
  }

  @override
  void dispose() {
    _draft.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _finish({bool cancel = false, bool blur = false}) {
    if (_done || !mounted) return;
    final name = _field.currentState?.text ?? _initial;
    final files = DesktopSession.of(context).files;
    if (!cancel && files.available(widget.entry) && name != _initial) {
      try {
        files.rename(widget.entry, name);
      } on FileProblem catch (e) {
        if (!blur) {
          setState(() => _problem = e.message);
          _focus.requestFocus();
          return;
        }
        DesktopSession.of(context).notice('重命名', e.message, source: .explorer);
      }
    }
    _done = true;
    widget.onEnd();
  }

  @override
  Widget build(BuildContext context) => Input(
    key: _field,
    modelValue: _draft,
    focusNode: _focus,
    autofocus: true,
    style: const Style(fontSize: 12, lineHeight: 1.35, minHeight: 20, padding: EdgeInsets.symmetric(horizontal: 3)),
    themeData: WinInputThemeData(
      error: _problem != null,
      suffix: _problem == null
          ? null
          : Tooltip(
              message: _problem!,
              child: const WinIcon(.info, color: Color(0xffc22b1c)),
            ),
    ),
    onChanged: (_) {
      if (_problem != null) setState(() => _problem = null);
    },
    onKeyEvent: (_, e) {
      if (e is! KeyDownEvent || _field.currentState?.editingValue.value.composing.isCollapsed == false) {
        return .ignored;
      }
      if (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter) {
        _finish();
        return .handled;
      }
      if (e.logicalKey == LogicalKeyboardKey.escape) {
        _finish(cancel: true);
        return .handled;
      }
      return .ignored;
    },
    onSubmitted: (_) => _finish(),
    onBlur: (_) => _finish(blur: true),
  );
}
