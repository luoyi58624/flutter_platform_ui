part of 'table.dart';

/// [Tokens.table]：共享表格中最常用的行样式；尺寸、列和网格仍用 TableStyle 设置。
@immutable
class const TableThemeData({
  /// 普通数据行。
  final Style? rowStyle,

  /// 当前行。
  final Style? currentRowStyle,

  /// 表头。
  final Style? headerStyle,
}) implements ElMergeModel<TableThemeData> {
  @override
  TableThemeData merge(TableThemeData? other) => other == null
      ? this
      : .new(
          rowStyle: rowStyle?.merge(other.rowStyle) ?? other.rowStyle,
          currentRowStyle: currentRowStyle?.merge(other.currentRowStyle) ?? other.currentRowStyle,
          headerStyle: headerStyle?.merge(other.headerStyle) ?? other.headerStyle,
        );
}

/// 底层表格：把 [controller] 的状态画成可双轴滚动的网格。
///
/// [controller] 持有数据、列与全部运行状态，[style] 决定外观与尺寸，
/// [event] 接收用户交互。上层可替换默认矢量标记并提供读屏文案。
class const Table({
  super.key,

  /// 数据、列配置、运行状态与命令。
  required final TableController controller,

  /// 表格外观与尺寸。省略时使用当前平台的表格预设。
  final TableStyle? style,

  /// 可排序但尚未排序的列提示；不传时使用当前平台默认标记。
  final Object? unsortedIcon,

  /// 内置控件的读屏文案；选择和展开动作后会附加从 1 开始的展示行号。
  final ({String selectAll, String select, String details, String ascending, String descending})? labels,

  /// 用户交互事件；程序直接调用 controller 不触发这些回调。
  final TableEvent event = const .new(),

  /// 首击确认即切换当前行并发出单击，第二次按下即发出行双击，不再等待抬起。
  /// 默认跟随平台。Windows 首击立即响应，其他端保持互斥。表头和行内控件不受影响。
  final bool? immediateTap,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  TableState createState() => Components.instance.createTableState();
}

/// 多级表头里的一个分组单元格：覆盖的显示列范围与对应的分组列，没有分组的位置 column 为 null。
typedef _GroupSpan = ({int start, int end, TableColumn? column});

/// 控制器、双轴虚拟化、列布局和事件共用，平台只处理外观、标记和操作反馈。
class TableState extends State<Table> {
  final _TableGrid _grid = _TableGrid();

  // ── 列：显示顺序为左固定、中间、右固定 ──
  List<_TableColumnPlan>? _plansSource;
  bool _rtlColumns = false;
  List<_TableColumnPlan> _plans = const [];
  int _leftCount = 0;
  int _rightCount = 0;
  _TableColumnPlan? _detailPlan;
  List<List<_GroupSpan>> _groups = const [];
  List<List<(int, int)>> _groupSpans = const [];

  // ── 样式：按皮肤与列解析一次，逐列按需缓存 ──
  TableStyle? _styleSource;

  /// 当前视口使用的完整皮肤。
  TableStyle get style => _styleSource!;

  /// 当前平台首击是否立即派发单击。
  @protected
  bool get immediateTap => widget.immediateTap ?? false;

  /// 默认标记跟随应用图标集。
  @protected
  ({Object check, Object remove, Object expand, Object ascending, Object descending}) get icons {
    final values = Components.instance.icons;
    return (
      check: values.check,
      remove: values.remove,
      expand: values.tableExpand,
      ascending: values.sortAscending,
      descending: values.sortDescending,
    );
  }

  /// 业务传入的读屏文案优先于平台默认文案。
  @protected
  ({String selectAll, String select, String details, String ascending, String descending})? get labels => widget.labels;

  /// 未排序时的标记。
  @protected
  Object? get unsortedIcon => widget.unsortedIcon;

  /// 未指定完整皮肤时按位置读取共享的行、表头外观。
  @protected
  TableStyle buildDefaultStyle() {
    final theme = StyleContext(context).getVar<TableThemeData>(Tokens.table);
    return theme == null
        ? _defaultStyle
        : _defaultStyle.copyWith(
            row: theme.rowStyle ?? _defaultStyle.row,
            currentRow: theme.currentRowStyle ?? _defaultStyle.currentRow,
            header: theme.headerStyle ?? _defaultStyle.header,
          );
  }

  /// 表格选择框的热区，与内部三态标记分离。
  @protected
  Style get checkboxStyle => style._checkboxHitStyle;

  /// 返回 null 时直接使用当前平台的 Checkbox 标记。
  @protected
  CheckboxBuilder? get checkboxBuilder =>
      (_, state) => Div(
        style: style._selectionStyle(state),
        child: switch (state) {
          false => null,
          null => icons.remove,
          true => icons.check,
        },
      );

  /// 装饰已有展开按钮，保留焦点与事件拦截。
  @protected
  Widget buildExpandButton(Div button) => button;

  /// 装饰默认排序表头，不改变列拖拽与排序动作。
  @protected
  Widget buildSortHeader(Div header) => header;

  Style _rowStyle = const Style();
  Style _expandedStyle = const Style();
  Style? _columnDivider;
  Style? _checkboxStyle;

  final Map<_TableColumnPlan, Style> _cellStyles = HashMap<_TableColumnPlan, Style>.identity();
  final Map<_TableColumnPlan, Style> _headerCellStyles = HashMap<_TableColumnPlan, Style>.identity();

  // ── 进行中的拖拽 ──
  _ColumnReorder? _reorder;
  double? _resizePointer;
  ({double base, double pointer, double floor})? _columnResize;
  ({Object key, double base, double height})? _rowResize;

  // 行版本只在单个控制器内有效。换绑后，即使行键和版本相同也不能沿用测量、焦点与延迟定位。
  int _binding = 0;
  (int, int) get _revision => (_binding, _controller._rowsRevision);
  int _revealGeneration = 0;

  TableController get _controller => widget.controller;

  TableEvent get _event => widget.event;

  @override
  void initState() {
    super.initState();
    _controller._attach(this);
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  /// 系统字体改变时不仅要重排可见行，列宽也要跟着重新计算。
  void _fontsChanged() {
    if (_controller._indexWidths.isEmpty) return;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      if (mounted) setState(_controller._indexWidths.clear);
    });
  }

  @override
  void didUpdateWidget(Table oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, _controller)) return;
    _binding++;
    _revealGeneration++;
    _clearReorder();
    oldWidget.controller._detach(this);
    _controller._attach(this);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    _controller._detach(this);
    _grid.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _resolveStyles(widget.style ?? buildDefaultStyle());
    // 控制器通知只刷新网格，不为每次选择、编辑和拖动重新计算平台皮肤。
    return ListenableBuilder(listenable: _controller, builder: (_, _) => buildTable());
  }

  /// 平台可在完整表格外安装滚动框，不替换表内视口或控制器。
  @protected
  Widget buildTable() {
    final controller = _controller;
    if (_reorder != null && _reorder!.columnRevision != controller._columnRevision) _clearReorder();
    _resolveColumns();
    final style = this.style;
    final rowHeight = _positive(style.rowHeight, 40, 'TableStyle.rowHeight');
    final hasData = controller._data.isNotEmpty;
    if (_plans.isEmpty) return _root(style, hasData ? null : _empty(style, rowHeight));

    final headerHeight = _positive(style.headerHeight ?? rowHeight, rowHeight, 'TableStyle.headerHeight');
    final minColumnWidth = _positive(style.minColumnWidth, 80, 'TableStyle.minColumnWidth');
    _resolveIndexText(style);
    _grid
      ..configure(
        [for (final plan in _plans) _columnSpec(plan, minColumnWidth)],
        leftCount: _leftCount,
        rightCount: _rightCount,
      )
      ..decorate(
        dividerColor: style.fixedDividerColor,
        dividerWidth: style.fixedDividerWidth,
        shadow: style.fixedColumnShadow,
      );

    final rows = controller._displayRows;
    final headerLines = controller.showHeader ? _groups.length + 1 : 0;
    final pinned = rows.pinned.length;
    final summary = controller.summaryBuilder != null && hasData;
    // 列按物理坐标计算，RTL 镜像由 _resolveColumns 处理，不反转滚轮两次。
    final direction = style.table.direction ?? Directionality.maybeOf(context) ?? .ltr;
    final previous = _grid.body?.revision;
    final focused = previous?.$1 == _binding && previous != _revision ? _grid.focusedRow : null;
    int focusIndex = -1;
    if (focused != null) {
      // 行内容回写通常没有改变显示序号，避免为一次编辑扫描整张表。
      final i = focused.index;
      focusIndex =
          (i < controller.data.length && controller.rowKeyOf(controller._displayRowAt(i)) == focused.value
              ? i
              : controller._displayIndexOf(focused.value)) -
          pinned;
    }
    return _root(
      style,
      Directionality(
        textDirection: .ltr,
        child: Scroll.viewport(
          overflowX: true,
          scrollbar: const NoScrollbar(),
          viewportBuilder: (context, scroll) => _TableRows(
            grid: _grid,
            scroll: scroll,
            count: rows.body.length,
            rowExtent: rowHeight,
            autoRowHeight: style.autoRowHeight,
            given: _givenExtents(pinned),
            revision: _revision,
            focusIndex: focusIndex,
            placeholder: hasData ? null : _empty(style, rowHeight),
            builder: (_, i) => _dataRow(style, rows.body[i], pinned + i, rowHeight),
          ),
          builder: (context, viewport) {
            final scroll = Scroll.of(context);
            final bar = Components.instance.scrollbarBuilder(context);
            final vertical = bar.build(context, viewport, scroll, .vertical);
            final body = bar.build(context, vertical, scroll, .horizontal);
            return Directionality(
              textDirection: direction,
              child: _TableFrame(
                grid: _grid,
                scroll: scroll,
                fill: style.height != null,
                topCount: headerLines + pinned,
                children: [
                  if (controller.showHeader) ...[
                    for (var i = 0; i < _groups.length; i++) _groupLine(style, i, headerHeight),
                    _headerLine(style, headerHeight),
                  ],
                  for (var i = 0; i < pinned; i++) _dataRow(style, rows.pinned[i], i, rowHeight),
                  KeyedSubtree(key: const ValueKey('body'), child: body),
                  if (summary) _summaryLine(style, rowHeight),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Div _root(TableStyle style, Widget? child) {
    final focusNode = _controller.focusNode;
    var root = style.border ? style.table.merge(style.frame) : style.table;
    root = root.copyWith(direction: root.direction ?? Directionality.maybeOf(context));
    if (style.height != null) root = root.merge(Style(height: style.height));
    return Div(
      focusNode: focusNode,
      event: focusNode == null ? null : Event(onKeyDown: _handleKey, onKeyRepeat: _handleKey),
      style: root,
      child: child,
    );
  }

  static double _positive(double value, double fallback, String name) {
    assert(value.isFinite && value > 0, '$name 必须是有限正数，当前为 $value。');
    return value.isFinite && value > 0 ? value : fallback;
  }

  /// 把可见叶子列排成显示顺序，并算出多级表头每一层的分组单元格。
  void _resolveColumns() {
    final source = _controller._visibleColumnPlans;
    final rtl = (style.table.direction ?? Directionality.maybeOf(context)) == .rtl;
    if (identical(_plansSource, source) && rtl == _rtlColumns) return;
    _plansSource = source;
    _rtlColumns = rtl;
    // 视口坐标从物理左侧起算；仅镜像每个固定带内部的显示顺序，不修改列键和持久化顺序。
    final ordered = rtl ? source.reversed : source;
    final left = [
      for (final plan in ordered)
        if (plan.column.fixed == TableColumnFixed.left) plan,
    ];
    final right = [
      for (final plan in ordered)
        if (plan.column.fixed == TableColumnFixed.right) plan,
    ];
    _plans = [
      ...left,
      for (final plan in ordered)
        if (plan.column.fixed == null) plan,
      ...right,
    ];
    _leftCount = left.length;
    _rightCount = right.length;
    _detailPlan = null;
    for (final plan in _plans) {
      if (plan.type == TableColumnType.expanded && plan.column.slotBuilder != null) {
        _detailPlan = plan;
        break;
      }
    }
    _cellStyles.clear();
    _headerCellStyles.clear();

    // 分组表头：同一层里相邻且属于同一个分组、同一个固定带的列合并成一个单元格。
    final paths = _controller._visibleColumnPaths;
    var depth = 0;
    for (final path in paths) {
      depth = math.max(depth, path.length - 1);
    }
    final groups = <List<_GroupSpan>>[];
    for (var level = 0; level < depth; level++) {
      final spans = <_GroupSpan>[];
      for (var column = 0; column < _plans.length; column++) {
        final path = paths[_plans[column].index];
        final group = level < path.length - 1 ? path[level] : null;
        final last = spans.isEmpty ? null : spans.last;
        if (last != null && identical(last.column, group) && _bandOf(last.start) == _bandOf(column)) {
          spans[spans.length - 1] = (start: last.start, end: column + 1, column: group);
        } else {
          spans.add((start: column, end: column + 1, column: group));
        }
      }
      groups.add(spans);
    }
    _groups = groups;
    _groupSpans = [
      for (final spans in groups) [for (final span in spans) (span.start, span.end)],
    ];
  }

  /// 显示列所在的固定带：-1 左固定，0 中间，1 右固定。
  int _bandOf(int column) => column < _leftCount ? -1 : (column >= _plans.length - _rightCount ? 1 : 0);

  _TableColumnSpec _columnSpec(_TableColumnPlan plan, double minColumnWidth) {
    // 内置列由表格统一定宽，列声明与列宽状态都不参与。
    if (plan.builtIn) {
      final width = _controller.columnWidthOf(plan.column)!;
      return _TableColumnSpec(width: width, minWidth: width);
    }
    final column = plan.column;
    return _TableColumnSpec(
      width: _controller._columnWidths[plan.key] ?? column.width,
      minWidth: column.minWidth ?? minColumnWidth,
      flex: column.flex ?? 1,
    );
  }

  /// 给定了高度的数据行：数据行下标 → 高度。没滚到的行靠它估算位置。
  Map<int, double> _givenExtents(int pinnedCount) {
    final heights = _controller._rowHeights;
    final live = _rowResize;
    if (heights.isEmpty && live == null) return const <int, double>{};
    final result = <int, double>{};
    void add(Object key, double height) {
      final index = _controller._displayIndexOf(key) - pinnedCount;
      if (index >= 0) result[index] = height;
    }

    heights.forEach(add);
    if (live != null) add(live.key, live.height);
    return result;
  }

  // ───────────────────────────────── 样式 ─────────────────────────────────

  void _resolveStyles(TableStyle style) {
    if (identical(_styleSource, style)) return;
    _styleSource = style;
    _checkboxStyle = null;
    _cellStyles.clear();
    _headerCellStyles.clear();
    // 横线开关关闭时摘掉数据行与展开详情自带的下边框，声明 rowDivider 时由它接管；
    // 竖线只在声明 columnDivider 且开关打开时叠加。
    var row = style.row;
    var expanded = style.expanded;
    if (!(style.horizontalGridLines ?? style.gridLines)) {
      row = row.copyWith(border: null);
      expanded = expanded.copyWith(border: null);
    } else if (style.rowDivider != null) {
      row = row.merge(style.rowDivider);
      expanded = expanded.merge(style.rowDivider);
    }
    _rowStyle = row;
    _expandedStyle = expanded;
    _columnDivider = (style.verticalGridLines ?? style.gridLines) ? style.columnDivider : null;
  }

  /// 单元格基础样式：几何与溢出 → 表头或数据单元格 → 竖线 → 列级表头样式。
  Style _cellStyle(_TableColumnPlan plan, {required bool header}) =>
      (header ? _headerCellStyles : _cellStyles)[plan] ??= () {
        final style = this.style;
        final align = header ? plan.headerAlign : plan.align;
        final singleLine = header || plan.column.showOverflow == true;
        // 48px 固定控件列本身已经包含留白，不能再用文本列的 padding 挤窄热区。
        final control = plan.type == TableColumnType.checkbox || plan.type == TableColumnType.expanded;
        final base = Style(
          userSelect: header && plan.column.sort ? .none : null,
          padding: control ? EdgeInsets.zero : style.cellPadding,
          alignment: _alignmentOf(align),
          textAlign: align,
          minHeight: !header && style.autoRowHeight ? style.rowHeight : null,
          textOverflow: singleLine ? TextOverflow.ellipsis : null,
          maxLines: singleLine ? 1 : null,
        ).merge(header ? style.headerCell : style.cell).merge(_columnDivider);
        return header ? base.merge(plan.column.headerStyle) : base;
      }();

  static AlignmentGeometry _alignmentOf(TextAlign? align) => switch (align) {
    TextAlign.center => Alignment.center,
    TextAlign.left => Alignment.centerLeft,
    TextAlign.right => Alignment.centerRight,
    TextAlign.end => AlignmentDirectional.centerEnd,
    _ => AlignmentDirectional.centerStart,
  };

  /// 解析序号列的文字环境。
  ///
  /// 单元格文字走级联：祖先 → 表格根 → 行 → 单元格。这里按同一顺序叠出等价样式，
  /// 量出来的字宽才和实际绘制一致，末位序号不会折行。祖先部分取已提交的级联结果，
  /// 没有 Div 祖先时回落到文本初值。
  void _resolveIndexText(TableStyle style) {
    if (!_plans.any((plan) => plan.type == TableColumnType.index)) return;
    final next = (
      style: (Div.maybeOf(context)?.textStyle ?? Style.toTextStyle(null))
          .merge(Style.toTextStyle(style.table))
          .merge(Style.toTextStyle(style.row))
          .merge(Style.toTextStyle(style.cell)),
      scaler: MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling,
      direction: Directionality.maybeOf(context) ?? TextDirection.ltr,
      locale: Localizations.maybeLocaleOf(context),
    );
    final controller = _controller;
    controller._indexPadding = style.cellHorizontalPadding;
    if (next == controller._indexText) return;
    controller._indexText = next;
    controller._indexWidths.clear();
  }

  // ───────────────────────────────── 表头 ─────────────────────────────────

  Widget _headerLine(TableStyle style, double height) => Div(
    style: style.header,
    child: _TableLine(
      grid: _grid,
      height: height,
      count: _plans.length,
      builder: (_, column) => _headerCell(style, _plans[column], column),
    ),
  );

  Widget _groupLine(TableStyle style, int level, double height) => Div(
    style: style.groupHeader,
    child: _TableLine(
      grid: _grid,
      height: height,
      count: _groups[level].length,
      spans: _groupSpans[level],
      builder: (_, cell) => _groupCell(style, _groups[level][cell]),
    ),
  );

  Widget _groupCell(TableStyle style, _GroupSpan span) {
    final controller = _controller;
    final column = span.column;
    final align = column?.headerAlign ?? column?.align ?? TextAlign.center;
    var cellStyle = Style(
      padding: style.cellPadding,
      alignment: _alignmentOf(align),
      textAlign: align,
      textOverflow: TextOverflow.ellipsis,
      maxLines: 1,
    ).merge(style.cell).merge(_columnDivider).merge(column?.headerStyle);
    final key = ValueKey<int>(span.start);
    if (column == null) return Div(key: key, style: cellStyle);
    final reorder = _reorder;
    if (reorder != null && reorder.sourceTopLevel == controller._topLevelIndices.byGroup[column]) {
      cellStyle = style.draggingHeaderCell.merge(cellStyle);
    }
    final header = TableHeaderCell(
      controller: controller,
      column: column,
      columnKey: controller.columnKeyOf(column, -1),
      columnIndex: -1,
    );
    final content = column.headerBuilder?.call(context, header) ?? column.title;
    final defaultCell = Div(style: cellStyle, child: content);
    final builder = controller.headerCellBuilder;
    return KeyedSubtree(
      key: key,
      child: builder == null
          ? defaultCell
          : builder(
              context,
              TableHeaderCellScope(
                header: header,
                content: content is Widget ? content : Div(child: content),
                defaultCell: defaultCell,
                sortable: false,
                sorted: false,
                ascending: null,
                toggleSort: null,
                sort: null,
                clearSort: null,
                isGroup: true,
                columnSpan: span.end - span.start,
              ),
            ),
    );
  }

  /// 表头内容：列级 headerBuilder 优先，其次是内置列的默认表头，最后是 title。
  Object? _headerContent(TableStyle style, _TableColumnPlan plan) {
    final controller = _controller;
    final column = plan.column;
    final builder = column.headerBuilder;
    if (builder != null) return builder(context, plan.headerOf(controller));
    if (plan.type == TableColumnType.index) return column.title ?? '#';
    if (plan.type != TableColumnType.checkbox) return column.title;
    final state = controller.selectionState(where: column.selectable);
    return _tableCheckbox(
      label: labels?.selectAll,
      checked: state == TableSelectionState.all,
      indeterminate: state == TableSelectionState.partial,
      disabled: !controller.hasSelectableRows(where: column.selectable),
      onPressed: () {
        controller.toggleAllSelection(where: column.selectable);
        _event.onSelectionChanged?.call(TableSelectionChange(controller: controller));
      },
    );
  }

  Widget _headerCell(TableStyle style, _TableColumnPlan plan, int visual) {
    final controller = _controller;
    final column = plan.column;
    final content = _headerContent(style, plan);
    final sort = controller.sortState;
    final sorted = sort?.columnKey == plan.key;
    final ascending = sorted ? sort!.ascending : null;
    final reorderEvent = controller.columnReorderable ? _reorderEvent(plan) : null;
    final child = content ?? const Div(style: .new(width: 0, height: 0));
    var cellStyle = _cellStyle(plan, header: true);
    if (column.sort) cellStyle = style._sortableHeaderStyle(cellStyle, draggable: reorderEvent != null);
    final reorder = _reorder;
    if (reorderEvent != null &&
        reorder != null &&
        reorder.sourceTopLevel == controller._topLevelIndices.byKey[plan.key]) {
      cellStyle = style.draggingHeaderCell.merge(cellStyle);
    }

    void toggleSort() => _toggleSort(plan);
    final cellView = column.sort
        ? Div(
            style: cellStyle,
            event: _tableCellEvent(toggleSort, stopRowTap: false).merge(reorderEvent),
            semantics: .new(
              container: true,
              mergeDescendants: true,
              button: true,
              header: true,
              enabled: true,
              value: switch (ascending) {
                true => labels?.ascending,
                false => labels?.descending,
                null => null,
              },
              onTap: toggleSort,
            ),
            child: _sortableContent(style, child, plan.headerAlign, ascending),
          )
        : Div(style: cellStyle, event: reorderEvent, child: child);
    final defaultCell = column.sort ? buildSortHeader(cellView) : cellView;
    final builder = controller.headerCellBuilder;
    Widget cell = builder == null
        ? defaultCell
        : builder(
            context,
            TableHeaderCellScope(
              header: plan.headerOf(controller),
              content: content is Widget ? content : Div(child: content),
              defaultCell: defaultCell,
              sortable: column.sort,
              sorted: sorted,
              ascending: ascending,
              toggleSort: column.sort ? toggleSort : null,
              sort: column.sort ? (value) => _setSort(plan.key, value) : null,
              clearSort: sorted && !controller.sortRequired ? _clearSort : null,
            ),
          );
    if (!plan.builtIn && (column.resizable ?? style.columnResizable)) {
      cell = Stack(
        fit: StackFit.passthrough,
        children: [
          cell,
          Positioned(
            top: 0,
            right: 0,
            bottom: 0,
            width: _positive(style.resizeHitSize, 8, 'TableStyle.resizeHitSize'),
            child: _columnResizeHandle(style, plan, visual),
          ),
        ],
      );
    }
    return KeyedSubtree(key: ValueKey<Object>(plan.key), child: cell);
  }

  // ───────────────────────────────── 数据行 ─────────────────────────────────

  Widget _dataRow(TableStyle style, TableRow row, int rowIndex, double rowHeight) {
    final controller = _controller;
    final key = controller.rowKeyOf(row);
    final rowContext = TableRowContext(controller: controller, row: row, rowKey: key, rowIndex: rowIndex);
    var rowStyle = _rowStyle;
    if (style.stripe && rowIndex.isOdd) rowStyle = rowStyle.merge(style.stripeRow);
    if (style.highlightCurrentRow && controller.currentRowKey == key) rowStyle = rowStyle.merge(style.currentRow);
    rowStyle = rowStyle.merge(controller.rowStyleBuilder?.call(rowContext));

    final resizing = _rowResize;
    final height =
        (resizing != null && resizing.key == key ? resizing.height : null) ??
        controller._rowHeights[key] ??
        (style.autoRowHeight ? null : rowHeight);
    Widget line = _TableLine(
      grid: _grid,
      height: height,
      minHeight: rowHeight,
      count: _plans.length,
      builder: (_, column) => _dataCell(style, rowContext, _plans[column]),
    );
    if (controller.rowResizable) {
      line = Stack(
        fit: StackFit.passthrough,
        children: [
          line,
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: math.min(style.resizeHitSize, height ?? rowHeight),
            child: _rowResizeHandle(style, key),
          ),
        ],
      );
    }
    final itemKey = _RowKey(_grid, key, rowIndex);
    final detailPlan = _detailPlan;
    final expanded = detailPlan != null && controller.isExpanded(row);
    final rowDiv = Div(
      // 钉住或解钉时，编辑器的浮层遍历锚点仍归同一行，不能与新旧父节点分别合并。
      semantics: const Semantics(container: true, explicitChildNodes: true),
      selected: controller._selectedRowKeys.contains(key),
      style: rowStyle,
      event: _rowEvent(rowContext),
      child: line,
    );
    // 保持行外壳不随详情开关变化，避免正文的编辑状态与焦点被重新挂载。
    // 展开详情与行等宽，行内横向滚动时它留在原位。
    return Column(
      key: itemKey,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        rowDiv,
        if (expanded)
          Div(
            style: _expandedStyle,
            child: detailPlan.column.slotBuilder!(context, detailPlan.cellOf(controller, row, key, rowIndex)),
          ),
      ],
    );
  }

  Widget _dataCell(TableStyle style, TableRowContext row, _TableColumnPlan plan) {
    final cell = plan.cellOf(_controller, row.row, row.rowKey, row.rowIndex);
    var cellStyle = _cellStyle(plan, header: false);
    final extension = plan.column.cellStyleBuilder?.call(cell);
    if (extension != null) cellStyle = cellStyle.merge(extension);
    final onCellTap = _event.onCellTap;
    return Div(
      key: ValueKey<Object>(plan.key),
      style: cellStyle,
      event: onCellTap == null ? null : Event(onTap: (_) => onCellTap(cell)),
      child: _cellContent(style, plan, row, cell, cellStyle),
    );
  }

  /// 单元格内容：slotBuilder 接管普通列与序号列，其次是内置列的控件，最后是 formatter 或原始值。
  Object? _cellContent(TableStyle style, _TableColumnPlan plan, TableRowContext row, TableCell cell, Style cellStyle) {
    final controller = _controller;
    final column = plan.column;
    final slot = column.slotBuilder;
    // 展开列的 slotBuilder 构建的是行详情，单元格里仍是内置箭头。
    if (slot != null && plan.type != TableColumnType.expanded) return slot(context, cell);
    switch (plan.type) {
      case TableColumnType.index:
        var text = controller._indexText;
        var width = controller._indexWidthOf(column.index);
        // 常规行直接用整列的结果。仅有独立字号等排版差异的单元格才需重测。
        if (column.cellStyleBuilder != null) {
          final custom = text.style.merge(Style.toTextStyle(cellStyle));
          final relayout = text.style.compareTo(custom) == .layout;
          text = (style: custom, scaler: text.scaler, direction: text.direction, locale: text.locale);
          if (relayout) width = _OrdinalGutter.measureWidth(text, column.index, controller._data.length);
        }
        return _OrdinalGutter(column.index + cell.rowIndex, width, text, column.indexTextAlign);
      case TableColumnType.checkbox:
        return _tableCheckbox(
          label: labels == null ? null : '${labels!.select} ${cell.rowIndex + 1}',
          checked: controller.isSelected(cell.row),
          indeterminate: false,
          disabled: !controller.isSelectable(cell.row, column),
          onPressed: () {
            controller.toggleSelection(cell.row);
            _event.onSelectionChanged?.call(
              TableSelectionChange(controller: controller, row: row, selected: controller.isSelected(cell.row)),
            );
          },
        );
      case TableColumnType.expanded:
        final expanded = controller.isExpanded(cell.row);
        return _tableExpandArrow(
          context,
          style.expand,
          label: labels == null ? null : '${labels!.details} ${cell.rowIndex + 1}',
          expanded: expanded,
          disabled: !(column.expandable?.call(cell.row) ?? true),
          onPressed: () {
            controller.toggleExpansion(cell.row);
            _event.onExpansionChanged?.call(cell.row, controller.isExpanded(cell.row));
          },
        );
    }
    final formatter = column.formatter;
    return formatter == null ? cell.value : formatter(cell.value, cell);
  }

  Widget _summaryLine(TableStyle style, double height) {
    final controller = _controller;
    final builder = controller.summaryBuilder!;
    return Div(
      style: style.summary,
      child: _TableLine(
        grid: _grid,
        height: height,
        count: _plans.length,
        builder: (_, column) {
          final plan = _plans[column];
          return Div(
            key: ValueKey<Object>(plan.key),
            style: _cellStyle(plan, header: false),
            child: builder(
              context,
              TableSummaryCell(
                controller: controller,
                column: plan.column,
                columnKey: plan.key,
                columnIndex: plan.index,
                data: controller.data,
              ),
            ),
          );
        },
      ),
    );
  }

  /// 空态：内容只有 controller.emptyBuilder 一个入口，外观由 style.empty / emptyHeight 决定。
  Widget _empty(TableStyle style, double rowHeight) => Div(
    style: style.empty.copyWith(
      width: style.empty.width ?? '100%',
      height: style.empty.height ?? style.emptyHeight ?? rowHeight * 2,
    ),
    child: _controller.emptyBuilder?.call(context, _controller),
  );

  // ───────────────────────────────── 行交互 ─────────────────────────────────

  /// 行事件；没有声明任何行回调、也没有键盘焦点时数据行不拦截点击。
  Event? _rowEvent(TableRowContext row) {
    final event = _event;
    final tap = _controller.focusNode != null || event.onCurrentChanged != null || event.onRowTap != null;
    final onDoubleTap = event.onRowDoubleTap;
    final onSecondaryTap = event.onRowSecondaryTap;
    if (!tap && onDoubleTap == null && onSecondaryTap == null) return null;
    final immediate = immediateTap && onDoubleTap != null;
    // 桌面打开行后可能替换整个列表，不能让这次按下继续起拖或在新内容上补发单击。
    final activate = onDoubleTap == null
        ? null
        : (TapEventDetails details) {
            details.stopPropagation();
            if (immediate && !details.eagerGesture(cancelSelfTap: true)) return;
            _controller.currentRow = row.row;
            onDoubleTap(row);
          };
    return .new(
      config: immediate ? const .new(ignoreDoubleTapDelay: true) : null,
      onTap: !tap
          ? null
          : (details) {
              _selectCurrent(row.row);
              event.onRowTap?.call(row);
              details.stopPropagation();
            },
      // 双击与右键在派发回调前先把该行设为当前行，但不派发 onCurrentChanged。
      onDoubleTapDown: immediate ? activate : null,
      onDoubleTap: immediate ? null : activate,
      onSecondaryTap: onSecondaryTap == null
          ? null
          : (details) {
              _controller.currentRow = row.row;
              onSecondaryTap(row, details.globalPosition);
              details.stopPropagation();
            },
    );
  }

  void _selectCurrent(TableRow row) {
    if (_controller.currentRowKey == _controller.rowKeyOf(row)) return;
    _controller.currentRow = row;
    _event.onCurrentChanged?.call(row);
  }

  /// 方向键、Home / End、翻页键按展示顺序移动当前行，并把它滚进视口。
  void _handleKey(KeyEventDetails details) {
    // 行内输入框的光标、组字和选择键属于编辑器；它们即使冒泡也不是行导航。
    if (!details.hasPrimaryFocus) return;
    final key = details.logicalKey;
    final controller = _controller;
    final rows = controller._displayRows;
    final count = rows.pinned.length + rows.body.length;
    if (count == 0) return;
    final currentKey = controller.currentRowKey;
    final current = currentKey == null ? -1 : controller._displayIndexOf(currentKey);
    final page = _grid.body?.pageStep ?? 1;
    final last = count - 1;
    final int next;
    if (key == LogicalKeyboardKey.arrowDown) {
      next = current < 0 ? 0 : math.min(last, current + 1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      next = current < 0 ? last : math.max(0, current - 1);
    } else if (key == LogicalKeyboardKey.home) {
      next = 0;
    } else if (key == LogicalKeyboardKey.end) {
      next = last;
    } else if (key == LogicalKeyboardKey.pageDown) {
      next = current < 0 ? 0 : math.min(last, current + page);
    } else if (key == LogicalKeyboardKey.pageUp) {
      next = current < 0 ? last : math.max(0, current - page);
    } else {
      return;
    }
    final row = controller._displayRowAt(next);
    _selectCurrent(row);
    unawaited(_scrollToRow(controller.rowKeyOf(row), nearest: true));
    details
      ..preventDefault()
      ..stopPropagation();
  }

  /// 把指定行滚进视口：命令式定位对齐到顶部，键盘移动只走最短距离。
  ///
  /// 数据刚变、视口还没按新数据布局时等到本帧结束再定位。
  Future<bool> _scrollToRow(Object rowKey, {bool nearest = false}) async {
    final generation = ++_revealGeneration;
    if (_grid.body?.revision != _revision) {
      await SchedulerBinding.instance.endOfFrame;
      if (!mounted || generation != _revealGeneration) return false;
    }
    final controller = _controller;
    final index = controller._displayIndexOf(rowKey);
    if (index < 0) return false;
    final pinned = controller._displayRows.pinned.length;
    // 固定行始终可见。
    return index < pinned || (_grid.body?.reveal(index - pinned, nearest: nearest) ?? false);
  }

  /// 数据刷新换了当前行之后，等新数据布局完再把它滚进视口。
  void _revealCurrentRowAfterFrame() {
    final generation = ++_revealGeneration;
    final rowKey = _controller.currentRowKey;
    if (rowKey == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || generation != _revealGeneration || _controller.currentRowKey != rowKey) return;
      // 刷新可能同时移除了旧的当前行。修复高亮不能把仍在编辑的另一行滚出视口。
      if (_grid.focusedRow != null) return;
      unawaited(_scrollToRow(rowKey, nearest: true));
    });
  }

  // ───────────────────────────────── 排序 ─────────────────────────────────

  void _setSort(Object columnKey, bool ascending) {
    _controller.sort(columnKey, ascending: ascending);
    _event.onSort?.call(TableSort(columnKey: columnKey, ascending: ascending));
  }

  /// 表头点击的三态循环：未排序 → 列初始方向 → 反向 → 清除。
  /// sortRequired 为 true 时第三态不回未排序，只在升序与降序之间切换。
  void _toggleSort(_TableColumnPlan plan) {
    final current = _controller.sortState;
    final initial = plan.column.initialSortAscending;
    if (current == null || current.columnKey != plan.key) return _setSort(plan.key, initial);
    if (current.ascending == initial) return _setSort(plan.key, !initial);
    if (_controller.sortRequired) return _setSort(plan.key, initial);
    _clearSort();
  }

  void _clearSort() {
    if (_controller.sortRequired) return;
    _controller.clearSort();
    _event.onClearSort?.call();
  }

  // ───────────────────────────────── 调整尺寸 ─────────────────────────────────

  Widget _columnResizeHandle(TableStyle style, _TableColumnPlan plan, int visual) => Div(
    style: style.resize,
    semantics: .new(),
    event: Event(
      // 行列边界都很窄，第一次移动就可能离开手柄，不能等到越过拖动阈值。
      onPointerDown: (e) => e.lockMouseDrag(),
      onTapDown: (event) {
        _resizePointer = event.globalPosition.dx;
        event.stopPropagation();
      },
      onTap: (event) => event.stopPropagation(),
      onHorizontalDragStart: (event) {
        if (!event.eagerGesture(cancelSelfTap: true)) return;
        event.stopPropagation();
        _columnResize = (
          base: _grid.beginResize(visual),
          // 位移从按下的位置算起，拖动识别前移动的那一段也计入。
          pointer: _resizePointer ?? event.globalPosition.dx,
          floor: plan.column.minWidth ?? 40,
        );
      },
      onHorizontalDragUpdate: (event) {
        final resize = _columnResize;
        if (resize == null) return;
        _grid.resize(visual, math.max(resize.floor, resize.base + event.globalPosition.dx - resize.pointer));
      },
      onHorizontalDragEnd: (_) => _endColumnResize(commit: true),
      onHorizontalDragCancel: (_) => _endColumnResize(commit: false),
    ),
  );

  /// 列宽只在拖拽结束时提交到 controller，key 是稳定的列身份。
  void _endColumnResize({required bool commit}) {
    _columnResize = null;
    _resizePointer = null;
    final live = Map<int, double>.of(_grid.liveWidths);
    if (!commit || live.isEmpty) return _grid.endResize();
    final widths = <Object, double>{
      ..._controller._columnWidths,
      for (final entry in live.entries)
        if (entry.key < _plans.length && !_plans[entry.key].builtIn) _plans[entry.key].key: entry.value,
    };
    // 提交后列配置随之变化，过程中的列宽在下一次构建时一并清掉，中间不会闪回旧宽度。
    _controller.columnWidths = widths;
    _grid.endResize();
    _event.onColumnWidthsChanged?.call(Map<Object, double>.unmodifiable(widths));
  }

  Widget _rowResizeHandle(TableStyle style, Object rowKey) => Builder(
    builder: (handle) => Div(
      style: style.rowResize,
      semantics: .new(),
      event: Event(
        onPointerDown: (e) => e.lockMouseDrag(),
        onTapDown: (event) => event.stopPropagation(),
        onTap: (event) => event.stopPropagation(),
        onVerticalDragStart: (event) {
          if (!event.eagerGesture(cancelSelfTap: true)) return;
          // 手柄叠在行线上，所在的层叠容器与行等高。
          final base = handle.findAncestorRenderObjectOfType<RenderBox>()?.size.height;
          if (base != null) _rowResize = (key: rowKey, base: base, height: base);
        },
        onVerticalDragUpdate: (event) {
          final resize = _rowResize;
          if (resize == null) return;
          final height = math.max(20.0, resize.base + event.dragOffset.dy);
          setState(() => _rowResize = (key: rowKey, base: resize.base, height: height));
        },
        onVerticalDragEnd: (_) {
          final resize = _rowResize;
          if (resize == null) return;
          _rowResize = null;
          _controller.setRowHeight(rowKey, resize.height);
          setState(() {});
          _event.onRowHeightsChanged?.call(Map<Object, double>.unmodifiable(_controller.rowHeights));
        },
        onVerticalDragCancel: (_) => setState(() => _rowResize = null),
      ),
    ),
  );

  // ───────────────────────────────── 表头换序 ─────────────────────────────────

  Event _reorderEvent(_TableColumnPlan plan) => Event(
    onHorizontalDragStart: (event) {
      final session = _beginReorder(plan, event.globalPosition.dx);
      if (session == null) return;
      if (!event.eagerGesture(cancelSelfTap: true)) return;
      _grid.beginReorder(session.start, session.end);
      setState(() => _reorder = session);
      _updateReorder(event.globalPosition.dx);
    },
    onHorizontalDragUpdate: (event) => _updateReorder(event.globalPosition.dx),
    onHorizontalDragEnd: (event) {
      final session = _reorder;
      if (session == null) return;
      _updateReorder(event.globalPosition.dx);
      final moved = session.target.topLevel != session.sourceTopLevel;
      void finish() => _finishReorder(session, commit: moved);
      moved ? _grid.settleReorder(finish) : _grid.cancelReorder(finish);
    },
    onHorizontalDragCancel: (_) {
      final session = _reorder;
      if (session != null) _grid.cancelReorder(() => _finishReorder(session, commit: false));
    },
  );

  /// 建立换序会话：拖动的是源列所属的顶层列或分组，落点只能是同一固定带里的其他顶层列或分组。
  _ColumnReorder? _beginReorder(_TableColumnPlan source, double pointer) {
    final controller = _controller;
    final byKey = controller._topLevelIndices.byKey;
    final sourceTopLevel = byKey[source.key];
    if (sourceTopLevel == null) return null;
    final sourceBand = _bandOf(_plans.indexOf(source));
    // 每个顶层列或分组覆盖的显示列范围；叶子列分散在多个固定带里的分组不参与换序。
    final ranges = <int, (int, int)>{};
    final split = <int>{};
    for (var column = 0; column < _plans.length; column++) {
      final topLevel = byKey[_plans[column].key];
      if (topLevel == null) continue;
      final range = ranges[topLevel];
      if (range == null) {
        ranges[topLevel] = (column, column + 1);
      } else if (range.$2 == column && _bandOf(range.$1) == _bandOf(column)) {
        ranges[topLevel] = (range.$1, column + 1);
      } else {
        split.add(topLevel);
      }
    }
    final targets = [
      for (final entry in ranges.entries)
        if (!split.contains(entry.key) && _bandOf(entry.value.$1) == sourceBand)
          (topLevel: entry.key, start: entry.value.$1, end: entry.value.$2),
    ]..sort((a, b) => a.start.compareTo(b.start));
    final origin = targets.where((target) => target.topLevel == sourceTopLevel).firstOrNull;
    if (origin == null || targets.length < 2) return null;
    return _ColumnReorder(
      sourceKey: controller._topLevelColumnKeyOf(controller._columns[sourceTopLevel], sourceTopLevel),
      sourceTopLevel: sourceTopLevel,
      start: origin.start,
      end: origin.end,
      pointer: pointer,
      minShift: _grid.contentX(targets.first.start) - _grid.contentX(origin.start),
      maxShift: _grid.contentX(targets.last.end) - _grid.contentX(origin.end),
      targets: targets,
      columnRevision: controller._columnRevision,
    );
  }

  /// 拖动的列组跟手，落点取中心离它最近的那个顶层列或分组。
  void _updateReorder(double pointer) {
    final session = _reorder;
    if (session == null) return;
    final shift = (pointer - session.pointer).clamp(session.minShift, session.maxShift);
    final center = (_grid.contentX(session.start) + _grid.contentX(session.end)) / 2 + shift;
    var target = session.targets.first;
    var nearest = double.infinity;
    for (final candidate in session.targets) {
      final distance = ((_grid.contentX(candidate.start) + _grid.contentX(candidate.end)) / 2 - center).abs();
      if (distance < nearest) {
        nearest = distance;
        target = candidate;
      }
    }
    session.target = target;
    _grid.updateReorder(shift: shift, targetStart: target.start, targetEnd: target.end);
  }

  void _finishReorder(_ColumnReorder session, {required bool commit}) {
    if (!identical(_reorder, session)) return;
    _clearReorder();
    final moved = commit && _controller.moveColumnTo(session.sourceKey, session.target.topLevel);
    if (moved) {
      _event.onColumnOrderChanged?.call(_controller.columnOrderKeys);
    } else if (mounted) {
      setState(() {});
    }
  }

  void _clearReorder() {
    _reorder = null;
    _grid.clearReorder();
  }
}

/// 换序的落点：一个顶层列或分组及其覆盖的显示列范围。
typedef _ReorderTarget = ({int topLevel, int start, int end});

/// 一次表头换序拖拽。
class _ColumnReorder({
  /// 被拖动的顶层列或分组的身份与下标。
  required final Object sourceKey,
  required final int sourceTopLevel,

  /// 被拖动的显示列范围。
  required final int start,
  required final int end,

  /// 拖动开始时的指针位置。
  required final double pointer,

  /// 跟手位移的范围，保证拖动的列组不离开所在的固定带。
  required final double minShift,
  required final double maxShift,
  required final List<_ReorderTarget> targets,

  /// 开始拖动时的列配置版本。
  required final int columnRevision,
}) {
  this : target = targets.firstWhere((target) => target.topLevel == sourceTopLevel);

  _ReorderTarget target;
}
