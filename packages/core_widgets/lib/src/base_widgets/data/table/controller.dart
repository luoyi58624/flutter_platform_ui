// ignore_for_file: prefer_initializing_formals

part of 'table.dart';

/// 展示顺序：固定行在前且不参与排序，其余数据行按当前排序排列。
typedef _TableDisplay = ({List<TableRow> pinned, List<TableRow> body});

/// 表格数据、列配置、运行状态与命令的唯一宿主。
///
/// Table 只负责把这里的状态画出来；除外观（TableStyle）和用户事件（TableEvent）以外，
/// 表格的一切配置都在本控制器上。
class TableController extends ChangeNotifier {
  /// 创建控制器；所有配置都可在创建后通过 setter 或 [update] 替换。
  TableController({
    String? id,
    bool cacheEnabled = false,
    Iterable<TableRow> data = const [],
    Iterable<TableColumn> columns = const [],
    String? rowKey,
    Map<Object, double> columnWidths = const {},
    Map<Object, double> rowHeights = const {},
    bool showHeader = true,
    TableEmptyBuilder? emptyBuilder,
    Iterable<Object> pinnedRowKeys = const [],
    TableSummaryCellBuilder? summaryBuilder,
    TableRowStyleBuilder? rowStyleBuilder,
    TableHeaderCellBuilder? headerCellBuilder,
    bool rowResizable = false,
    bool columnReorderable = false,
    bool localSort = true,
    bool sortRequired = false,
    FocusNode? focusNode,
  }) : _id = _normalizeTableId(id),
       _cacheEnabled = cacheEnabled,
       _data = _freezeData(data),
       _columns = _copyColumns(columns),
       _rowKey = rowKey,
       _columnWidths = _copyExtents(columnWidths, 'columnWidths'),
       _rowHeights = _copyExtents(rowHeights, 'rowHeights'),
       _showHeader = showHeader,
       _emptyBuilder = emptyBuilder,
       _pinnedRowKeys = Set<Object>.of(pinnedRowKeys),
       _summaryBuilder = summaryBuilder,
       _rowStyleBuilder = rowStyleBuilder,
       _headerCellBuilder = headerCellBuilder,
       _rowResizable = rowResizable,
       _columnReorderable = columnReorderable,
       _localSort = localSort,
       _sortRequired = sortRequired,
       _focusNode = focusNode {
    _rowKeyReader = _rowKey == null ? null : _TablePathReader(_rowKey!);
    _validateRows(_data, rowKey: _rowKey, reader: _rowKeyReader);
    _rebuildColumnPlans();
    _restoreCachedConfiguration();
    _scheduleCacheReadyRestore();
  }

  String? _id;
  bool _cacheEnabled;
  int _cacheReadyGeneration = 0;
  bool _usesStorage = false;
  List<TableRow> _data;
  List<TableColumn> _columns;
  String? _rowKey;
  Object? _sortColumnKey;
  bool? _sortAscending;
  final Set<Object> _selectedRowKeys = <Object>{};
  Object? _currentRowKey;
  final Set<Object> _expandedRowKeys = <Object>{};
  Map<Object, double> _columnWidths;
  Map<Object, double> _rowHeights;
  bool _showHeader;
  TableEmptyBuilder? _emptyBuilder;
  final Set<Object> _pinnedRowKeys;
  TableSummaryCellBuilder? _summaryBuilder;
  TableRowStyleBuilder? _rowStyleBuilder;
  TableHeaderCellBuilder? _headerCellBuilder;
  bool _rowResizable;
  bool _columnReorderable;
  bool _localSort;
  bool _sortRequired;
  FocusNode? _focusNode;

  late _TablePathReader? _rowKeyReader;
  Map<Object, TableRow>? _rowsByKey;
  List<TableRow>? _selectedRowsCache;
  final Map<TableRowPredicate?, _TableSelectionAggregate> _selectionAggregates =
      HashMap<TableRowPredicate?, _TableSelectionAggregate>.identity();
  late List<TableColumn> _visibleColumns;
  late List<List<TableColumn>> _visibleColumnPaths;
  late List<_TableColumnPlan> _visibleColumnPlans;
  late Map<TableColumn, _TableColumnPlan> _plansByColumn;
  ({Map<Object, int> byKey, Map<TableColumn, int> byGroup})? _reorderIndex;
  _TableDisplay? _display;
  Map<Object, int>? _displayIndex;
  ({List<TableRow> rows, _TableColumnPlan plan, _TableSortOrders orders})? _sortCache;

  /// 列配置每变化一次递增，进行中的表头换序据此作废。
  int _columnRevision = 0;

  /// 展示行与下标的对应关系每变化一次递增，视口据此丢弃实测行高。
  int _rowsRevision = 0;

  int _batchDepth = 0;
  bool _batchChanged = false;
  _TableViewState? _view;

  /// [update] 期间合并通知，结束时只通知一次。
  @override
  void notifyListeners() {
    if (_batchDepth > 0) {
      _batchChanged = true;
      return;
    }
    super.notifyListeners();
  }

  /// 表格稳定身份；启用配置缓存后用它隔离不同表格的持久化状态。
  String? get id => _id;

  /// 动态替换表格身份；旧身份的缓存会先被清除，再尝试恢复新身份已有配置。
  set id(String? value) {
    final next = _normalizeTableId(value);
    if (_id == next) return;
    final previous = _id;
    if (previous != null) _TableCacheBackend.remove(_cacheStorageKey(previous));
    _id = next;
    _cacheReadyGeneration++;
    final restored = _cacheEnabled && next != null && _restoreCachedConfiguration();
    if (_cacheEnabled && next != null && !restored) _persistCachedConfiguration();
    _scheduleCacheReadyRestore();
    notifyListeners();
  }

  /// 是否按稳定的 [id] 持久化列显隐、排序、显示顺序与列宽。修改开关会清除当前身份的旧配置。
  /// 最后一个使用者销毁后关闭存储，重新打开时异步恢复。存储不可用时只保留最近 64 张表的修改。
  bool get cacheEnabled => _cacheEnabled;

  /// 动态开启或关闭配置缓存；切换前先删除当前身份的旧快照。
  set cacheEnabled(bool value) {
    if (_cacheEnabled == value) return;
    final currentId = _id;
    if (currentId != null) _TableCacheBackend.remove(_cacheStorageKey(currentId));
    _cacheEnabled = value;
    _cacheReadyGeneration++;
    if (value && currentId != null) _persistCachedConfiguration();
    _scheduleCacheReadyRestore();
    notifyListeners();
  }

  /// 清除当前 [id] 对应的持久化配置，不改变正在使用的表格状态。
  void clearCachedConfiguration() {
    final currentId = _id;
    if (currentId == null) return;
    _TableCacheBackend.remove(_cacheStorageKey(currentId));
  }

  /// 当前数据的不可变视图；传入的 List 只包裹不复制，调用方应把它视为只读快照。
  List<TableRow> get data => _data;

  /// 替换完整数据，不隐式清除排序、选择与展开状态；List 只包裹不复制。
  ///
  /// 当前行不在新数据里时，改为指向它原先展示位置上的那一行。
  set data(Iterable<TableRow> value) {
    final next = _freezeData(value);
    if (listEquals(_data, next)) return;
    _validateRows(next, rowKey: _rowKey, reader: _rowKeyReader);
    final currentKey = _currentRowKey;
    final previousIndex = currentKey == null ? -1 : _displayIndexOf(currentKey);
    _data = next;
    _invalidateRows();
    var repaired = false;
    if (currentKey != null && !next.any((row) => rowKeyOf(row) == currentKey)) {
      final rows = _displayRows;
      final count = rows.pinned.length + rows.body.length;
      _currentRowKey = count == 0 ? null : rowKeyOf(_displayRowAt(previousIndex.clamp(0, count - 1)));
      repaired = true;
    }
    notifyListeners();
    if (repaired) _view?._revealCurrentRowAfterFrame();
  }

  /// 展示顺序的缓存；数据、固定行、排序或列配置变化后重新计算。
  _TableDisplay get _displayRows => _display ??= _projectRows();

