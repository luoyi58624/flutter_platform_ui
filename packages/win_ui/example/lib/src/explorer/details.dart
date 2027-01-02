part of 'app.dart';

/// 详细模式只把可见单元格交给基础表格。文件身份是行键，改名和排序时不会错选其他行。
class const _Details({super.key, required final _ExplorerState owner, required final bool active})
    extends StatefulWidget {
  @override
  State<_Details> createState() => _DetailsState();
}

class _DetailsState extends State<_Details> {
  _ExplorerState get owner => widget.owner;
  ExplorerModel get model => owner.model;
  late final _table = TableController(
    rowKey: 'entry',
    localSort: false,
    sortRequired: true,
    focusNode: owner.listFocus,
    columnWidths: owner._columnWidths,
    headerCellBuilder: WinDetailsHeader.buildCell,
    emptyBuilder: (context, _) => Text(_emptyText, style: .new(color: owner.muted, fontSize: 12)),
  );
  int _revision = -1;
  int _route = -1;
  (bool, bool, bool)? _columns;
  String get _emptyText => model.searching
      ? '没有与搜索条件匹配的项。'
      : model.trash
      ? '回收站为空。'
      : '此文件夹为空。';

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Details oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _table.dispose();
    super.dispose();
  }

  void reveal(Entry e) => unawaited(_table.scrollTo(e));

  void _sync() {
    if (_revision != model.revision) {
      final arrangement = (model.trash, model.searching, model.archive != null);
      final navigation = _route != model.routeRevision;
      _revision = model.revision;
      _route = model.routeRevision;
      _table.update(
        columns: _columns == arrangement ? null : model.columns.map(_column),
        data: [
          for (final e in model.rows) {'entry': e},
        ],
      );
      _columns = arrangement;
      if (_table.sortState?.columnKey != model.sort || _table.sortState?.ascending != model.ascending) {
        _table.sort(model.sort, ascending: model.ascending);
      }
      if (navigation && model.rows.isNotEmpty) owner.reveal(model.current ?? model.rows.first);
    }
    _table.currentRowKey = model.current;
    _table.selectedRowKeys = model.selected;
  }

  TableColumn _column(FileColumn col) => TableColumn(
    key: col,
    title: col.label,
    initialSortAscending: true,
    width: switch (col) {
      .name => 273,
      .size => 96,
      .compressed => 116,
      .type => 138,
      .modified || .deleted => 155,
      .parent || .original => 245,
    },
    minWidth: col == .name ? 88 : 60,
    align: col == .size || col == .compressed ? TextAlign.right : TextAlign.left,
    slotBuilder: (context, cell) {
      final entry = cell.rowKey as Entry;
      final label = col == .name ? model.display(entry) : col.text(entry);
      final input = entry == owner.editing && col == .name;
      final text = Text(
        label,
        style: .new(
          fontSize: 13,
          lineHeight: 1.25,
          fontFeatureSettings: col == .name || col == .type ? null : const [FontFeature.tabularFigures()],
          color: col == .name ? owner.ink : owner.muted,
          textDecorationLine: col == .name && owner.prefs.singleClick ? TextDecoration.underline : null,
          maxLines: 1,
          textOverflow: .ellipsis,
        ),
      );
      final content = col == .name
          ? Row(
              key: ValueKey('file-${entry.id}'),
              children: [
                if (owner.checks) ...[
                  SizedBox.square(
                    dimension: 16,
                    child: Center(
                      child: Checkbox.toggle(
                        value: model.contains(entry),
                        onChanged: (_) => owner.point(entry, toggle: true),
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                ],
                Div(
                  style: .new(opacity: model.files.isCut(entry) || entry.hidden ? .52 : 1),
                  child: ShellIcon.entry(entry),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: input ? FileNameEditor(key: ObjectKey(entry), entry: entry, onEnd: owner.endRename) : text,
                ),
              ],
            )
          : Div(
              style: .new(
                alignment: col == .size || col == .compressed ? Alignment.centerRight : Alignment.centerLeft,
                width: '100%',
              ),
              child: text,
            );
      return FileSite(
        item: entry,
        directory: model.folder,
        onReceived: owner.select,
        child: SizedBox.expand(
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: content),
        ),
      );
    },
  );

  void _keyboard(Map<String, Object?>? data) {
    if (data == null) return;
    // Table 仅在 current 真正变化时发出此通知；鼠标的 Ctrl/Shift 由 onRowTap 统一处理。
    const movement = [
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.pageUp,
      LogicalKeyboardKey.pageDown,
    ];
    if (HardwareKeyboard.instance.logicalKeysPressed.any(movement.contains)) {
      owner.point(data['entry']! as Entry, keyboard: true);
    }
  }

  @override
  Widget build(BuildContext context) => Div(
    style: .new(
      vars: {
        Tokens.table: WinTableThemeData(
          active: widget.active,
          styleBuilder: (skin) =>
              skin.copyWith(rowHeight: 24, headerHeight: 32, cellPadding: EdgeInsets.zero, currentRow: null),
        ),
      },
    ),
    child: Table(
      controller: _table,
      event: TableEvent(
        onSort: (sort) => model.order(sort.columnKey as FileColumn, ascending: sort.ascending),
        onCurrentChanged: _keyboard,
        onRowTap: (row) => owner.point(row.rowKey as Entry),
        onRowDoubleTap: owner.single
            ? null
            : (row) {
                final keys = HardwareKeyboard.instance;
                if (!keys.isControlPressed && !keys.isShiftPressed && owner.editing == null) {
                  owner.open(row.rowKey as Entry);
                }
              },
        onRowSecondaryTap: (row, pos) => owner.contextMenu(row.rowKey as Entry, pos),
        onColumnWidthsChanged: (widths) => owner._columnWidths.addAll(widths),
      ),
    ),
  );
}
