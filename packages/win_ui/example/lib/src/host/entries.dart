part of 'explorer.dart';

/// 表格只渲染可见行。行键使用当前目录内的完整文件名，刷新、排序时不按行序号复用选区。
class const _Entries({super.key, required final _ExplorerState owner, required final bool active})
    extends StatefulWidget {
  @override
  State<_Entries> createState() => _EntriesState();
}

class _EntriesState extends State<_Entries> {
  _ExplorerState get owner => widget.owner;
  HostFolder get model => owner.model;
  final _popup = GlobalKey<PopupState>();
  List<HostEntry>? _rows;
  int _revision = -1;
  int _reveal = 0;
  late final _table = TableController(
    rowKey: 'name',
    localSort: false,
    sortRequired: true,
    focusNode: owner._list,
    headerCellBuilder: WinDetailsHeader.buildCell,
    emptyBuilder: (_, _) => Text(
      model.loading
          ? '正在读取…'
          : model.query.isEmpty
          ? '此文件夹为空。'
          : '没有与筛选条件匹配的项。',
      style: .new(color: owner.muted, fontSize: 12),
    ),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Entries oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (_rows == model.rows && _revision == model.selectionRevision) return;
    if (_rows != model.rows) {
      _table.update(
        columns: _rows == null ? HostOrder.values.map(_column) : null,
        data: [
          for (final entry in model.rows) {'name': entry.name, 'entry': entry},
        ],
      );
      _rows = model.rows;
    }
    if (_table.sortState?.columnKey != model.order || _table.sortState?.ascending != model.ascending) {
      _table.sort(model.order, ascending: model.ascending);
    }
    _table.currentRowKey = model.selected;
    _table.selectedRowKeys = model.selection.toList();
    _revision = model.selectionRevision;
    if (_reveal != model.revealRevision) {
      _reveal = model.revealRevision;
      if (model.selected case final target?) unawaited(_table.scrollTo(target));
    }
  }

  @override
  void dispose() {
    _table.dispose();
    super.dispose();
  }