  _TableDisplay _projectRows() {
    if (_pinnedRowKeys.isEmpty) return (pinned: const [], body: _sorted(_data));
    final pinned = <TableRow>[];
    final body = <TableRow>[];
    for (final row in _data) {
      (_pinnedRowKeys.contains(rowKeyOf(row)) ? pinned : body).add(row);
    }
    return (pinned: List.unmodifiable(pinned), body: _sorted(List.unmodifiable(body)));
  }

  /// 当前生效的本地排序列；未排序、关闭本地排序或排序列不可见时为 null。
  _TableColumnPlan? get _sortPlan {
    final key = _localSort ? _sortColumnKey : null;
    if (key == null || _sortAscending == null) return null;
    for (final plan in _visibleColumnPlans) {
      if (plan.key == key) return plan;
    }
    return null;
  }

  /// 按当前排序返回 [rows] 的展示顺序；同一份数据切换方向时复用上一次排序的结果。
  List<TableRow> _sorted(List<TableRow> rows) {
    final plan = _sortPlan;
    if (plan == null || rows.length < 2) return rows;
    var cache = _sortCache;
    if (cache == null || !identical(cache.rows, rows) || !identical(cache.plan, plan)) {
      cache = _sortCache = (rows: rows, plan: plan, orders: _sortTableRows(rows, plan));
    }
    return _sortAscending! ? cache.orders.ascending : cache.orders.descending;
  }

  /// 展示顺序里第 [index] 行，固定行排在前面。
  TableRow _displayRowAt(int index) {
    final rows = _displayRows;
    return index < rows.pinned.length ? rows.pinned[index] : rows.body[index - rows.pinned.length];
  }

  /// 行在展示顺序里的下标，固定行排在前面；不存在时返回 -1。
  int _displayIndexOf(Object rowKey) {
    final index = _displayIndex ??= () {
      final rows = _displayRows;
      var cursor = 0;
      return <Object, int>{
        for (final row in rows.pinned) rowKeyOf(row): cursor++,
        for (final row in rows.body) rowKeyOf(row): cursor++,
      };
    }();
    return index[rowKey] ?? -1;
  }

  /// 数据或行身份变化：按行建立的全部缓存作废。
  void _invalidateRows() {
    _rowsByKey = null;
    _sortCache = null;
    _selectedRowsCache = null;
    _selectionAggregates.clear();
    _invalidateDisplay();
  }

  /// 展示顺序变化（排序、固定行、列配置）：只作废展示缓存。
  void _invalidateDisplay() {
    _display = null;
    _displayIndex = null;
    _rowsRevision++;
  }

  /// 当前列配置的不可变视图，声明顺序就是表格解析顺序。
  List<TableColumn> get columns => _columns;

  /// 替换完整列配置，controller 会冻结子列与标签选项以避免外部可变列表串改。
  set columns(Iterable<TableColumn> value) {
    final next = _prepareColumns(value);
    if (listEquals(_columns, next)) return;
    _columns = next;
    _commitColumnConfiguration();
  }

  /// 当前可见叶子列快照，多级表头会展开为参与数据区域布局的列。
  List<TableColumn> get visibleColumns => _visibleColumns;

  /// 当前顶层列或分组的显示顺序；拖拽表头与缓存都使用这组稳定身份。
  List<Object> get columnOrderKeys => List<Object>.unmodifiable([
    for (var index = 0; index < _columns.length; index++) _topLevelColumnKeyOf(_columns[index], index),
  ]);

  /// 所有已声明列的显隐状态；稳定 key 优先使用列 key，其次使用 prop。
  Map<Object, bool> get columnVisibility {
    final result = <Object, bool>{};
    for (final entry in _declaredColumnEntries()) {
      result[entry.key] = entry.column.visible;
    }
    return Map<Object, bool>.unmodifiable(result);
  }

  /// 把顶层列、分组或分组内叶子列移动到目标下标；返回 false 表示身份不存在或顺序未改变。
  ///
  /// 顶层身份取 [columnOrderKeys]（表头拖拽就走这条路径）；分组内的列另有两种写法：
  /// 嵌套身份 `父身份/本级身份`（见 [_nestedColumnIdentity]）或它自己的声明 key，
  /// 此时 [targetIndex] 是它在**父分组 children** 中的目标下标。
  bool moveColumnTo(Object columnKey, int targetIndex) {
    final keys = columnOrderKeys;
    final sourceIndex = keys.indexOf(columnKey);
    if (sourceIndex >= 0) return _moveTopLevelColumn(sourceIndex, targetIndex);
    final path = _columnPathOf(columnKey);
    if (path == null) return false;
    if (path.length == 1) return _moveTopLevelColumn(path.single, targetIndex);
    final parentPath = path.sublist(0, path.length - 1);
    final siblings = _columnAt(_columns, parentPath)!.children;
    if (siblings.length < 2) return false;
    final resolvedTarget = targetIndex.clamp(0, siblings.length - 1);
    if (path.last == resolvedTarget) return false;
    final reordered = List<TableColumn>.of(siblings);
    reordered.insert(resolvedTarget, reordered.removeAt(path.last));
    _columns = _replaceColumnAt(
      _columns,
      parentPath,
      (column) => _copyColumn(column, children: List<TableColumn>.unmodifiable(reordered)),
    );
    _commitColumnConfiguration();
    return true;
  }

  /// 顶层列 / 分组互换显示下标；表头拖拽提交时走的就是这里。
  bool _moveTopLevelColumn(int sourceIndex, int targetIndex) {
    if (_columns.length < 2) return false;
    final resolvedTarget = targetIndex.clamp(0, _columns.length - 1);
    if (sourceIndex == resolvedTarget) return false;
    final next = List<TableColumn>.of(_columns);
    final column = next.removeAt(sourceIndex);
    next.insert(resolvedTarget, column);
    _columns = List<TableColumn>.unmodifiable(next);
    _commitColumnConfiguration();
    return true;
  }

  /// 按给定稳定身份重排列；未列出的声明列保持原相对顺序并追加到末尾。
  ///
  /// 顶层身份取 [columnOrderKeys]；分组内的列用嵌套身份 `父身份/本级身份` 或它自己的
  /// 声明 key，命中的列在**它所在分组内**按请求顺序排到前面（其余保持原相对顺序）。
  bool setColumnOrder(Iterable<Object> columnKeys) {
    final requested = <Object>[];
    for (final key in columnKeys) {
      if (!requested.contains(key)) requested.add(key);
    }
    final currentKeys = columnOrderKeys;
    final byKey = <Object, TableColumn>{
      for (var index = 0; index < _columns.length; index++) currentKeys[index]: _columns[index],
    };
    final next = <TableColumn>[];
    for (final key in requested) {
      final column = byKey.remove(key);
      if (column != null) next.add(column);
    }
    for (final key in currentKeys) {
      final column = byKey.remove(key);
      if (column != null) next.add(column);
    }
    final ordered = _applyNestedColumnOrder(next, requested);
    if (listEquals(ordered, _columns)) return false;
    _columns = List<TableColumn>.unmodifiable(ordered);
    _commitColumnConfiguration();
    return true;
  }

  /// 更新单列或整组列的可见性；返回 false 表示身份不存在或状态未改变。
  bool setColumnVisible(Object columnKey, bool visible) {
    var found = false;
    var changed = false;
    var leafIndex = 0;

    TableColumn visit(TableColumn column) {
      final index = leafIndex;
      if (column.children.isEmpty) leafIndex++;
      final children = <TableColumn>[for (final child in column.children) visit(child)];
      final key = _declaredColumnKeyOf(column, index);
      if (key == columnKey) {
        found = true;
        if (column.visible != visible) changed = true;
        return _copyColumn(column, visible: visible, children: children);
      }
      if (!listEquals(children, column.children)) changed = true;
      return _copyColumn(column, children: children);
    }

    final next = <TableColumn>[for (final column in _columns) visit(column)];
    if (!found || !changed) return false;
    _columns = List<TableColumn>.unmodifiable(next);
    _commitColumnConfiguration();
    return true;
  }

