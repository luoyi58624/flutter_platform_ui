part of 'table.dart';

/// 展示顺序：固定行在前且不参与排序，其余数据行按当前排序排列。
typedef _TableDisplay = ({List<TableRow> pinned, List<TableRow> body});

/// 列身份对应的兄弟列表和位置。列表来自已冻结的列树，只在列配置变化后重建。
class _ColumnSlot(final List<TableColumn> siblings, final int index, final int root, final Object key) {
  TableColumn get column => siblings[index];
}

typedef _ColumnIndex = ({List<_ColumnSlot> entries, Map<Object, _ColumnSlot> byKey, Map<TableColumn, int> byGroup});

/// 表格数据、列配置与交互状态。一次替换多项数据使用 [update]，仅发出一次通知。
class TableController({
  String? id,
  this._cacheEnabled = false,
  Iterable<TableRow> data = const [],
  Iterable<TableColumn> columns = const [],
  String? rowKey,
  Map<Object, double> columnWidths = const {},
  Map<Object, double> rowHeights = const {},
  this._showHeader = true,
  this._emptyBuilder,
  Iterable<Object> pinnedRowKeys = const [],

  /// 固定在表格底部的合计行构建器。
  final TableSummaryCellBuilder? summaryBuilder,

  /// 按展示行叠加样式的构建器，可实现斑马纹、业务状态色等策略。
  final TableRowStyleBuilder? rowStyleBuilder,

  /// 完整表头单元格构建器；普通调用只配置列，组件库皮肤可用它接管分组与叶子表头。
  final TableHeaderCellBuilder? headerCellBuilder,

  /// 是否允许用户拖拽数据行底缘调整单行高度。
  final bool rowResizable = false,

  /// 是否允许用户横向拖拽表头来调整顶层列或分组的顺序。
  final bool columnReorderable = false,
  this._localSort = true,
  this._sortRequired = false,
  this._focusNode,
}) extends ChangeNotifier {
  this
    : _id = _normalizeTableId(id),
      _data = _freezeData(data),
      _columns = _copyColumns(columns),
      _rowKey = rowKey == null ? null : _TablePathReader(rowKey),
      _columnWidths = _copyExtents(columnWidths, 'columnWidths'),
      _rowHeights = _copyExtents(rowHeights, 'rowHeights'),
      _pinnedRowKeys = pinnedRowKeys.toSet() {
    if (_data.isNotEmpty) rowKeyOf(_data.first);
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
  _TablePathReader? _rowKey;
  TableSort? _sort;
  final Set<Object> _selectedRowKeys = <Object>{};
  Object? _currentRowKey;
  final Set<Object> _expandedRowKeys = <Object>{};
  Map<Object, double> _columnWidths;
  Map<Object, double> _rowHeights;
  bool _showHeader;
  TableEmptyBuilder? _emptyBuilder;
  final Set<Object> _pinnedRowKeys;
  bool _localSort;
  bool _sortRequired;
  FocusNode? _focusNode;

  Map<Object, TableRow>? _rowsByKey;
  List<TableRow>? _selectedRowsCache;
  final Map<TableRowPredicate?, _TableSelectionAggregate> _selectionAggregates =
      HashMap<TableRowPredicate?, _TableSelectionAggregate>.identity();
  late List<TableColumn> _visibleColumns;
  late List<List<TableColumn>> _visibleColumnPaths;
  late List<_TableColumnPlan> _visibleColumnPlans;
  late Map<TableColumn, _TableColumnPlan> _plansByColumn;
  _ColumnIndex? _slots;
  _TableDisplay? _display;
  Map<Object, int>? _displayIndex;
  ({List<TableRow> rows, _TableColumnPlan plan, _TableSortOrders orders})? _sortCache;

  /// 列配置每变化一次递增，进行中的表头换序据此作废。
  int _columnRevision = 0;

  /// 展示行与下标的对应关系每变化一次递增，视口据此丢弃实测行高。
  int _rowsRevision = 0;

  int _batchDepth = 0;
  bool _batchChanged = false;
  TableState? _view;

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
  set data(Iterable<TableRow> value) => _replaceRows(_freezeData(value), rowKey);

  /// 新行键只校验新数据；修复当前行时，旧位置仍须用旧行键计算。
  void _replaceRows(List<TableRow> next, String? path) {
    if (path == rowKey && listEquals(_data, next)) return;
    final reader = path == rowKey
        ? _rowKey
        : path == null
        ? null
        : _TablePathReader(path);
    if (next.isNotEmpty) reader?.keyOf(next.first);
    final currentKey = _currentRowKey;
    final previousIndex = currentKey == null ? -1 : _displayIndexOf(currentKey);
    _rowKey = reader;
    _data = next;
    _invalidateRows();
    var repaired = false;
    if (currentKey != null && !next.any((row) => rowKeyOf(row) == currentKey)) {
      final count = next.length;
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
    final key = _localSort ? _sort?.columnKey : null;
    return key == null ? null : _visibleColumnPlans.where((plan) => plan.key == key).firstOrNull;
  }

  /// 按当前排序返回 [rows] 的展示顺序；同一份数据切换方向时复用上一次排序的结果。
  List<TableRow> _sorted(List<TableRow> rows) {
    final plan = _sortPlan;
    if (plan == null || rows.length < 2) return rows;
    var cache = _sortCache;
    if (cache == null || !identical(cache.rows, rows) || !identical(cache.plan, plan)) {
      cache = _sortCache = (rows: rows, plan: plan, orders: _sortTableRows(rows, plan));
    }
    return _sort!.ascending ? cache.orders.ascending : cache.orders.descending;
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

  /// 当前列树，每一级子列都是只读列表。
  List<TableColumn> get columns => _columns;

  /// 替换完整列配置，冻结各层子列，避免外部列表变动影响表格。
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

  /// 所有已声明列的可见性；分组内也能按声明键读写。
  Map<Object, bool> get columnVisibility =>
      .unmodifiable({for (final slot in _columnIndex.entries) slot.key: slot.column.visible});

  /// 移到同级目标位置。顶层列用 [columnOrderKeys]，子列还支持声明键或「父键/子键」。
  bool moveColumnTo(Object columnKey, int targetIndex) {
    final slot = _columnIndex.byKey[columnKey];
    if (slot == null) return false;
    final target = targetIndex.clamp(0, slot.siblings.length - 1);
    if (slot.index == target) return false;
    final next = slot.siblings.toList();
    next.insert(target, next.removeAt(slot.index));
    return _editColumns({slot.siblings: next});
  }

  /// 请求内的列在各自分组内排到前面，未列出者按原顺序追加。
  /// 一次可以同时调整祖先和子列，位置均相对于变更前的列树。
  bool setColumnOrder(Iterable<Object> columnKeys) {
    final groups = <List<TableColumn>, Set<int>>{};
    for (final key in columnKeys) {
      final slot = _columnIndex.byKey[key];
      if (slot != null) (groups[slot.siblings] ??= {}).add(slot.index);
    }
    final edits = <List<TableColumn>, List<TableColumn>>{};
    groups.forEach((siblings, order) {
      order.addAll(Iterable.generate(siblings.length));
      edits[siblings] = [for (final index in order) siblings[index]];
    });
    return _editColumns(edits);
  }

  /// 更新单列或整组的可见性。身份不存在或状态不变时返回 false。
  bool setColumnVisible(Object columnKey, bool visible) {
    final slot = _columnIndex.byKey[columnKey];
    if (slot == null || slot.column.visible == visible) return false;
    return _editColumn(slot, _copyColumn(slot.column, visible: visible));
  }

  /// 翻转单列或整组的可见性。
  bool toggleColumnVisible(Object columnKey) {
    final slot = _columnIndex.byKey[columnKey];
    return slot != null && setColumnVisible(columnKey, !slot.column.visible);
  }

  /// 只有叶子列参与固定分带；传 null 取消固定。身份规则与 [moveColumnTo] 相同。
  bool setColumnFixed(Object columnKey, TableColumnFixed? fixed) {
    final slot = _columnIndex.byKey[columnKey];
    if (slot == null || slot.column.children.isNotEmpty || slot.column.fixed == fixed) return false;
    return _editColumn(slot, _copyColumn(slot.column, fixed: fixed, replaceFixed: true));
  }

  /// 行键字段路径；null 时优先读取 Map 的 id 字段，否则使用行对象本身。
  String? get rowKey => _rowKey?.path;

  /// 替换行键字段路径，选择、当前行、展开、行高和滚动定位都会改用新身份。
  set rowKey(String? value) => _replaceRows(_data, value);

  /// 当前排序状态；null 表示未排序。
  TableSort? get sortState => _sort;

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
  Set<Object> get selectedRowKeys => UnmodifiableSetView(_selectedRowKeys);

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
  set selectedRows(Iterable<TableRow> rows) => selectedRowKeys = rows.map(rowKeyOf);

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
  set expandedRowKeys(Iterable<Object> keys) => _replaceExpansion(keys.toSet());

  /// 当前展开行快照。
  List<TableRow> get expandedRows => List<TableRow>.unmodifiable([
    for (final row in _data)
      if (_expandedRowKeys.contains(rowKeyOf(row))) row,
  ]);

  /// 直接替换展开行。
  set expandedRows(Iterable<TableRow> rows) => expandedRowKeys = rows.map(rowKeyOf);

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

  /// 是否由底层根据 sortState 对数据执行本地排序；false 只保留排序状态和事件。
  bool get localSort => _localSort;

  /// 更新本地排序开关。
  set localSort(bool value) {
    if (_localSort == value) return;
    _localSort = value;
    _invalidateDisplay();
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
    bool? localSort,
    bool? sortRequired,
    FocusNode? focusNode,
  }) {
    _batchDepth++;
    try {
      if (data != null || rowKey != null) {
        _replaceRows(data == null ? _data : _freezeData(data), rowKey ?? this.rowKey);
      }
      if (columns != null) this.columns = columns;
      if (columnWidths != null) this.columnWidths = columnWidths;
      if (rowHeights != null) this.rowHeights = rowHeights;
      if (showHeader != null) this.showHeader = showHeader;
      if (emptyBuilder != null) this.emptyBuilder = emptyBuilder;
      if (pinnedRowKeys != null) this.pinnedRowKeys = pinnedRowKeys;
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
  Object rowKeyOf(TableRow row) => _rowKey?.keyOf(row) ?? row['id'] ?? row;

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
    TableColumnType.index => _indexWidthOf(column.index) + _indexPadding,
    _ => _TableColumnPlan.controlWidth,
  };

  // 序号列测宽用的文字环境与单元格左右内边距，由表格视图按生效样式同步；
  // 未挂载视图时按文本初值、零内边距估算。
  _IndexText _indexText = (
    style: Style.toTextStyle(_indexTextStyle),
    direction: .ltr,
    scaler: .noScaling,
    locale: null,
  );
  double _indexPadding = 0;
  int _indexRows = -1;
  final Map<int, double> _indexWidths = <int, double>{};

  /// 缓存的是数字区宽度，单元格内边距不参与字形测量。
  double _indexWidthOf(int first) {
    if (_indexRows != _data.length) {
      _indexRows = _data.length;
      _indexWidths.clear();
    }
    return _indexWidths[first] ??= _OrdinalGutter.measureWidth(_indexText, first, _indexRows);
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
    return _sort!.ascending ? orders.ascending : orders.descending;
  }

  /// 按指定列身份排序，默认升序；这里只记录状态，不内置业务查询。
  /// [sortRequired] 为 true 时仍可用（它只挡清除，不挡设置）。
  void sort(Object columnKey, {bool ascending = true}) => _setSort(.new(columnKey: columnKey, ascending: ascending));

  /// 清除排序。必须保持排序时忽略。
  void clearSort() => _setSort(null);

  void _setSort(TableSort? value) {
    if (!_replaceSort(value)) return;
    _persistCachedConfiguration();
    notifyListeners();
  }

  /// 恢复缓存和交互共用校验；恢复期间不能回写存储或重复通知。
  bool _replaceSort(TableSort? value) {
    if (_sort == value || (_sortRequired && value == null)) return false;
    _sort = value;
    _invalidateDisplay();
    return true;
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
  void select(TableRow row) => _select(rowKeyOf(row), true);

  /// 取消选择指定行。
  void unselect(TableRow row) => _select(rowKeyOf(row), false);

  /// 切换指定行的选择状态。
  void toggleSelection(TableRow row) {
    final key = rowKeyOf(row);
    _select(key, !_selectedRowKeys.contains(key));
  }

  void _select(Object key, bool selected) {
    if (selected ? _selectedRowKeys.add(key) : _selectedRowKeys.remove(key)) {
      _selectionChanged(key, selected ? 1 : -1);
      notifyListeners();
    }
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
  void collapseAll() => _replaceExpansion(const {});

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
  void clearColumnWidths() => columnWidths = const {};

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
  void clearRowHeights() => rowHeights = const {};

  void _commitColumnConfiguration() {
    _rebuildColumnPlans();
    _columnRevision++;
    _invalidateDisplay();
    _persistCachedConfiguration();
    notifyListeners();
  }

  /// 拖动、命令、持久化共用一份索引。冲突时顶层身份优先于声明键，最后才匹配嵌套路径。
  _ColumnIndex get _columnIndex => _slots ??= _indexColumns();

  _ColumnIndex _indexColumns() {
    final entries = <_ColumnSlot>[];
    final byKey = <Object, _ColumnSlot>{};
    final paths = <String, _ColumnSlot>{};
    final byGroup = HashMap<TableColumn, int>.identity();
    var leaf = 0;

    void visit(List<TableColumn> siblings, [int? root, String? parent]) {
      for (final (i, column) in siblings.indexed) {
        final key = _plansByColumn[column]?.key ?? _columnKeyCandidate(column, leaf);
        final slot = _ColumnSlot(siblings, i, root ?? i, key);
        entries.add(slot);
        final own = _topLevelColumnKeyOf(column, i);
        if (parent == null) byKey[own] ??= slot;
        final path = parent == null ? '$own' : '$parent/$own';
        paths[path] ??= slot;
        if (column.children.isEmpty) {
          leaf++;
        } else {
          byGroup[column] = slot.root;
          visit(column.children, slot.root, path);
        }
      }
    }

    visit(_columns);
    for (final slot in entries) {
      byKey[slot.key] ??= slot;
    }
    paths.forEach((path, slot) => byKey[path] ??= slot);
    return (entries: entries, byKey: byKey, byGroup: byGroup);
  }

  Object _topLevelColumnKeyOf(TableColumn column, int index) {
    final field = column.prop;
    if (column.key != null || field != null && field.isNotEmpty) return _columnKeyCandidate(column, index);
    return _tableColumnToken(column) ?? _columnKeyCandidate(column, index);
  }

  bool _editColumn(_ColumnSlot slot, TableColumn replacement) =>
      _editColumns({slot.siblings: slot.siblings.toList()..[slot.index] = replacement});

  /// 按原兄弟列表匹配修改；先处理子列，只复制变动分支，未动的列保留原实例。
  bool _editColumns(Map<List<TableColumn>, List<TableColumn>> edits) {
    if (edits.isEmpty) return false;
    List<TableColumn> apply(List<TableColumn> source) {
      var next = edits[source] ?? source;
      for (final (i, column) in next.indexed) {
        if (column.children.isEmpty) continue;
        final children = apply(column.children);
        if (identical(children, column.children)) continue;
        if (identical(next, source)) next = source.toList();
        next[i] = _copyColumn(column, children: children);
      }
      return listEquals(next, source) ? source : List.unmodifiable(next);
    }

    final next = apply(_columns);
    if (identical(next, _columns)) return false;
    _columns = next;
    _commitColumnConfiguration();
    return true;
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
    final tokenToKey = <String, Object>{};
    for (final slot in _columnIndex.entries) {
      final token = _tableColumnToken(slot.column);
      if (token != null && slot.column.children.isEmpty) tokenToKey[token] ??= slot.key;
    }
    final nextWidths = <Object, double>{};
    for (final entry in state.widths.entries) {
      final key = tokenToKey[entry.key];
      if (key != null) nextWidths[key] = entry.value;
    }
    if (!mapEquals(_columnWidths, nextWidths)) {
      _columnWidths = nextWidths;
      changed = true;
    }
    final key = tokenToKey[state.sortKey];
    final ascending = state.sortAscending;
    return _replaceSort(key != null && ascending != null ? .new(columnKey: key, ascending: ascending) : null) ||
        changed;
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

  void _persistCachedConfiguration() {
    final currentId = _id;
    if (!_cacheEnabled || currentId == null) return;
    final keyToToken = <Object, String>{};
    final seen = <String>{};
    final visibility = <String, bool>{};
    final fixed = <String, TableColumnFixed>{};
    for (final entry in _columnIndex.entries) {
      final column = entry.column;
      final token = _tableColumnToken(column);
      if (token == null) continue;
      visibility[token] = column.visible;
      if (column.children.isNotEmpty) continue;
      if (seen.add(token)) keyToToken[entry.key] = token;
      if (column.fixed != null) fixed[token] = column.fixed!;
    }
    final sortToken = keyToToken[_sort?.columnKey];
    _TableCacheBackend.write(
      _cacheStorageKey(currentId),
      _TableCachedState(
        order: _columns.map(_tableColumnToken).nonNulls.toSet().toList(),
        visibility: visibility,
        widths: {for (final entry in _columnWidths.entries) ?keyToToken[entry.key]: entry.value},
        fixed: fixed,
        sortKey: sortToken,
        sortAscending: sortToken == null ? null : _sort?.ascending,
      ).toMap(),
    );
  }

  /// 把指定行滚到数据区域顶部；固定行始终可见。
  /// 表格未挂载、行不存在，或等待布局期间被新定位或控制器换绑取代时返回 false。
  Future<bool> scrollTo(Object rowKey) async => _view?._scrollToRow(rowKey) ?? false;

  /// 把列配置展开成可见叶子列，并为每个叶子列确定唯一身份。
  void _rebuildColumnPlans() {
    _slots = null;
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

  void _replaceExpansion(Set<Object> next) {
    if (setEquals(_expandedRowKeys, next)) return;
    _expandedRowKeys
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

  void _attach(TableState view) {
    if (_view != null && !identical(_view, view)) {
      throw FlutterError('一个 TableController 不能同时挂载到多个 Table。');
    }
    _view = view;
  }

  void _detach(TableState view) {
    if (identical(_view, view)) _view = null;
  }

  @override
  void dispose() {
    assert(_view == null, 'TableController.dispose 前必须先从 Table 卸载。');
    _cacheReadyGeneration++;
    _releaseStorage();
    super.dispose();
  }

  // 同一 const 列可以声明多次；按位置复制，否则身份索引会把它们当成同一列。
  static List<TableColumn> _copyColumns(Iterable<TableColumn> columns) => .unmodifiable([
    for (final column in columns)
      _copyColumn(column, children: column.children.isEmpty ? const [] : _copyColumns(column.children)),
  ]);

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
    children: children ?? column.children,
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

  Map<Object, TableRow> _buildRowIndex() {
    final result = <Object, TableRow>{};
    for (final row in _data) {
      final key = rowKeyOf(row);
      if (result.containsKey(key)) throw ArgumentError.value(key, 'data', '行键必须唯一。');
      result[key] = row;
    }
    return result;
  }
}

class _TableSelectionAggregate {
  _TableSelectionAggregate(this.selectableCount, this.selectedCount);
  final int selectableCount;
  int selectedCount;
}

/// 行键和数据列共用字段解析。普通字段只查一次 Map，点路径只在配置变化时切分。
class _TablePathReader(final String path) {
  this : _segments = path.contains('.') ? path.split('.') : null;

  final List<String>? _segments;

  Object keyOf(TableRow row) => read(row) ?? (throw ArgumentError.value(path, 'rowKey', '指定的行键字段在数据行中不存在或为 null。'));

  Object? read(TableRow row) {
    if (_segments == null) return path.isEmpty ? null : row[path];
    Object? current = row;
    for (final segment in _segments) {
      if (current is! Map) return null;
      current = current[segment];
    }
    return current;
  }
}

/// 一个可见叶子列的解析结果：稳定身份、声明序下标与取值方式。
class _TableColumnPlan(
  final TableColumn column,

  /// 可见叶子列在声明顺序里的下标。
  final int index,

  /// 列的稳定身份。
  final Object key,
) {
  this : _reader = column.prop == null ? null : _TablePathReader(column.prop!);

  /// 内置 checkbox / expanded 控件列的宽度。
  static const double controlWidth = 48;

  final _TablePathReader? _reader;

  TableColumnType? get type => column.type;

  /// 内置列统一居中、定宽、不可调宽。
  bool get builtIn => column.type != null;

  TextAlign? get align => column.align ?? (builtIn ? TextAlign.center : null);

  TextAlign? get headerAlign => column.headerAlign ?? align;

  Object? valueOf(TableRow row) => _reader?.read(row);

  TableHeaderCell headerOf(TableController controller) =>
      TableHeaderCell(controller: controller, column: column, columnKey: key, columnIndex: index);

  TableCell cellOf(TableRowContext row) => .new(
    controller: row.controller,
    row: row.row,
    rowKey: row.rowKey,
    rowIndex: row.rowIndex,
    column: column,
    columnKey: key,
    columnIndex: index,
    value: valueOf(row.row),
  );
}
