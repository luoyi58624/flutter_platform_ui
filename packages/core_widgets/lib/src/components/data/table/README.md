# Table

行内操作由应用通过 `Div` 和 `Event` 组合。

从 `package:core_widgets/base_widgets.dart` 导入表格，布局组件使用 `cores.dart`，`Event`、`TableEvent` 和 `TableSelectionChange` 使用 `event.dart`，`TableStyle` 和 `Style` 使用 `style.dart`。表格提供三个主 API。

| API | 职责 |
| --- | --- |
| TableController | 数据、列、选择 / 排序 / 展开等运行状态与全部命令，也承载表头、空态、合计等内容构建器 |
| TableStyle | 外观与尺寸，包括表格高度、行高、网格线和各结构面的样式 |
| Table | 把前两者画出来；`event` 接收用户交互，上层可用 `icons`、`unsortedIcon`、`labels` 注入图标与读屏文案 |

选择列与展开列默认复用 `Checkbox` 和 `Button`。品牌库可通过 `checkboxBuilder` 和 `expandButtonBuilder` 接入自己的复选框和图标按钮，沿用传入的状态、读屏名称和事件。排序与拖拽共用表头热区，使用 `sortHeaderBuilder` 装饰整个表头单元格。

外部控制器长期持有，先卸载表格再 dispose。

表格不依赖国际化服务，也不要求注册 delegate。复选框区分未选、混合和全选；展开控件提供展开状态，带排序的表头提供当前排序方向。列标题、自定义内容和空态文案均由调用方提供，空态通过 `emptyBuilder` 定义。在 RTL 下，各固定带内的显示顺序镜像，左、右固定仍指物理方位，不改写控制器中的列顺序。

表格使用一个纵向 `Scroll`，通过 `overflowX` 允许超宽列。固定表头、固定行与合计由表格在 `builder` 内围绕正文视口排列，数据行是实际滚动内容。有限窗口内只挂载可见行；定高行只挂载固定列与当前列窗口，自适应行高需要测量整行。两条滚动条悬浮在数据区，不占布局空间。纵向滚动条位于数据区右侧，横向滚动条贴在数据区下沿、合计行上方。

## 数据、列与单元格

```dart
final controller = TableController(
  rowKey: 'id',
  data: [{'id': 1, 'name': 'Alice', 'score': 95}],
  columns: [
    TableColumn(type: TableColumnType.index, title: '序号'),
    TableColumn(prop: 'name', title: '姓名', width: 140, fixed: TableColumnFixed.left),
    TableColumn(
      prop: 'score', title: '得分', sort: true,
      formatter: (value, cell) => '$value 分',
      cellStyleBuilder: (cell) => const Style(color: Color(0xff2196f3)),
    ),
    TableColumn(
      key: 'actions', title: '操作',
      slotBuilder: (_, cell) => Div(event: Event(onTap: (_) {}), child: '查看 ${cell.row['name']}'),
    ),
  ],
);
Table(controller: controller, style: const TableStyle(height: 320));
```

| 列配置 | 说明 |
| --- | --- |
| key / prop / title | 稳定身份、Map 取值字段、表头；prop 支持点路径 |
| width / minWidth / flex | 普通列定宽或按权重分剩余宽；内置列统一定宽，index 随序号位数自适应 |
| fixed / visible | 左右固定、显隐 |
| formatter / slotBuilder | 格式化值或返回完整内容；cell 包含 row、rowKey、rowIndex、column、value 等 |
| headerBuilder / headerStyle / headerAlign | 表头内容与外观；controller.headerCellBuilder 可接管完整表头单元格 |
| align / cellStyleBuilder / showOverflow | 单元格对齐、数据驱动样式、溢出配置 |
| children | 分组表头，叶子列参与数据区域 |

rowKey 需要对应唯一稳定值；需要选择、展开、重排数据时不要用临时下标作为业务身份。

`TableStyle.height` 给定表格高度，表头、固定行与合计行钉在两端，数据行在中间滚动。不传时按内容高度排版：父级给了高度上限就最多占到上限、超出部分滚动；父级高度无界（例如放在纵向滚动容器里）时全部数据行依次排开，此时不做行虚拟化。

## 选择、当前行与展开

```dart
final controller = TableController(
  rowKey: 'id',
  data: [{'id': 1, 'name': 'Alice'}],
  columns: [
    TableColumn(type: TableColumnType.checkbox, selectable: (row) => row['id'] != 0),
    TableColumn(
      type: TableColumnType.expanded,
      slotBuilder: (_, cell) => Text('详情：${cell.row['name']}'),
    ),
    TableColumn(prop: 'name', title: '姓名'),
  ],
);
Table(
  controller: controller,
  style: const TableStyle(height: 240),
  event: TableEvent(
    onSelectionChanged: (_) => debugPrint('${controller.selectedRowKeys}'),
    onExpansionChanged: (row, expanded) => debugPrint('$expanded'),
    onRowTap: (row) => debugPrint('${row.rowKey}'),
  ),
);
Div(event: Event(onTap: (_) => controller.selectAll()), child: '全选');
```