  /// 翻转单列或整组列的可见性；身份不存在时返回 false。
  bool toggleColumnVisible(Object columnKey) {
    final current = columnVisibility[columnKey];
    return current == null ? false : setColumnVisible(columnKey, !current);
  }

  /// 写入单列固定方向；null 表示取消固定，返回 false 表示身份不存在或状态未变。
  ///
  /// 固定方向只按**叶子列**分带（渲染层读的就是叶子列的 `fixed`），所以分组列的身份
  /// 不算固定列身份、返回 false；分组内的叶子列支持嵌套身份 `父身份/本级身份`
  /// 与它自己的声明 key，写法与 [moveColumnTo] 一致。
  bool setColumnFixed(Object columnKey, TableColumnFixed? fixed) {
    final path = _columnPathOf(columnKey);
    if (path == null) return false;
    final column = _columnAt(_columns, path)!;
    if (column.children.isNotEmpty || column.fixed == fixed) return false;
    _columns = _replaceColumnAt(_columns, path, (column) => _copyColumn(column, fixed: fixed, replaceFixed: true));
    _commitColumnConfiguration();
    return true;
  }

  /// 行键字段路径；null 时优先读取 Map 的 id 字段，否则使用行对象本身。
  String? get rowKey => _rowKey;

  /// 替换行键字段路径，选择、当前行、展开、行高和滚动定位都会改用新身份。
  set rowKey(String? value) {
    if (_rowKey != value) _replaceRowKey(value, _data);
  }

  void _replaceRowKey(String? value, List<TableRow> rows) {
    final reader = value == null ? null : _TablePathReader(value);
    _validateRows(rows, rowKey: value, reader: reader);
    _rowKey = value;
    _rowKeyReader = reader;
    _invalidateRows();
    notifyListeners();
  }

  /// 当前排序状态；null 表示未排序。
  TableSort? get sortState => _sortColumnKey == null || _sortAscending == null
      ? null
      : TableSort(columnKey: _sortColumnKey!, ascending: _sortAscending!);

  /// 当前排序列身份；null 表示未排序。
  Object? get sortColumnKey => _sortColumnKey;

  /// 当前排序方向；true 为升序、false 为降序、null 表示未排序。
  bool? get sortAscending => _sortAscending;

  /// 是否必须保持排序；true 时排序不可清除，表头重复点击只在升序与降序之间切换。
  ///
  /// 只约束交互与命令，不在切换时改动当前排序状态；也不负责补一个排序（内核不知道按哪列、什么方向）。
  bool get sortRequired => _sortRequired;

  /// 更新「必须排序」开关。
  set sortRequired(bool value) {
    if (_sortRequired == value) return;
    _sortRequired = value;
    notifyListeners();
  }

  /// 当前选中行 key 的不可变快照。
  Set<Object> get selectedRowKeys => UnmodifiableSetView<Object>(_selectedRowKeys);

  /// 直接替换选中行 key。
  set selectedRowKeys(Iterable<Object> keys) => _replaceSelection(Set<Object>.of(keys));

  /// 当前 [data] 中的选中行数。复用选择聚合，不为计数构建 [selectedRows] 列表。
  /// 包含其他页或已被筛掉的选中键时，用 `selectedRowKeys.length` 读取总数。
  int get selectedRowCount => _selectionAggregate(null).selectedCount;

  /// 当前选中行快照。
  List<TableRow> get selectedRows => _selectedRowsCache ??= List<TableRow>.unmodifiable([
    for (final row in _data)
      if (_selectedRowKeys.contains(rowKeyOf(row))) row,
  ]);

  /// 直接替换选中行。
  set selectedRows(Iterable<TableRow> rows) => _setSelectedRows(rows);

  /// 当前行 key；null 表示没有当前行。
  Object? get currentRowKey => _currentRowKey;

  /// 设置当前行 key，null 用于清除。
  set currentRowKey(Object? value) {
    if (_currentRowKey == value) return;
    _currentRowKey = value;
    notifyListeners();
  }

  /// 当前行；null 表示没有当前行。
  TableRow? get currentRow => _currentRowKey == null ? null : rowByKey(_currentRowKey!);

  /// 设置当前行，null 用于清除。
  set currentRow(TableRow? row) {
    currentRowKey = row == null ? null : rowKeyOf(row);
  }

  /// 当前展开行 key 的不可变快照。
  Set<Object> get expandedRowKeys => UnmodifiableSetView<Object>(_expandedRowKeys);

  /// 直接替换展开行 key。
  set expandedRowKeys(Iterable<Object> keys) => _replaceSet(_expandedRowKeys, Set<Object>.of(keys));

  /// 当前展开行快照。
  List<TableRow> get expandedRows => List<TableRow>.unmodifiable([
    for (final row in _data)
      if (_expandedRowKeys.contains(rowKeyOf(row))) row,
  ]);

  /// 直接替换展开行。
  set expandedRows(Iterable<TableRow> rows) => _setExpandedRows(rows);

  /// 普通列的宽度覆盖状态，key 通常来自 [columnKeyOf]；内置列忽略对应记录。
  Map<Object, double> get columnWidths => UnmodifiableMapView<Object, double>(_columnWidths);

  /// 替换完整列宽状态。
  set columnWidths(Map<Object, double> value) {
    final next = _copyExtents(value, 'columnWidths');
    if (mapEquals(_columnWidths, next)) return;
    _columnWidths = next;
    _persistCachedConfiguration();
    notifyListeners();
  }

  /// 行高状态，key 通常来自 [rowKeyOf]。
  Map<Object, double> get rowHeights => UnmodifiableMapView<Object, double>(_rowHeights);

  /// 替换完整行高状态。
  set rowHeights(Map<Object, double> value) {
    final next = _copyExtents(value, 'rowHeights');
    if (mapEquals(_rowHeights, next)) return;
    _rowHeights = next;
    notifyListeners();
  }

  /// 是否渲染表头，包括多级分组表头。
  bool get showHeader => _showHeader;

  /// 更新表头可见性。
  set showHeader(bool value) {
    if (_showHeader == value) return;
    _showHeader = value;
    notifyListeners();
  }

  /// 无数据内容构建器；适合读取 context 或 controller 的动态空状态。
  /// 空态外观（底色 / 高度 / 对齐）由 `TableStyle.empty` 与 `emptyHeight` 决定。
  TableEmptyBuilder? get emptyBuilder => _emptyBuilder;

  /// 更新无数据内容构建器，允许显式设为 null 清空。
  set emptyBuilder(TableEmptyBuilder? value) {
    if (identical(_emptyBuilder, value)) return;
    _emptyBuilder = value;
    notifyListeners();
  }

  /// 固定在表头下方且不参与纵向滚动和本地排序的行键快照。
  Set<Object> get pinnedRowKeys => UnmodifiableSetView<Object>(_pinnedRowKeys);

  /// 替换全部固定行键。
  set pinnedRowKeys(Iterable<Object> value) {
    final next = Set<Object>.of(value);
    if (setEquals(_pinnedRowKeys, next)) return;
    _pinnedRowKeys
      ..clear()
      ..addAll(next);
    _invalidateDisplay();
    notifyListeners();
  }

  /// 固定在表格底部的合计行构建器。
  TableSummaryCellBuilder? get summaryBuilder => _summaryBuilder;

  /// 更新合计行构建器，允许显式设为 null 移除合计行。
  set summaryBuilder(TableSummaryCellBuilder? value) {
    if (identical(_summaryBuilder, value)) return;
    _summaryBuilder = value;
    notifyListeners();
  }

  /// 按展示行叠加样式的构建器，可实现斑马纹、业务状态色等策略。
  TableRowStyleBuilder? get rowStyleBuilder => _rowStyleBuilder;

  /// 更新展示行样式构建器。
  set rowStyleBuilder(TableRowStyleBuilder? value) {
    if (identical(_rowStyleBuilder, value)) return;
    _rowStyleBuilder = value;
    notifyListeners();
  }

  /// 是否允许用户拖拽数据行底缘调整单行高度。
  bool get rowResizable => _rowResizable;

