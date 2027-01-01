part of 'resources.dart';

/// 每张表单独保留排序、列宽和当前行。折叠时释放表格和滚动控制器，不保留屏外显示树。
class _TableView {
  int? sort;
  double? height;
  bool ascending = false;
  Object? selected;
  final widths = <Object, double>{};
}

class const _ResourceTable({
  super.key,
  required final _ResourcesState owner,
  required final MonitorSection section,
  required final _TableView view,
  required final double scale,
  required final List<MonitorLine> rows,
}) extends StatefulWidget {
  @override
  State<_ResourceTable> createState() => _ResourceTableState();
}

class _ResourceTableState extends State<_ResourceTable> {
  _ResourcesState get owner => widget.owner;
  ResourceReport get report => owner.report;
  MonitorSection get section => widget.section;
  _TableView get view => widget.view;
  final _focus = FocusNode(debugLabel: '资源表格');
  late final _table = TableController(
    rowKey: 'id',
    focusNode: _focus,
    sortRequired: true,
    columnWidths: view.widths,
    headerCellBuilder: _header,
    emptyBuilder: (_, _) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 9),
      child: Text(
        _empty,
        style: .new(fontSize: 12, color: owner.ink, textAlign: .center),
      ),
    ),
  );

  String get _empty => switch (section) {
    .handles when report.handleQuery.trim().isNotEmpty => '没有找到匹配的句柄。',
    .handles when report.checked.isEmpty => '选择进程或搜索句柄以查看结果。',
    .modules when report.checked.isEmpty => '选择进程以查看关联的模块。',
    .connections || .network || .traffic when !owner.monitor.connected => '没有活动的网络连接。',
    .services => '所选进程没有正在运行的服务。',
    _ => '没有可显示的项目。',
  };

  @override
  void initState() {
    super.initState();
    _bind(initial: true);
  }

  @override
  void didUpdateWidget(_ResourceTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bind(rescale: widget.scale != oldWidget.scale);
  }

  @override
  void dispose() {
    _table.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _bind({bool initial = false, bool rescale = false}) {
    _table.update(
      columns: initial || rescale ? [for (final (i, field) in section.columns.indexed) _column(i, field)] : null,
      data: [for (final row in widget.rows) row.toRow()],
    );
    if (initial) {
      final field = view.sort ?? section.sort;
      if (field != null) _table.sort(field, ascending: view.ascending);
    }
    if (view.selected != null && !widget.rows.any((r) => r.key == view.selected)) view.selected = null;
    _table.currentRowKey = view.selected;
  }

  void _select(MonitorLine row) {
    _table.currentRowKey = view.selected = row.key;
    _focus.requestFocus();
  }

  Widget _header(BuildContext context, TableHeaderCellScope scope) {
    final header = WinDetailsHeader(scope: scope);
    if (!section.main || scope.header.columnKey != 0) return header;
    final ids = [for (final row in widget.rows) row.process!.pid];
    final count = ids.where(report.checked.contains).length;
    return Row(
      children: [
        const SizedBox(width: 5),
        Div(
          semantics: .new(label: '筛选所有列出的进程'),
          child: Checkbox.toggle(
            key: ValueKey('res-all-${section.name}'),
            value: count > 0 && count == ids.length,
            indeterminate: count > 0 && count < ids.length,
            disabled: ids.isEmpty,
            onChanged: (value) => owner._filter(ids, value),
          ),
        ),
        Expanded(child: header),
      ],
    );
  }

  TableColumn _column(int i, MonitorColumn field) => TableColumn(
    key: i,
    prop: '$i',
    title: field.label,
    sort: true,
    initialSortAscending: !field.number || field.label == 'PID',
    minWidth: field.flex
        ? field.width
        : field.label == 'PID'
        ? 44 * widget.scale
        : 44,
    width: field.flex ? null : field.width * widget.scale,
    align: field.number ? TextAlign.right : TextAlign.left,
    slotBuilder: (context, cell) {
      final row = cell.row['line']! as MonitorLine;
      final process = row.process;
      final checked = process != null && report.checked.contains(process.pid);
      final blue = process?.suspended == true && !owner.contrast;
      final text = Text(
        row.text(i, field),
        key: i == 0 ? ValueKey('res-row-${section.name}-${row.key}') : null,
        style: .new(
          fontSize: 12,
          lineHeight: 1.24,
          color: blue ? Color(owner.dark ? 0xff8ccfff : 0xff0000ff) : owner.ink,
          maxLines: 1,
          textOverflow: .ellipsis,
          textAlign: field.number ? TextAlign.right : TextAlign.left,
        ),
      );
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: i == 0 && section.main && process != null
            ? Row(
                children: [
                  Div(
                    semantics: .new(label: '筛选 ${process.executable}，PID ${process.pid}'),
                    child: Checkbox.toggle(
                      key: ValueKey('res-check-${section.name}-${process.pid}'),
                      value: checked,
                      onChanged: (value) => owner._filter([process.pid], value),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(child: text),
                ],
              )
            : Div(
                style: .new(alignment: field.number ? Alignment.centerRight : Alignment.centerLeft, width: '100%'),
                child: text,
              ),
      );
    },
  );

  KeyEventResult _keys(FocusNode _, KeyEvent event) {
    if (!_focus.hasPrimaryFocus || event is! KeyDownEvent) return .ignored;
    final row = widget.rows.where((row) => row.key == view.selected).firstOrNull;
    if (row == null) return .ignored;
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      owner._details(row);
    } else if (event.logicalKey == LogicalKeyboardKey.space && section.main) {
      final pid = row.process!.pid;
      owner._filter([pid], !report.checked.contains(pid));
    } else {
      return .ignored;
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    onKeyEvent: _keys,
    child: Div(
      style: .new(
        vars: {
          Tokens.table: WinTableThemeData(
            active: owner.window.active,
            styleBuilder: (skin) => skin.copyWith(rowHeight: 21, headerHeight: 23, cellPadding: EdgeInsets.zero),
          ),
        },
      ),
      child: Table(
        controller: _table,
        event: TableEvent(
          onCurrentChanged: (row) => view.selected = row?['id'],
          onRowTap: (row) => _select(row.row['line']! as MonitorLine),
          onRowDoubleTap: (row) => owner._details(row.row['line']! as MonitorLine),
          onRowSecondaryTap: (row, offset) {
            final line = row.row['line']! as MonitorLine;
            _select(line);
            owner._menu(section, line, offset);
          },
          onSort: (sort) {
            view.sort = sort.columnKey as int;
            view.ascending = sort.ascending;
          },
          onColumnWidthsChanged: view.widths.addAll,
        ),
      ),
    ),
  );
}