| 控制器 API | 用途 |
| --- | --- |
| selectedRowKeys / selectedRows | 读取或替换选中集合 |
| selectedRowCount | 当前数据中的选中行数，不构建选中行列表；含跨页选择的总数用 selectedRowKeys.length |
| select / unselect / toggleSelection | 操作单行，入参为业务行 Map |
| selectAll / unselectAll / toggleAllSelection / clearSelection | 批量选择；前三者支持 where 过滤 |
| selectionState / isSelected | 表头三态与单行状态 |
| currentRow / currentRowKey | 当前行，与多选集合独立 |
| expand / collapse / toggleExpansion / collapseAll | 展开操作；expandedRowKeys / expandedRows 读写集合 |
| scrollTo(rowKey) | 把业务行滚到数据区域顶部，返回是否成功 |

checkbox 列的 selectable、expanded 列的 expandable 控制每行是否允许操作。TableEvent 里都是用户交互事件；程序化操作后监听 controller 获取变化。onCurrentChanged、onRowDoubleTap、onRowSecondaryTap、onCellTap 分别接当前行、双击、右键和单元格事件。

给 `controller.focusNode` 一个焦点节点后，表格进入键盘遍历：方向键、Home / End、翻页键按展示顺序移动当前行并把它滚进视口。只在表格本身有主焦点时导航；编辑单元格中的光标移动和输入法操作不会顺带切换行。

排序、筛选和固定行变更时，请为编辑行提供稳定的 `rowKey`，不要使用显示下标。仍存在且持有焦点的编辑行将随重排移动到可见区；不为整张表保留离屏编辑器。主动滚出视口或过滤掉这一行后，编辑器仍可回收。需要跨卸载保留的草稿由应用持有。

## 排序与远程数据

```dart
final controller = TableController(
  rowKey: 'id', localSort: false,
  data: [{'id': 1, 'name': 'Alice'}],
  columns: [TableColumn(prop: 'name', title: '姓名', sort: true, sortField: 'user_name')],
);
Table(
  controller: controller,
  style: const TableStyle(height: 240),
  event: TableEvent(
    onSort: (sort) {
      // 用 sort.columnKey / ascending 请求服务端，再替换 controller.data。
    },
    onClearSort: () {},
  ),
);
```

默认 localSort 为 true；列的 sorter 可自定义本地比较器，initialSortAscending 控制首次排序方向，sortRequired 禁止清空排序。外部分页先对完整数据调用 `controller.sortedRows(rows)` 再截页，避免只排序当前页。

## 配置更新与尺寸持久化

```dart
final controller = TableController(
  id: 'users', cacheEnabled: true, rowKey: 'id',
  data: [{'id': 1, 'name': 'Alice'}],
  columns: [TableColumn(prop: 'name', title: '姓名', resizable: true)],
  columnReorderable: true,
);
controller.data = [...controller.data, {'id': 2, 'name': 'Bob'}];
controller.setColumnWidth('name', 180);
controller.setRowHeight(1, 48);
Table(controller: controller, style: const TableStyle(height: 320));
```

- data、columns 用新集合替换，或用 update 批量更新；不要直接修改只读配置集合。
- setColumnVisible / toggleColumnVisible、setColumnFixed、setColumnOrder / moveColumnTo 调整列配置。
- setColumnWidth / resetColumnWidth / clearColumnWidths；setRowHeight / resetRowHeight / clearRowHeights 管理尺寸，rowResizable 开启行高拖动，columnReorderable 开启表头拖拽换序。
- showHeader、emptyBuilder、pinnedRowKeys、summaryBuilder、rowStyleBuilder、headerCellBuilder 分别控制表头、空态、固定行、合计、行样式与完整表头单元格。
- id + cacheEnabled 启用配置缓存，使用项目 ElStorage 配置；clearCachedConfiguration 清除当前表缓存。
- 用户拖动事件为 TableEvent 的 onColumnOrderChanged / onColumnWidthsChanged / onRowHeightsChanged，都在拖动结束时触发一次。

通过 `Table.style` 传入 `TableStyle` 配置外观，也可以在自己的 Widget 中按主题构建样式后传入；基于一份预设做局部调整用 `copyWith`，例如 `style.copyWith(height: 320, stripe: true)`。`autoRowHeight` 让数据行按单元格内容自动增高，开启后每个可见行会挂载全部列。

## 相关测试

[排序、行高和选择](../../../../../test/src/base_widgets/data/table/table_test.dart) · [编辑行重排、焦点与输入法](../../../../../test/src/base_widgets/data/table_identity_test.dart)