  /// 更新行高拖拽开关。
  set rowResizable(bool value) {
    if (_rowResizable == value) return;
    _rowResizable = value;
    notifyListeners();
  }

  /// 是否由底层根据 sortState 对数据执行本地排序；false 只保留排序状态和事件。
  bool get localSort => _localSort;

  /// 更新本地排序开关。
  set localSort(bool value) {
    if (_localSort == value) return;
    _localSort = value;
    _invalidateDisplay();
    notifyListeners();
  }

  /// 完整表头单元格构建器；普通调用只配置列，组件库皮肤可用它接管分组与叶子表头。
  TableHeaderCellBuilder? get headerCellBuilder => _headerCellBuilder;

  /// 更新完整表头单元格构建器，允许显式设为 null 恢复默认表头。
  set headerCellBuilder(TableHeaderCellBuilder? value) {
    if (identical(_headerCellBuilder, value)) return;
    _headerCellBuilder = value;
    notifyListeners();
  }

  /// 是否允许用户横向拖拽表头来调整顶层列或分组的顺序。
  bool get columnReorderable => _columnReorderable;

  /// 更新表头换序开关。
  set columnReorderable(bool value) {
    if (_columnReorderable == value) return;
    _columnReorderable = value;
    notifyListeners();
  }

  /// 表格根焦点节点；null 表示只展示，不进入键盘遍历。声明后方向键、翻页键可移动当前行。
  FocusNode? get focusNode => _focusNode;

  /// 更新根焦点节点；节点由调用方创建与释放。
  set focusNode(FocusNode? value) {
    if (identical(_focusNode, value)) return;
    _focusNode = value;
    notifyListeners();
  }

  /// 一次性替换多项表格配置并只通知一次；参数传 null 表示保持现状。
  void update({
    Iterable<TableRow>? data,
    Iterable<TableColumn>? columns,
    String? rowKey,
    Map<Object, double>? columnWidths,
    Map<Object, double>? rowHeights,
    bool? showHeader,
    TableEmptyBuilder? emptyBuilder,
    Iterable<Object>? pinnedRowKeys,
    TableSummaryCellBuilder? summaryBuilder,
    TableRowStyleBuilder? rowStyleBuilder,
    TableHeaderCellBuilder? headerCellBuilder,
    bool? rowResizable,
    bool? columnReorderable,
    bool? localSort,
    bool? sortRequired,
    FocusNode? focusNode,
  }) {
    _batchDepth++;
    try {
      // 行键与数据一起换时，新行键按新数据校验。
      final nextData = data == null ? _data : _freezeData(data);
      if (rowKey != null && rowKey != _rowKey) _replaceRowKey(rowKey, nextData);
      if (data != null) this.data = nextData;
      if (columns != null) this.columns = columns;
      if (columnWidths != null) this.columnWidths = columnWidths;
      if (rowHeights != null) this.rowHeights = rowHeights;
      if (showHeader != null) this.showHeader = showHeader;
      if (emptyBuilder != null) this.emptyBuilder = emptyBuilder;
      if (pinnedRowKeys != null) this.pinnedRowKeys = pinnedRowKeys;
      if (summaryBuilder != null) this.summaryBuilder = summaryBuilder;
      if (rowStyleBuilder != null) this.rowStyleBuilder = rowStyleBuilder;
      if (headerCellBuilder != null) this.headerCellBuilder = headerCellBuilder;
      if (rowResizable != null) this.rowResizable = rowResizable;
      if (columnReorderable != null) this.columnReorderable = columnReorderable;
      if (localSort != null) this.localSort = localSort;
      if (sortRequired != null) this.sortRequired = sortRequired;
      if (focusNode != null) this.focusNode = focusNode;
    } finally {
      _batchDepth--;
      if (_batchDepth == 0 && _batchChanged) {
        _batchChanged = false;
        notifyListeners();
      }
    }
  }

  /// 解析业务行的稳定身份。
  Object rowKeyOf(TableRow row) => _rowKeyOf(row, _rowKey, _rowKeyReader);

  /// 按稳定身份查找当前数据行。
  TableRow? rowByKey(Object key) => (_rowsByKey ??= _buildRowIndex())[key];

  /// 解析列的稳定身份；显式 key 优先，其次是字段，最后才用声明位置兜底。
  Object columnKeyOf(TableColumn column, int index) {
    final plan = _plansByColumn[column];
    if (plan != null && plan.index == index) return plan.key;
    return _columnKeyCandidate(column, index);
  }

  Object _columnKeyCandidate(TableColumn column, int index) {
    final key = column.key;
    if (key != null) return key;
    final field = column.prop;
    if (field != null && field.isNotEmpty) return field;
    final title = column.title;
    if (title != null) return Object.hash(column.type, title, index);
    return Object.hash(column.type, index);
  }

  /// 读取单元格原始值，按 prop 点路径读取。
  Object? valueOf(TableRow row, TableColumn column) =>
      (_plansByColumn[column] ?? _TableColumnPlan(column, -1, _columnKeyCandidate(column, -1))).valueOf(row);

  /// 解析列宽：普通列读取声明的 width；内置列由表格统一定宽，其中序号列按最大序号的实测宽度加单元格内边距。
  double? columnWidthOf(TableColumn column) => switch (column.type) {
    null => column.width,
    TableColumnType.index => _indexWidthOf(column.index is int ? column.index! as int : 1),
    _ => _TableColumnPlan.controlWidth,
  };

  /// 解析普通列最小宽度；内置列忽略 minWidth 并返回 null。
  double? columnMinWidthOf(TableColumn column) => column.type == null ? column.minWidth : null;

  /// 解析数据单元格对齐方式；内置列默认居中。
  TextAlign? columnAlignOf(TableColumn column) => column.align ?? (column.type == null ? null : TextAlign.center);

  /// 解析列是否允许拖拽调整宽度；内置列始终不允许，普通列未声明时返回 null 表示跟随皮肤。
  bool? columnResizableOf(TableColumn column) => column.type == null ? column.resizable : false;

  // 序号列测宽用的文字环境与单元格左右内边距，由表格视图按生效样式同步；
  // 未挂载视图时按文本初值、零内边距估算。
  _IndexText? _indexText;
  double _indexPadding = 0;
  int _indexRows = -1;
  final Map<int, double> _indexWidths = <int, double>{};

  void _syncIndexText(_IndexText text, double padding) {
    if (_indexText == text && _indexPadding == padding) return;
    _indexText = text;
    _indexPadding = padding;
    _indexWidths.clear();
  }

  /// 序号列宽只取决于数据总行数与起始序号，不随滚动变化。
  double _indexWidthOf(int firstOrdinal) {
    if (_indexRows != _data.length) {
      _indexRows = _data.length;
      _indexWidths.clear();
    }
    final text = _indexText;
    return _indexWidths[firstOrdinal] ??= RenderOrdinalGutter.measureWidth(
      totalRows: _data.length,
      firstNumber: firstOrdinal,
      minChars: 1,
      templates: [text?.template ?? .new(style: Style.toTextStyle(const .new(fontSize: 15)))],
      textDirection: text?.direction ?? TextDirection.ltr,
      textScaler: text?.scaler ?? TextScaler.noScaling,
      padding: EdgeInsets.only(right: _indexPadding),
      locale: text?.locale,
    );
  }

  /// 按当前 [sortState] 对任意数据快照执行与 [Table] 相同的稳定排序。
  ///
  /// 未开启 [localSort]、尚未排序或排序列不可见时保持输入顺序。分页等上层组件
  /// 应先调用本方法排序完整数据，再截取当前页，避免只排序可见页。
  List<TableRow> sortedRows(Iterable<TableRow> rows) {
    final source = List<TableRow>.of(rows, growable: false);
    final plan = _sortPlan;
    if (plan == null || source.length < 2) return List<TableRow>.unmodifiable(source);
    final orders = _sortTableRows(source, plan);
    return _sortAscending! ? orders.ascending : orders.descending;
  }

