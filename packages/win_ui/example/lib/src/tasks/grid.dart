part of 'app.dart';

/// 多个选项卡共享真实的表头、列宽与虚拟数据行；非可见单元格不绘制热力图。
class const _TaskGrid({
  super.key,
  required final _TaskState owner,
  required final _Sheet sheet,
  required final bool active,
  required final bool dense,
  required final double viewportWidth,
  required final double scale,
}) extends StatefulWidget {
  @override
  State<_TaskGrid> createState() => _GridState();
}

class _GridState extends State<_TaskGrid> {
  _TaskState get owner => widget.owner;
  _Sheet get sheet => widget.sheet;
  TaskPage get page => owner.page;
  _PageState get view => owner.view;
  bool get totals => !widget.dense && (page == .processes || page == .users);
  bool get focused => _focus.hasFocus;
  final _focus = FocusNode(debugLabel: '任务管理器列表');
  late final _table = TableController(
    rowKey: 'id',
    localSort: false,
    focusNode: _focus,
    headerCellBuilder: _header,
    emptyBuilder: (_, _) => Center(
      child: Text('没有可显示的项目。', style: .new(color: owner.muted)),
    ),
  );
  TaskPage? _page;
  List<_Field> _fields = const [];

  @override
  void initState() {
    super.initState();
    _sync();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && owner.window.active && ModalRoute.isCurrentOf(context) != false) _focus.requestFocus();
    });
  }

  @override
  void didUpdateWidget(_TaskGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync(
      rescale: oldWidget.scale != widget.scale || oldWidget.viewportWidth != widget.viewportWidth && page == .processes,
    );
  }

  @override
  void dispose() {
    _table.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _sync({bool rescale = false}) {
    final changed =
        _page != page ||
        _fields.length != sheet.fields.length ||
        _fields.indexed.any((entry) => entry.$2 != sheet.fields[entry.$1]);
    _page = page;
    _fields = sheet.fields;
    if (changed) _table.currentRowKey = null;
    _table.update(
      // 已选列只做升降序切换；切入尚未排序的页面或隐藏排序列后必须允许清除旧标记。
      sortRequired: view.sort != null,
      columns: changed || rescale ? _fields.map(_column) : null,
      columnWidths: changed ? view.widths : null,
      data: [
        for (final line in sheet.lines) {'id': line.id, 'line': line},
      ],
    );
    final field = view.sort;
    if (field != null &&
        _fields.contains(field) &&
        (_table.sortState?.columnKey != field || _table.sortState?.ascending != view.ascending)) {
      _table.sort(field, ascending: view.ascending);
    } else if (field == null && _table.sortState != null) {
      _table.clearSort();
    }
    final current = owner.selected;
    _table.currentRowKey = current?.id;
    _table.selectedRowKeys = current == null || current.heading ? const [] : [current.id];
    if (changed && sheet.lines.isNotEmpty) {
      unawaited(_table.scrollTo(current?.id ?? sheet.lines.first.id));
    }
  }

  void reveal(Object id) {
    _focus.requestFocus();
    unawaited(_table.scrollTo(id));
  }

  // 表格自身处理上下键；将未处理的左右键交给窗口，避免覆盖内核绑定的 FocusNode 回调。
  KeyEventResult moveInGroup(LogicalKeyboardKey key) {
    final line = owner.selected;
    if (!_focus.hasFocus || line == null) return .ignored;
    final open = key == LogicalKeyboardKey.arrowRight;
    if (!open && key != LogicalKeyboardKey.arrowLeft) return .ignored;
    if (line.expandable) {
      if (open != _isOpen(line)) owner._toggle(line.id);
    } else if (line.item case final TaskRow task when !open && line.child) {
      final parent = page == .users ? _User.current : task.first.app;
      if (parent != null) {
        owner._choose(parent);
        reveal(parent);
      }
    } else {
      return .ignored;
    }
    return .handled;
  }

  bool _isOpen(_Line line) => line.heading ? !owner.folded.contains(line.item) : owner.expanded.contains(line.id);

  Widget _header(BuildContext context, TableHeaderCellScope scope) {
    final field = scope.header.columnKey as _Field;
    final end = totals && field.meter;
    final label = owner._fieldName(field);
    final number = end ? owner._total(field) : null;
    final sorted = scope.sorted;
    final face = Color(owner.dark ? 0xfff0f0f0 : 0xff111111);
    Widget text(String label, double size, Color color) => Text(
      label,
      style: .new(fontSize: size, lineHeight: 1.14, color: color, maxLines: 1, textOverflow: .ellipsis),
    );
    final content = WinDetailsHeader(
      key: ValueKey('task-field-${field.name}'),
      scope: scope,
      alignEnd: end,
      indicatorAlignment: end ? Alignment.topLeft : Alignment.topCenter,
      background: sorted ? Color(owner.dark ? 0xff384754 : 0xffe5f3ff) : null,
      child: Column(
        crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        mainAxisAlignment: end
            ? MainAxisAlignment.spaceBetween
            : totals
            ? MainAxisAlignment.end
            : MainAxisAlignment.center,
        children: [
          if (number != null)
            Flexible(
              child: FittedBox(fit: BoxFit.scaleDown, child: text(number, 18, face)),
            ),
          Flexible(
            flex: totals ? 0 : 1,
            child: Padding(
              padding: EdgeInsets.only(bottom: totals ? 4 : 1),
              child: text(label, 13, Color(owner.dark ? 0xffdddddd : 0xff3f5469)),
            ),
          ),
        ],
      ),
    );
    return switch (page) {
      .processes => WinContextMenu(getItems: owner._columnMenu, child: content),
      .details => WinContextMenu(getItems: () => owner._detailsMenu(field), child: content),
      _ => content,
    };
  }

  // 默认窗口把剩余空间分给名称列，给垂直滚动条留位。列拖动结果由控制器优先保留；
  // 小窗与放大字体不会为了塞下全部列而把名称、PID 和资源单位挤到不可读。
  double _preferredWidth(_Field field) {
    final width = owner._width(field);
    if (field != .name) return width * widget.scale;
    if (page != .processes) return width;
    final used = _fields
        .where((f) => f != .name)
        .fold<double>(0, (sum, f) => sum + owner._width(f) * widget.scale);
    return (widget.viewportWidth - used).clamp(246.0, 370.0);
  }

  TableColumn _column(_Field field) => TableColumn(
    key: field,
    title: owner._fieldName(field),
    width: _preferredWidth(field),
    minWidth: field == .name
        ? 128
        : field.number
        ? 56
        : 42,
    sort: true,
    initialSortAscending: !field.number || field == .pid,
    align: field.number ? TextAlign.right : TextAlign.left,
    slotBuilder: (context, cell) => _cell(cell.row['line']! as _Line, field),
  );

  Widget _cell(_Line line, _Field field) {
    final name = field == .name;
    final value = owner._text(line, field);
    final heat = owner._heat(line, field);
    final edge = Color(owner.dark ? 0xff404040 : 0xffefefef);
    final border = heat != null ? Color(owner.dark ? 0xff595139 : 0xfff3e5aa) : edge;
    final detail = page == .details || page == .services;
    final padding = detail ? 6.0 : 8.0;
    final fg = owner.ink;
    Widget? child;
    if (name) {
      child = _name(line, detail);
    } else if (!line.heading) {
      final suspended = field == .status && value == '已挂起' && totals;
      child = suspended
          ? const WinTooltip(message: '此进程处于挂起状态，以提高系统性能。', child: _Leaf())
          : Text(
              value,
              style: .new(
                color: fg,
                fontSize: 13,
                lineHeight: 1.25,
                fontFeatureSettings: field.number ? const [FontFeature.tabularFigures()] : null,
                maxLines: 1,
                textOverflow: .ellipsis,
              ),
            );
    }
    return _TaskCell(
      heat: heat,
      border: detail ? null : border,
      padding: name ? .zero : .symmetric(horizontal: padding),
      alignment: field.number ? .centerRight : .centerLeft,
      child: child,
    );
  }

  Widget _name(_Line line, bool detail) {
    final task = line.item;
    final heading = line.heading;
    final id = task is TaskRow ? task.id : task;
    final idText = id is Enum ? id.name : id.toString();
    final arrow = line.expandable;
    final offset = line.child
        ? 37.0
        : totals
        ? 3.0
        : detail
        ? 6.0
        : 10.0;
    return Padding(
      key: ValueKey('task-row-$idText'),
      padding: EdgeInsets.only(left: offset, right: 4),
      child: Row(
        children: [
          if (arrow)
            WinCommandButton(
              key: ValueKey('task-expand-$idText'),
              width: 20,
              height: 24,
              semanticLabel: '${_isOpen(line) ? "折叠" : "展开"}${line.name}',
              onPressed: () {
                _focus.requestFocus();
                owner._toggle(line.id);
              },
              child: WinIcon(_isOpen(line) ? .down : .right, size: 11, color: owner.muted),
            )
          else if (totals && !line.child)
            const SizedBox(width: 20),
          if (line.icon case final icon?) ...[
            if (totals) const SizedBox(width: 5),
            if (icon == 'document') const WinStockIcon(.document) else ShellIcon(icon, size: 16),
            const SizedBox(width: 7),
          ] else
            const SizedBox(width: 5),
          Expanded(
            child: Text(
              line.name,
              style: .new(
                fontSize: heading ? 16 : 13,
                lineHeight: 1.25,
                color: heading ? owner.link : owner.ink,
                maxLines: 1,
                textOverflow: .ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final rowHeight = page == .details || page == .services ? 24.0 : math.max(29.0, scaler.scale(16) * 1.25 + 6);
    final header = totals ? math.max(46.0, (scaler.scale(31) * 1.2 + 8).ceilToDouble()) : 30.0;
    return WinDetailsView(
      controller: _table,
      active: widget.active,
      highlightCurrent: false,
      cellPadding: EdgeInsets.zero,
      headerHeight: header,
      styleBuilder: (defaults) => _TaskCell.rowHighlights(defaults).copyWith(
        header: defaults.header.copyWith(
          border: Border.only(
            borderBottom: .new(borderColor: .new(owner.dark ? 0xff606060 : 0xffa8a8a8), borderWidth: totals ? 1.5 : 1),
          ),
        ),
      ),
      rowHeight: rowHeight,
      event: TableEvent(
        onCurrentChanged: (row) {
          if (row?['id'] case final id?) owner._choose(id);
        },
        onRowTap: (row) {
          // 刚点过展开箭头时主焦点仍可能在其按钮上，单击其余区域要交还表格。
          _focus.requestFocus();
          final line = row.row['line']! as _Line;
          if (line.heading) owner._toggle(line.id);
        },
        onRowDoubleTap: (row) {
          final line = row.row['line']! as _Line;
          if (!line.heading) owner._activate(line);
        },
        onRowSecondaryTap: (row, offset) {
          owner._choose(row.rowKey);
          owner._popup.currentState?.open(position: offset);
        },
        onSort: owner._sort,
        onColumnWidthsChanged: (map) {
          view.widths
            ..clear()
            ..addEntries(map.entries.map((e) => MapEntry(e.key as _Field, e.value)));
        },
      ),
    );
  }
}

/// 热力图在行背景之上，行高亮时只让出单元格的底色和分隔线。
/// 订阅行的变量而非单元格的悬停位；同一行内横移不刷新表格或重建文字。
class const _TaskCell({
  required final Color? heat,
  required final Color? border,
  required final EdgeInsets padding,
  required final Alignment alignment,
  required final Widget? child,
}) extends StatelessWidget {
  static const _highlight = Style(vars: {#_taskRowHighlight: true});

  static TableStyle rowHighlights(TableStyle defaults) => defaults.copyWith(
    row: defaults.row.merge(const Style(onHover: _highlight, onSelected: _highlight)),
  );

  @override
  Widget build(BuildContext context) {
    final highlighted = (heat != null || border != null) && Div.of(context).getVar<bool>(#_taskRowHighlight) == true;
    return Div(
      style: .new(
        width: '100%',
        height: '100%',
        padding: padding,
        alignment: alignment,
        bgColor: highlighted ? null : heat,
        border: highlighted || border == null ? null : .only(borderRight: .new(borderColor: border)),
        // 相邻行的热力底色也要共用物理边界，否则下一行会在当前行的末像素上混入黄色。
        options: const .new(physicalPixels: true, snapDecoration: true, isAntiAlias: false),
      ),
      child: child,
    );
  }
}

/// 与任务管理器状态列等大的省电标记，不依赖系统符号字体。
class _Leaf extends StatelessWidget {
  const _Leaf();
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(16), painter: const _LeafPainter());
}

class _LeafPainter extends CustomPainter {
  const _LeafPainter();
  @override
  void paint(Canvas c, Size size) {
    final pen = Paint()
      ..color = const Color(0xff15851b)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    c.drawPath(
      Path()
        ..moveTo(4, 12)
        ..cubicTo(-1, 5, 9, 5, 14, 1)
        ..cubicTo(15, 9, 12, 16, 4, 12)
        ..moveTo(2, 15)
        ..lineTo(10, 7),
      pen,
    );
  }

  @override
  bool shouldRepaint(_LeafPainter oldDelegate) => false;
}