  void _keyboard(Map<String, Object?>? row) {
    const movement = <LogicalKeyboardKey>[.arrowDown, .arrowUp, .home, .end, .pageDown, .pageUp];
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.logicalKeysPressed.any(movement.contains) && row != null) {
      model.select(row['entry']! as HostEntry, extend: keyboard.isShiftPressed);
    }
  }

  HostEntry? get _selected => model.current;

  void _open(HostEntry entry) {
    final path = model.path;
    if (path == null) return;
    if (entry.folder && !entry.reparse) {
      owner._navigate(LocalPath.child(path, entry.name));
    } else if (owner.control != null && !entry.reparse && entry.created != null) {
      unawaited(owner._openFile(entry));
    } else {
      _properties(entry);
    }
  }

  /// 属性只使用枚举结果，查看属性不会启动关联程序。
  void _properties(HostEntry entry) {
    final attributes = [
      if (entry.readOnly) '只读',
      if (entry.hidden) '隐藏',
      if (entry.system) '系统',
      if (entry.reparse) '重解析点',
    ];
    final location = model.path;
    WinDialog.show<void>(
      context,
      builder: (context) => WinDialog(
        title: '${entry.name} 属性',
        actions: [Button(autofocus: true, onTap: (_) => Navigator.pop(context), child: '确定')],
        child: Column(
          crossAxisAlignment: .start,
          mainAxisSize: .min,
          children: [
            Row(
              children: [
                ShellIcon(_fallback(entry), size: 32),
                const SizedBox(width: 10),
                Expanded(child: Text(entry.name)),
              ],
            ),
            const SizedBox(height: 16),
            Text('位置：$location'),
            if (!entry.folder) Text('大小：${HostFormat.bytes(entry.bytes)}（${entry.bytes} 字节）'),
            Text('修改时间：${HostFormat.modified(entry.modifiedMs)}'),
            if (attributes.isNotEmpty) Text('属性：${attributes.join('、')}'),
            if (entry.reparse) const Text('本机视图不跟随重解析点。'),
            if (owner.control == null) const Text('本机只读模式不会打开或修改文件。'),
          ],
        ),
      ),
    );
  }

  List<MenuItem> _menu() {
    final item = _selected;
    final single = model.selection.length == 1;
    final open = item != null && (item.folder || owner.control != null) && !item.reparse && single;
    return [
      if (item != null) ...[
        if (open) .new(title: '打开(O)', style: ShellMenu.defaultAction, onPressed: () => _open(item)),
        if (owner.control != null) ...[if (open) const .divider(), ...owner._editMenu(), if (single) const .divider()],
        if (single) .new(title: '属性(R)', onPressed: () => _properties(item)),
        if (owner.control == null) const .divider(),
      ],
      if (item == null || owner.control == null) ...[
        .new(title: '刷新(E)', onPressed: model.refresh),
        .new(title: '隐藏的项目(H)', selected: model.showHidden, onPressed: model.toggleHidden),
      ],
      if (owner.control != null && item == null) ...[
        const .divider(),
        .new(title: '粘贴(P)', disabled: !owner._here, onPressed: owner._paste),
        if (owner._undo != null) owner._undoMenu,
        owner._newMenu,
      ],
    ];
  }

  String _fallback(HostEntry e) => e.folder
      ? 'folder'
      : switch (e.extension) {
          '.txt' => 'text',
          '.zip' => 'archive',
          '.pdf' => 'pdf',
          '.xlsx' || '.xls' => 'excel',
          '.docx' || '.doc' => 'winWord',
          _ => 'document',
        };

  Widget _type(HostEntry entry, bool icon) {
    final suffix = entry.extension;
    Widget content(HostFileType? type) {
      if (icon) {
        final image = type?.png;
        return image == null
            ? ShellIcon(_fallback(entry), size: 16, shortcut: entry.reparse)
            : SizedBox.square(
                dimension: 16,
                child: Image.memory(image, fit: .contain, filterQuality: .medium),
              );
      }
      var label = type?.name ?? '';
      if (label.isEmpty) label = suffix.isEmpty ? '文件' : '${suffix.substring(1).toUpperCase()} 文件';
      return Text(label, style: const .new(maxLines: 1, textOverflow: .ellipsis));
    }

    if (suffix.isEmpty || entry.reparse) return content(null);
    final type = model.typeOf(suffix);
    if (type is Future<HostFileType?>) {
      return FutureBuilder<HostFileType?>(
        key: ValueKey(suffix),
        future: type,
        builder: (_, snapshot) => content(snapshot.data),
      );
    }
    return content(type);
  }

  TableColumn _column(HostOrder field) {
    final (label, width) = switch (field) {
      .name => ('名称', 300.0),
      .modified => ('修改日期', 165.0),
      .type => ('类型', 165.0),
      .size => ('大小', 105.0),
    };
    return .new(
      key: field,
      title: label,
      initialSortAscending: true,
      width: width,
      minWidth: field == .name ? 98 : 60,
      align: field == .size ? .right : .left,
      slotBuilder: (_, cell) {
        final item = cell.row['entry']! as HostEntry;
        return switch (field) {
          .name => Row(
            key: ValueKey('host-file-${item.name}'),
            children: [
              if (item.hidden) Div(style: const .new(opacity: .55), child: _type(item, true)) else _type(item, true),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  item.name,
                  style: .new(color: owner.ink, maxLines: 1, textOverflow: .ellipsis),
                ),
              ),
            ],
          ),
          .type => item.folder ? '文件夹' : _type(item, false),
          .modified => HostFormat.modified(item.modifiedMs),
          .size => item.folder ? null : '${(item.bytes + 1023) ~/ 1024} KB',
        };
      },
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.enter) return .ignored;
      final item = _selected;
      if (item == null) return .ignored;
      if (HardwareKeyboard.instance.isAltPressed) {
        _properties(item);
      } else {
        _open(item);
      }
      return .handled;
    },
    child: ContextMenu(
      triggers: const {.longPress},
      popupKey: _popup,
      style: ShellMenu.fileStyle(context),
      getMenus: _menu,
      child: Div(
        event: .new(
          behavior: .opaque,
          onTap: (_) {
            owner._list.requestFocus();
            model.select(null);
          },
          onSecondaryTap: (event) {
            model.select(null);
            _popup.currentState?.open(position: event.globalPosition);
          },
        ),
        child: Div(
          style: .new(
            vars: {
              Tokens.table: WinTableThemeData(
                active: widget.active,
                styleBuilder: (style) => style.copyWith(
                  rowHeight: 24,
                  headerHeight: 32,
                  currentRow: null,
                  cell: style.cell.copyWith(fontSize: 13, lineHeight: 1.25, color: owner.muted),
                ),
              ),
            },
          ),
          child: Table(
            controller: _table,

            // 让单元格直接绘制普通字段，大小列沿用列定义的右对齐。
            event: .new(
              onSort: (sort) => model.sort(sort.columnKey as HostOrder, sort.ascending),
              onCurrentChanged: _keyboard,
              onRowTap: (row) {
                final item = row.row['entry']! as HostEntry;
                owner._list.requestFocus();
                final keys = HardwareKeyboard.instance;
                model.select(item, extend: keys.isShiftPressed, toggle: keys.isControlPressed);
                if (owner.session.prefs.singleClick && !keys.isControlPressed && !keys.isShiftPressed) _open(item);
              },
              onRowDoubleTap: owner.session.prefs.singleClick
                  ? null
                  : (row) {
                      final keys = HardwareKeyboard.instance;
                      if (!keys.isControlPressed && !keys.isShiftPressed) _open(row.row['entry']! as HostEntry);
                    },
              onRowSecondaryTap: (row, position) {
                owner._list.requestFocus();
                model.select(row.row['entry']! as HostEntry, contextMenu: true);
                _popup.currentState?.open(position: position);
              },
            ),
          ),
        ),
      ),
    ),
  );
}