  /// 按指定列身份排序，默认升序；这里只记录状态，不内置业务查询。
  /// [sortRequired] 为 true 时仍可用（它只挡清除，不挡设置）。
  void sort(Object columnKey, {bool ascending = true}) {
    if (_sortColumnKey == columnKey && _sortAscending == ascending) return;
    _sortColumnKey = columnKey;
    _sortAscending = ascending;
    _invalidateDisplay();
    _persistCachedConfiguration();
    notifyListeners();
  }

  /// 清除排序；[sortRequired] 为 true 时整个不生效（排序状态必须保留）。
  void clearSort() {
    if (_sortRequired) return;
    if (_sortColumnKey == null && _sortAscending == null) return;
    _sortColumnKey = null;
    _sortAscending = null;
    _invalidateDisplay();
    _persistCachedConfiguration();
    notifyListeners();
  }

  /// 判断指定数据行是否已选择。
  bool isSelected(TableRow row) => _selectedRowKeys.contains(rowKeyOf(row));

  /// 判断指定数据行在指定选择列下是否可选；列未声明规则时默认可选。
  bool isSelectable(TableRow row, [TableColumn? column]) => column?.selectable?.call(row) ?? true;

  /// 统计当前数据在指定规则下的表头三态选择状态。
  TableSelectionState selectionState({TableRowPredicate? where}) {
    final aggregate = _selectionAggregate(where);
    if (aggregate.selectableCount == 0 || aggregate.selectedCount == 0) return TableSelectionState.none;
    if (aggregate.selectedCount == aggregate.selectableCount) return TableSelectionState.all;
    return TableSelectionState.partial;
  }

  /// 判断当前数据是否至少包含一行符合指定选择规则的数据。
  bool hasSelectableRows({TableRowPredicate? where}) => _selectionAggregate(where).selectableCount > 0;

  /// 选择指定行。
  void select(TableRow row) {
    final key = rowKeyOf(row);
    if (_selectedRowKeys.add(key)) {
      _selectionChanged(key, 1);
      notifyListeners();
    }
  }

  /// 取消选择指定行。
  void unselect(TableRow row) {
    final key = rowKeyOf(row);
    if (_selectedRowKeys.remove(key)) {
      _selectionChanged(key, -1);
      notifyListeners();
    }
  }

  /// 切换指定行的选择状态。
  void toggleSelection(TableRow row) {
    final key = rowKeyOf(row);
    final removed = _selectedRowKeys.remove(key);
    if (!removed) _selectedRowKeys.add(key);
    _selectionChanged(key, removed ? -1 : 1);
    notifyListeners();
  }

  /// 选择当前数据中符合条件的全部行。
  void selectAll({TableRowPredicate? where}) {
    final next = <Object>{..._selectedRowKeys};
    for (final row in _data) {
      if (where?.call(row) ?? true) next.add(rowKeyOf(row));
    }
    _replaceSelection(next);
  }

  /// 取消选择当前数据中符合条件的全部行；不传 where 时等价于清空选择。
  void unselectAll({TableRowPredicate? where}) {
    if (where == null) {
      clearSelection();
      return;
    }
    final next = <Object>{..._selectedRowKeys};
    for (final row in _data) {
      if (where(row)) next.remove(rowKeyOf(row));
    }
    _replaceSelection(next);
  }

  /// 按表头三态切换当前数据的全选：全选态则取消，否则选中全部可选行。
  void toggleAllSelection({TableRowPredicate? where}) {
    if (selectionState(where: where) == TableSelectionState.all) {
      unselectAll(where: where);
    } else {
      selectAll(where: where);
    }
  }

  /// 清除全部选择。
  void clearSelection() => _replaceSelection(const <Object>{});

  /// 展开指定数据行。
  void expand(TableRow row) {
    if (_expandedRowKeys.add(rowKeyOf(row))) notifyListeners();
  }

  /// 收起指定数据行。
  void collapse(TableRow row) {
    if (_expandedRowKeys.remove(rowKeyOf(row))) notifyListeners();
  }

  /// 切换指定数据行的展开状态。
  void toggleExpansion(TableRow row) {
    final key = rowKeyOf(row);
    if (!_expandedRowKeys.remove(key)) _expandedRowKeys.add(key);
    notifyListeners();
  }

  /// 判断指定数据行是否展开。
  bool isExpanded(TableRow row) => _expandedRowKeys.contains(rowKeyOf(row));

  /// 收起全部展开行。
  void collapseAll() => _replaceSet(_expandedRowKeys, const <Object>{});

  /// 设置列宽覆盖，key 通常来自 [columnKeyOf]；仅普通列在布局时读取。
  void setColumnWidth(Object columnKey, double width) {
    _validateExtent(width, 'width');
    if (_columnWidths[columnKey] == width) return;
    _columnWidths[columnKey] = width;
    _persistCachedConfiguration();
    notifyListeners();
  }

  /// 清除单列宽度。
  void resetColumnWidth(Object columnKey) {
    if (_columnWidths.remove(columnKey) == null) return;
    _persistCachedConfiguration();
    notifyListeners();
  }

  /// 清除全部列宽状态。
  void clearColumnWidths() {
    if (_columnWidths.isEmpty) return;
    _columnWidths.clear();
    _persistCachedConfiguration();
    notifyListeners();
  }

  /// 设置单行高度，key 通常来自 [rowKeyOf]。
  void setRowHeight(Object rowKey, double height) {
    _validateExtent(height, 'height');
    if (_rowHeights[rowKey] == height) return;
    _rowHeights[rowKey] = height;
    notifyListeners();
  }

  /// 清除单行高度。
  void resetRowHeight(Object rowKey) {
    if (_rowHeights.remove(rowKey) == null) return;
    notifyListeners();
  }

  /// 清除全部行高状态。
  void clearRowHeights() {
    if (_rowHeights.isEmpty) return;
    _rowHeights.clear();
    notifyListeners();
  }

  void _commitColumnConfiguration() {
    _rebuildColumnPlans();
    _columnRevision++;
    _invalidateDisplay();
    _persistCachedConfiguration();
    notifyListeners();
  }

  List<({TableColumn column, Object key, int topLevelIndex})> _declaredColumnEntries() {
    final result = <({TableColumn column, Object key, int topLevelIndex})>[];
    var leafIndex = 0;

    void visit(TableColumn column, int topLevelIndex) {
      final index = leafIndex;
      if (column.children.isEmpty) leafIndex++;
      result.add((column: column, key: _declaredColumnKeyOf(column, index), topLevelIndex: topLevelIndex));
      for (final child in column.children) {
        visit(child, topLevelIndex);
      }
    }

    for (var index = 0; index < _columns.length; index++) {
      visit(_columns[index], index);
    }
    return result;
  }

  Object _declaredColumnKeyOf(TableColumn column, int index) {
    final plan = _plansByColumn[column];
    if (plan != null) return plan.key;
    return _columnKeyCandidate(column, index);
  }

  Object _topLevelColumnKeyOf(TableColumn column, int index) {
    final explicit = column.key;
    if (explicit != null) return explicit;
    final field = column.prop;
    if (field != null && field.isNotEmpty) return field;
    return _tableColumnToken(column) ?? _columnKeyCandidate(column, index);
  }

  /// 首次拖动才索引列归属。顶层键优先，同名声明取首个；分组表头按实例匹配。
  ({Map<Object, int> byKey, Map<TableColumn, int> byGroup}) get _topLevelIndices {
    final cached = _reorderIndex;
    if (cached != null) return cached;
    final byKey = <Object, int>{};
    final byGroup = HashMap<TableColumn, int>.identity();
    for (var i = 0; i < _columns.length; i++) {
      byKey[_topLevelColumnKeyOf(_columns[i], i)] ??= i;
    }
    for (final entry in _declaredColumnEntries()) {
      byKey[entry.key] ??= entry.topLevelIndex;
      if (entry.column.children.isNotEmpty) byGroup[entry.column] ??= entry.topLevelIndex;
    }
    return _reorderIndex = (byKey: byKey, byGroup: byGroup);
  }

  /// 分组内列的嵌套身份：父身份 + 本级身份，层级之间用 `/` 连接。
  ///
  /// 本级身份与顶层身份同源（[TableColumn.key] → [TableColumn.prop] → 稳定 token →
  /// 声明位置兜底），所以 `info/age` 这种写法在 [moveColumnTo] / [setColumnOrder] /
  /// [setColumnFixed] 里都是有效身份；带显式 key / prop 的身份不随位置变化。
  String _nestedColumnIdentity(TableColumn column, int index, String? parentKey) {
    final own = '${_topLevelColumnKeyOf(column, index)}';
    return parentKey == null ? own : '$parentKey/$own';
  }

  /// 把列身份解析成「从根到该列的兄弟下标路径」；null 表示身份不存在。
  ///
  /// 解析顺序固定为 顶层 key → 声明 key → 分组内嵌套身份：
  ///  · 顶层 key 取 [columnOrderKeys] 的口径，保证原有顶层语义逐字不变；
  ///  · 声明 key 与 [setColumnVisible] / [columnKeyOf] 同源（含位置兜底）；
  ///  · 嵌套身份见 [_nestedColumnIdentity]。
  List<int>? _columnPathOf(Object columnKey, [List<TableColumn>? columns]) {
    final root = columns ?? _columns;
    for (var index = 0; index < root.length; index++) {
      if (_topLevelColumnKeyOf(root[index], index) == columnKey) return <int>[index];
    }
    final declared = _findColumnPath(
      root,
      (column, declaredIndex, nestedKey) => _declaredColumnKeyOf(column, declaredIndex) == columnKey,
    );
    if (declared != null) return declared;
    return _findColumnPath(root, (column, declaredIndex, nestedKey) => nestedKey == columnKey);
  }

  /// 先序深度优先查找第一个满足 [matches] 的列；`declaredIndex` 是声明序叶子下标
  /// （与 [_declaredColumnEntries] 同一口径），`nestedKey` 是 [_nestedColumnIdentity]。
  List<int>? _findColumnPath(
    List<TableColumn> columns,
    bool Function(TableColumn column, int declaredIndex, String nestedKey) matches,
  ) {
    var leafIndex = 0;

    List<int>? visit(List<TableColumn> siblings, List<int> parentPath, String? parentKey) {
      for (var index = 0; index < siblings.length; index++) {
        final column = siblings[index];
        final declaredIndex = leafIndex;
        final nestedKey = _nestedColumnIdentity(column, index, parentKey);
        if (column.children.isEmpty) leafIndex++;
        final path = List<int>.of(parentPath)..add(index);
        if (matches(column, declaredIndex, nestedKey)) return path;
        final found = visit(column.children, path, nestedKey);
        if (found != null) return found;
      }
      return null;
    }

    return visit(columns, const <int>[], null);
  }

  /// 路径上的列；路径越界时返回 null。
  static TableColumn? _columnAt(List<TableColumn> columns, List<int> path) {
    TableColumn? column;
    List<TableColumn> siblings = columns;
    for (final index in path) {
      if (index < 0 || index >= siblings.length) return null;
      column = siblings[index];
      siblings = column.children;
    }
    return column;
  }

  /// 用 [replace] 改写路径末端那一列，沿路重建祖先并冻结新增的 children；返回新的根列表。
  static List<TableColumn> _replaceColumnAt(
    List<TableColumn> columns,
    List<int> path,
    TableColumn Function(TableColumn column) replace,
  ) {
    var updated = replace(_columnAt(columns, path)!);
    for (var depth = path.length - 2; depth >= 0; depth--) {
      final parentPath = path.sublist(0, depth + 1);
      final parent = _columnAt(columns, parentPath)!;
      final children = List<TableColumn>.of(parent.children);
      children[path[depth + 1]] = updated;
      updated = _copyColumn(parent, children: List<TableColumn>.unmodifiable(children));
    }
    final roots = List<TableColumn>.of(columns);
    roots[path.first] = updated;
    return List<TableColumn>.unmodifiable(roots);
  }

  /// 分组内换序：请求里的分组内身份在它所在的那组 children 里排到最前，其余保持原相对顺序。
  ///
  /// 顶层身份已由 [setColumnOrder] 的顶层换序处理，这里只处理 `path.length >= 2` 的身份；
  /// 同一组收到的多个身份合到一次重排里，重排只替换该分组的 children、不改变任何列表长度，
  /// 因此先算好的路径全程有效（父路径按值比较，不能用 List 当 map key）。
  List<TableColumn> _applyNestedColumnOrder(List<TableColumn> columns, List<Object> requested) {
    final parents = <List<int>>[];
    final grouped = <List<int>>[];
    for (final key in requested) {
      if (columnOrderKeys.contains(key)) continue;
      final path = _columnPathOf(key, columns);
      if (path == null || path.length < 2) continue;
      final parent = path.sublist(0, path.length - 1);
      var slot = -1;
      for (var index = 0; index < parents.length; index++) {
        if (listEquals(parents[index], parent)) {
          slot = index;
          break;
        }
      }
      if (slot < 0) {
        parents.add(parent);
        grouped.add(<int>[]);
        slot = parents.length - 1;
      }
      if (!grouped[slot].contains(path.last)) grouped[slot].add(path.last);
    }
    var result = columns;
    for (var slot = 0; slot < parents.length; slot++) {
      final indices = grouped[slot];
      final siblings = _columnAt(result, parents[slot])!.children;
      final reordered = <TableColumn>[
        for (final index in indices)
          if (index < siblings.length) siblings[index],
        for (var index = 0; index < siblings.length; index++)
          if (!indices.contains(index)) siblings[index],
      ];
      result = _replaceColumnAt(
        result,
        parents[slot],
        (column) => _copyColumn(column, children: List<TableColumn>.unmodifiable(reordered)),
      );
    }
    return result;
  }

  String _cacheStorageKey(String tableId) => '$_tableStoragePrefix$tableId';

  void _scheduleCacheReadyRestore() {
    final currentId = _id;
    if (!_cacheEnabled || currentId == null) {
      _releaseStorage();
      return;
    }
    if (!_usesStorage) {
      _TableCacheBackend.retain();
      _usesStorage = true;
    }
    final generation = ++_cacheReadyGeneration;
    unawaited(
      _TableCacheBackend.ensureStorage().then((_) {
        if (_cacheReadyGeneration != generation || !_cacheEnabled || _id != currentId) return;
        if (_restoreCachedConfiguration()) notifyListeners();
      }),
    );
  }

  void _releaseStorage() {
    if (!_usesStorage) return;
    _usesStorage = false;
    _TableCacheBackend.release();
  }

  bool _restoreCachedConfiguration() {
    final currentId = _id;
    if (!_cacheEnabled || currentId == null) return false;
    final state = _TableCachedState.tryParse(_TableCacheBackend.read(_cacheStorageKey(currentId)));
    if (state == null) return false;
    var changed = false;
    final nextColumns = _applyCachedColumns(_columns, state);
    if (!listEquals(_columns, nextColumns)) {
      _columns = nextColumns;
      _rebuildColumnPlans();
      _columnRevision++;
      _invalidateDisplay();
      changed = true;
    }
    final maps = _persistentColumnMaps();
    final nextWidths = <Object, double>{};
    for (final entry in state.widths.entries) {
      final key = maps.tokenToKey[entry.key];
      if (key != null) nextWidths[key] = entry.value;
    }
    if (!mapEquals(_columnWidths, nextWidths)) {
      _columnWidths = nextWidths;
      changed = true;
    }
    final nextSortKey = state.sortKey == null ? null : maps.tokenToKey[state.sortKey!];
    final nextSortAscending = nextSortKey == null ? null : state.sortAscending;
    // sortRequired 下缓存里没有排序（或列身份对不上）也不能清掉当前排序，保持「必须有排序」不变式。
    final applySort = nextSortKey != null || !_sortRequired;
    if (applySort && (_sortColumnKey != nextSortKey || _sortAscending != nextSortAscending)) {
      _sortColumnKey = nextSortKey;
      _sortAscending = nextSortAscending;
      _invalidateDisplay();
      changed = true;
    }
    return changed;
  }

  List<TableColumn> _prepareColumns(Iterable<TableColumn> columns) {
    final copied = _copyColumns(columns);
    final currentId = _id;
    if (!_cacheEnabled || currentId == null) return copied;
    final state = _TableCachedState.tryParse(_TableCacheBackend.read(_cacheStorageKey(currentId)));
    return state == null ? copied : _applyCachedColumns(copied, state);
  }

  /// 把缓存负载应用到列树上：显隐与固定方向按列 token 逐列覆盖，顶层顺序按 token 重排。
  ///
  /// token 是缓存的列身份（[TableColumn.key] → prop → title），固定方向只按叶子列分带，
  /// 所以分组列不参与；缓存里没有该列记录时保留声明值——旧负载没有 `fixed` 字段时
  /// 就是这个分支，等价于「全部未固定」，不能当成缓存损坏。
  List<TableColumn> _applyCachedColumns(List<TableColumn> columns, _TableCachedState state) {
    TableColumn apply(TableColumn column) {
      final children = <TableColumn>[for (final child in column.children) apply(child)];
      final token = _tableColumnToken(column);
      final cachedFixed = column.children.isEmpty && token != null ? state.fixed[token] : null;
      return _copyColumn(
        column,
        visible: token == null ? column.visible : state.visibility[token] ?? column.visible,
        fixed: cachedFixed,
        replaceFixed: cachedFixed != null,
        children: List<TableColumn>.unmodifiable(children),
      );
    }

    final prepared = <TableColumn>[for (final column in columns) apply(column)];
    final byToken = <String, TableColumn>{};
    for (final column in prepared) {
      final token = _tableColumnToken(column);
      if (token != null) byToken.putIfAbsent(token, () => column);
    }
    final ordered = <TableColumn>[];
    for (final token in state.order) {
      final column = byToken.remove(token);
      if (column != null) ordered.add(column);
    }
    for (final column in prepared) {
      final token = _tableColumnToken(column);
      if (token == null || byToken.remove(token) != null) ordered.add(column);
    }
    return List<TableColumn>.unmodifiable(ordered);
  }

  ({Map<String, Object> tokenToKey, Map<Object, String> keyToToken}) _persistentColumnMaps() {
    final tokenToKey = <String, Object>{};
    final keyToToken = <Object, String>{};
    for (final entry in _declaredColumnEntries()) {
      if (entry.column.children.isNotEmpty) continue;
      final token = _tableColumnToken(entry.column);
      if (token == null || tokenToKey.containsKey(token)) continue;
      tokenToKey[token] = entry.key;
      keyToToken[entry.key] = token;
    }
    return (tokenToKey: tokenToKey, keyToToken: keyToToken);
  }

  void _persistCachedConfiguration() {
    final currentId = _id;
    if (!_cacheEnabled || currentId == null) return;
    final maps = _persistentColumnMaps();
    final order = <String>[];
    for (final column in _columns) {
      final token = _tableColumnToken(column);
      if (token != null && !order.contains(token)) order.add(token);
    }
    final visibility = <String, bool>{};
    for (final entry in _declaredColumnEntries()) {
      final token = _tableColumnToken(entry.column);
      if (token != null) visibility[token] = entry.column.visible;
    }
    final widths = <String, double>{};
    for (final entry in _columnWidths.entries) {
      final token = maps.keyToToken[entry.key];
      if (token != null) widths[token] = entry.value;
    }
    // 只存已固定的叶子列：固定方向按叶子列分带，没有记录即「未固定」。
    final fixed = <String, TableColumnFixed>{};
    for (final entry in _declaredColumnEntries()) {
      if (entry.column.children.isNotEmpty) continue;
      final token = _tableColumnToken(entry.column);
      final direction = entry.column.fixed;
      if (token != null && direction != null) fixed[token] = direction;
    }
    final sortToken = _sortColumnKey == null ? null : maps.keyToToken[_sortColumnKey];
    _TableCacheBackend.write(
      _cacheStorageKey(currentId),
      _TableCachedState(
        order: List<String>.unmodifiable(order),
        visibility: Map<String, bool>.unmodifiable(visibility),
        widths: Map<String, double>.unmodifiable(widths),
        fixed: Map<String, TableColumnFixed>.unmodifiable(fixed),
        sortKey: sortToken,
        sortAscending: sortToken == null ? null : _sortAscending,
      ).toMap(),
    );
  }

  /// 把指定行滚到数据区域顶部；固定行始终可见。
  /// 表格未挂载、行不存在，或等待布局期间被新定位或控制器换绑取代时返回 false。
  Future<bool> scrollTo(Object rowKey) async => _view?._scrollToRow(rowKey) ?? false;

  /// 把列配置展开成可见叶子列，并为每个叶子列确定唯一身份。
  void _rebuildColumnPlans() {
    _reorderIndex = null;
    // 列可携带闭包，换列后不能保留旧选择条件和比较器。
    _selectionAggregates.clear();
    _sortCache = null;
    final grouped = _columns.any((column) => column.visible && column.children.isNotEmpty);
    final paths = <List<TableColumn>>[];
    final List<TableColumn> leaves;
    if (grouped) {
      _collectVisibleColumnPaths(_columns, const [], paths);
      leaves = [for (final path in paths) path.last];
    } else {
      leaves = [
        for (final column in _columns)
          if (column.visible) column,
      ];
    }
    final plans = <_TableColumnPlan>[];
    final byColumn = HashMap<TableColumn, _TableColumnPlan>.identity();
    final usedKeys = <Object>{};
    for (var index = 0; index < leaves.length; index++) {
      final column = leaves[index];
      final candidate = _columnKeyCandidate(column, index);
      Object key = candidate;
      if (!usedKeys.add(key)) {
        if (column.key != null) throw ArgumentError.value(column.key, 'columns', '显式列 key 必须唯一。');
        key = (candidate, index);
        while (!usedKeys.add(key)) {
          key = (key, index);
        }
      }
      final plan = _TableColumnPlan(column, index, key);
      plans.add(plan);
      byColumn[column] = plan;
    }
    _visibleColumns = List<TableColumn>.unmodifiable(leaves);
    _visibleColumnPaths = List<List<TableColumn>>.unmodifiable([
      for (final path in paths) List<TableColumn>.unmodifiable(path),
    ]);
    _visibleColumnPlans = List<_TableColumnPlan>.unmodifiable(plans);
    _plansByColumn = byColumn;
  }

  void _setSelectedRows(Iterable<TableRow> rows) {
    _replaceSelection({for (final row in rows) rowKeyOf(row)});
  }

  void _setExpandedRows(Iterable<TableRow> rows) {
    _replaceSet(_expandedRowKeys, {for (final row in rows) rowKeyOf(row)});
  }

  void _replaceSet(Set<Object> target, Set<Object> next) {
    if (setEquals(target, next)) return;
    target
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  void _replaceSelection(Set<Object> next) {
    if (setEquals(_selectedRowKeys, next)) return;
    _selectedRowKeys
      ..clear()
      ..addAll(next);
    _selectedRowsCache = null;
    // 全选或跨页大集合仍延迟到读取表头时扫一遍本页。稀疏替换则沿用可选总数，
    // 只把新键按当页快照计入；旧键无需逐个反选，也不会产生中间态通知。
    if (_selectionAggregates.isNotEmpty && next.length * 2 < _data.length) {
      // selectionState(where: ...) 可传临时闭包，不能在下次赋值时继续调用。
      _selectionAggregates.removeWhere(
        (where, _) => where != null && !_visibleColumns.any((column) => identical(column.selectable, where)),
      );
      for (final aggregate in _selectionAggregates.values) {
        aggregate.selectedCount = 0;
      }
      for (final key in next) {
        _selectionChanged(key, 1);
      }
    } else {
      _selectionAggregates.clear();
    }
    notifyListeners();
  }

  _TableSelectionAggregate _selectionAggregate(TableRowPredicate? where) {
    final cached = _selectionAggregates[where];
    if (cached != null) return cached;
    var selectableCount = 0;
    var selectedCount = 0;
    // 以当页稳定行键为准。索引同时用于后续 O(1) 单行增量和跨页选择。
    final rows = _rowsByKey ??= _buildRowIndex();
    for (final entry in rows.entries) {
      if (!(where?.call(entry.value) ?? true)) continue;
      selectableCount++;
      if (_selectedRowKeys.contains(entry.key)) selectedCount++;
    }
    final aggregate = _TableSelectionAggregate(selectableCount, selectedCount);
    _selectionAggregates[where] = aggregate;
    return aggregate;
  }

  void _selectionChanged(Object key, int delta) {
    _selectedRowsCache = null;
    if (_selectionAggregates.isEmpty) return;
    // 外部可使用跨页数据或同键旧对象发起操作，谓词必须读取当前数据快照。
    final current = rowByKey(key);
    if (current == null) return;
    for (final entry in _selectionAggregates.entries) {
      if (entry.key?.call(current) ?? true) entry.value.selectedCount += delta;
    }
  }

  void _attach(_TableViewState view) {
    if (_view != null && !identical(_view, view)) {
      throw FlutterError('一个 TableController 不能同时挂载到多个 Table。');
    }
    _view = view;
  }

  void _detach(_TableViewState view) {
    if (identical(_view, view)) _view = null;
  }

  @override
  void dispose() {
    assert(_view == null, 'TableController.dispose 前必须先从 Table 卸载。');
    _cacheReadyGeneration++;
    _releaseStorage();
    super.dispose();
  }

  static List<TableColumn> _copyColumns(Iterable<TableColumn> columns) =>
      List<TableColumn>.unmodifiable(columns.map(_copyColumn));

  static String? _normalizeTableId(String? value) {
    final normalized = value?.trim();
    return normalized == null || normalized.isEmpty ? null : normalized;
  }

  static List<TableRow> _freezeData(Iterable<TableRow> data) =>
      data is List<TableRow> ? UnmodifiableListView<TableRow>(data) : List<TableRow>.unmodifiable(data);

  /// 复制列配置：覆盖显隐、子列与固定方向，其余字段原样保留。
  ///
  /// [replaceFixed] 为 true 时用 [fixed] 覆盖固定方向（传 null 即取消固定），
  /// 为 false 时保留列上原有的固定方向——恢复缓存时靠它区分「缓存里有值」与「缓存没提」。
  static TableColumn _copyColumn(
    TableColumn column, {
    bool? visible,
    TableColumnFixed? fixed,
    bool replaceFixed = false,
    List<TableColumn>? children,
  }) => TableColumn(
    key: column.key,
    type: column.type,
    prop: column.prop,
    title: column.title,
    width: column.width,
    minWidth: column.minWidth,
    flex: column.flex,
    fixed: replaceFixed ? fixed : column.fixed,
    visible: visible ?? column.visible,
    sort: column.sort,
    initialSortAscending: column.initialSortAscending,
    sortField: column.sortField,
    showOverflow: column.showOverflow,
    align: column.align,
    indexTextAlign: column.indexTextAlign,
    headerAlign: column.headerAlign,
    cellStyleBuilder: column.cellStyleBuilder,
    headerStyle: column.headerStyle,
    headerBuilder: column.headerBuilder,
    resizable: column.resizable,
    selectable: column.selectable,
    expandable: column.expandable,
    index: column.index,
    slotBuilder: column.slotBuilder,
    formatter: column.formatter,
    sorter: column.sorter,
    tagOptions: column.tagOptions == null ? null : List<TableTagOption>.unmodifiable(column.tagOptions!),
    children: children ?? _copyColumns(column.children),
  );

  static void _collectVisibleColumnPaths(
    List<TableColumn> columns,
    List<TableColumn> ancestors,
    List<List<TableColumn>> result,
  ) {
    for (final column in columns) {
      if (!column.visible) continue;
      final path = <TableColumn>[...ancestors, column];
      if (column.children.isEmpty) {
        result.add(path);
      } else {
        _collectVisibleColumnPaths(column.children, path, result);
      }
    }
  }

  static Map<Object, double> _copyExtents(Map<Object, double> extents, String name) {
    final next = <Object, double>{};
    for (final entry in extents.entries) {
      _validateExtent(entry.value, name);
      next[entry.key] = entry.value;
    }
    return next;
  }

  static void _validateExtent(double value, String name) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError.value(value, name, '尺寸必须是有限正数。');
    }
  }

  static void _validateRows(List<TableRow> rows, {required String? rowKey, required _TablePathReader? reader}) {
    if (rows.isNotEmpty) _rowKeyOf(rows.first, rowKey, reader);
  }

  Map<Object, TableRow> _buildRowIndex() {
    final result = <Object, TableRow>{};
    for (final row in _data) {
      final key = rowKeyOf(row);
      if (result.containsKey(key)) throw ArgumentError.value(key, 'data', '行键必须唯一。');
      result[key] = row;
    }
    return result;
  }

  static Object _rowKeyOf(TableRow row, String? rowKey, _TablePathReader? reader) {
    if (reader != null) {
      final key = reader.read(row);
      if (key != null) return key;
      throw ArgumentError.value(rowKey, 'rowKey', '指定的行键字段在数据行中不存在或为 null。');
    }
    final id = row['id'];
    if (id != null) return id;
    return row;
  }
}

class _TableSelectionAggregate {
  _TableSelectionAggregate(this.selectableCount, this.selectedCount);

  final int selectableCount;
  int selectedCount;
}

class _TablePathReader {
  _TablePathReader(String path)
    : _direct = path.isNotEmpty && !path.contains('.') ? path : null,
      _segments = path.isEmpty || !path.contains('.') ? null : List<String>.unmodifiable(path.split('.')),
      _empty = path.isEmpty;

  final String? _direct;
  final List<String>? _segments;
  final bool _empty;

  Object? read(Object? source) {
    if (_empty) return null;
    final direct = _direct;
    if (direct != null) return source is Map ? source[direct] : null;
    Object? current = source;
    for (final segment in _segments!) {
      if (current is! Map) return null;
      current = current[segment];
    }
    return current;
  }
}

/// 一个可见叶子列的解析结果：稳定身份、声明序下标与取值方式。
class _TableColumnPlan {
  _TableColumnPlan(this.column, this.index, this.key)
    : _field = _isDirect(column.prop) ? column.prop : null,
      _reader = column.prop == null || _isDirect(column.prop) ? null : _TablePathReader(column.prop!);

  /// 内置 checkbox / expanded 控件列的宽度。
  static const double controlWidth = 48;

  static bool _isDirect(String? field) => field != null && field.isNotEmpty && !field.contains('.');

  final TableColumn column;

  /// 可见叶子列在声明顺序里的下标。
  final int index;

  /// 列的稳定身份。
  final Object key;

  final String? _field;
  final _TablePathReader? _reader;

  TableColumnType? get type => column.type;

  /// 内置列统一居中、定宽、不可调宽。
  bool get builtIn => column.type != null;

  TextAlign? get align => column.align ?? (builtIn ? TextAlign.center : null);

  TextAlign? get headerAlign => column.headerAlign ?? align;

  /// 序号列的起始序号。
  int get firstOrdinal => column.index is int ? column.index! as int : 1;

  /// 序号可以直接按数字绘制：没有接管内容的 slotBuilder，起始值缺省或是整数。
  bool get plainOrdinal =>
      type == TableColumnType.index && column.slotBuilder == null && (column.index == null || column.index is int);

  Object? valueOf(TableRow row) => _field == null ? _reader?.read(row) : row[_field];

  TableHeaderCell headerOf(TableController controller) =>
      TableHeaderCell(controller: controller, column: column, columnKey: key, columnIndex: index);

  TableCell cellOf(TableController controller, TableRow row, Object rowKey, int rowIndex) => TableCell(
    controller: controller,
    row: row,
    rowKey: rowKey,
    rowIndex: rowIndex,
    column: column,
    columnKey: key,
    columnIndex: index,
    value: valueOf(row),
  );
}
