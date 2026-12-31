# Table API 索引

[从两列开始](./table#basic) · [表头与排序](./table-columns) · [行列操作](./table-state) · [交互与换肤](./table-view) · [滚动定位](../../scroll/table)

组件、控制器、列与构建上下文来自 `package:core_widgets/base_widgets.dart`；显式声明事件类型时从 `event.dart` 引入 `TableEvent`、`TableSelectionChange`，皮肤类型从 `style.dart` 引入 `TableStyle`、`Style`，主题键 `Tokens` 从 `cores.dart` 引入。避免与 Flutter 的同名 `Table`、`TableRow` 混用。

## Table：挂载与默认控件 {#view}

| 参数 | 作用 |
| --- | --- |
| `key`、`controller` | 前者是 Widget 身份；后者必传，持有配置、数据、交互状态。一个控制器同一时间只能挂一张表 |
| `style`、`event` | [显式皮肤](#style)与[用户交互回调](#events)。不传皮肤才会读取祖先的 `Tokens.table` |
| `immediateTap` | 默认 false，单双击互斥。true 时不为双击延迟首次单击，第二次按下即可触发行双击 |
| `icons`、`unsortedIcon` | 前者是 `check`、`remove`（半选）、`expand`、`ascending`、`descending` 组成的记录。后者为未排序的提示，默认不画 |
| `labels` | 读屏记录：`selectAll`、`select`、`details`、`ascending`、`descending`。行选择和展开文案会附加从 1 开始的展示行号 |
| `checkboxBuilder`、`expandButtonBuilder`、`sortHeaderBuilder` | 分别接收已有的 `Checkbox`、`Button`、`Div`，返回一个 Widget。[保留事件的装饰方式](./table-view#skin) |

## TableController：数据与配置 {#controller}

控制器是 `ChangeNotifier`。用 `useMemoized` 或页面 State 长期持有；挂载后不要每次 build 都新建。自己注册的 `addListener` 应配对 `removeListener`。视图卸载后由创建方调用 `dispose()`，外部 `focusNode` 也由其创建方释放。

| 构造参数 / 可写属性 | 默认值、读取方式和限制 |
| --- | --- |
| `data` | 默认空。每行 `TableRow` 是 `Map<String, Object?>`。传入 List 只包裹为只读视图，不深复制；请替换被修改的 Map 和集合 |
| `rowKey` | 标识行的字段或点路径，值应唯一且非空。未声明时取 `id`，再回退到行对象。`rowKeyOf(row)` 取键，`rowByKey(key)` 查当前数据，找不到返回 null |
| `columns`、`showHeader` | 列树默认空，表头默认显示；可在不重建控制器的情况下替换树或隐藏表头 |
| `emptyBuilder`、`summaryBuilder` | 空数据时构建占位；有数据时逐列构建底部合计。[筛选和合计](./table#stock) |
| `rowStyleBuilder`、`headerCellBuilder` | 按行补充样式；按表头作用域返回完整格子。见[构建上下文](#builders) |
| `rowResizable`、`columnReorderable` | 默认都为 false；控制行下缘拖高与表头拖动换序。拖宽另用 `TableStyle.columnResizable` |
| `columnWidths`、`rowHeights` | 键到逻辑像素的覆盖映射，默认空，可整体替换。尺寸应为有限正数 |
| `pinnedRowKeys`、`focusNode` | 默认无固定行、无外部焦点节点。固定区保持传入数据次序；提供焦点节点后可用方向键、首尾键、翻页键选当前行 |
| `localSort`、`sortRequired` | 默认 true、false。分别决定本地重排和是否允许清除，详见[排序](#sort) |
| `id`、`cacheEnabled` | 默认 null、false。去掉首尾空白，空 ID 视为未设置。仅两项都有效才持久化。[缓存的保存范围与清除](./table-state#layout) |

`update(...)` 可批量替换上述除 `id`、`cacheEnabled` 外的构造项，把多次变化合成一次通知。传 null 表示不修改；清掉可空设置要直接赋值。行键和数据同时改变时用这一方法，避免用新键检查旧行。

```dart
table.update(
  rowKey: 'order.id',
  data: nextOrders,
  pinnedRowKeys: const [],
  showHeader: true,
);
table.emptyBuilder = null;
```

替换 `data` 不自动丢弃选择键、展开键和排序。当前行消失时会尝试保留原展示位置，空数据则清空当前行。

## TableColumn：字段与渲染 {#column}

| 列参数 | 行为和示例 |
| --- | --- |
| `key`、`prop`、`title` | 依次是业务身份、数据路径、表头显示内容。列键优先显式 key，其次非空 prop，否则可能依赖标题和位置。重排和缓存请给稳定身份 |
| `type` | null 为普通列。`TableColumnType` 提供 `.index`、`.checkbox`、`.expanded`，可用 `values` 和 `name` 枚举；它不是 Dart enum |
| `index`、`indexTextAlign` | 序号默认从 1 开始，整数指定起始值，也可传 `(TableCell cell) => ...`。数字在测量宽度内默认居中。`align` 决定整体位置 |
| `width`、`minWidth`、`flex` | 正数。固定宽、最小宽和剩余空间权重。普通列需要自适应时用 `flex` 配合下限；内置列由表格定宽 |
| `fixed`、`visible`、`resizable` | `TableColumnFixed.left` 或 `.right`，null 不固定；默认可见。普通列调宽开关默认跟随皮肤，内置列不可调宽 |
| `align`、`headerAlign` | 正文对齐；表头未声明时沿用正文策略。内置列默认居中 |
| `children` | 默认空，非空形成多级表头。只有可见叶子读数据，详见[分组示例](./table-columns#headers) |
| `headerStyle`、`headerBuilder` | 该列表头附加样式与内容。自定义标题优先于内置表头与 `title`；接管复选框表头时要自行保留全选 |
| `showOverflow`、`cellStyleBuilder` | true 让正文单行省略；动态样式按格叠加。需要长文字增高时配合 `autoRowHeight` |
| `slotBuilder`、`formatter` | 自定义单元格优先于文本格式化；展开列的插槽是详情区，保留箭头。格式化不修改原值 |
| `tagOptions` | `List<TableTagOption>`。`value` 必传，`label`、`type`、`color`、`style`、`meta` 为业务元数据。需自行匹配和渲染，见[状态列](./table-columns#tags) |
| `selectable`、`expandable` | `TableRowPredicate`，只限制对应行内控件，不替程序命令做鉴权 |
| `sort`、`initialSortAscending` | 默认 false、true。开启表头排序及指定首次点击方向；初始方向不会主动执行一次排序 |
| `sorter`、`sortField` | `Comparator<TableRow>` 比较整行，优先于默认原值比较。`sortField` 供应用映射远程字段，不自动查询 |

### 列信息、排列与尺寸

| 控制器成员 | 怎么用 |
| --- | --- |
| `visibleColumns`、`columnOrderKeys`、`columnVisibility` | 可见叶子、顶层顺序、全部声明列的显隐映射；不要按同一套下标解读 |
| `columnKeyOf(column, index)`、`valueOf(row, column)` | 解析列键和原始值。字段按点路径读取，不经过格式化器 |
| `columnWidthOf`、`columnMinWidthOf` | 声明或内置宽度、声明下限；不等于布局后的弹性宽度。内置列最小宽查询返回 null |
| `columnAlignOf`、`columnResizableOf` | 读取列自身及内置类型的对齐、调宽策略，普通列返回 null 时仍可能由皮肤补足 |
| `moveColumnTo(key, index)`、`setColumnOrder(keys)` | 移至目标下标或按给定身份排序，其余追加。同组子列可用 `父键/子键`。返回是否有变化 |
| `setColumnVisible(key, visible)`、`toggleColumnVisible(key)` | 设置或翻转列、整组的可见性。隐藏不等于删除定义 |
| `setColumnFixed(key, direction)` | 只改叶子列，传 null 取消固定。对组头或无效身份返回 false。[列管理](./table-state#columns) |
| `setColumnWidth(key, width)`、`resetColumnWidth(key)`、`clearColumnWidths()` | 写入覆盖、清掉单个、清掉全部。布局只读取普通列的宽度覆盖 |
| `setRowHeight(key, height)`、`resetRowHeight(key)`、`clearRowHeights()` | 同样按行键改高，不受排序位置影响 |
| `clearCachedConfiguration()` | 删除当前表格 ID 的持久配置，不重置正在用的布局 |

## 排序和行状态 {#sort}

| 成员 | 行为 |
| --- | --- |
| `sortState`、`sortColumnKey`、`sortAscending` | 没排序时均为 null。`TableSort` 含 `columnKey` 和 `ascending` |
| `sort(key, ascending: true)`、`clearSort()` | 设置方向或清除。`sortRequired` 只拦清除，不会自动选列。程序命令不会触发事件 |
| `sortedRows(rows)` | 返回排序后的只读快照。无排序、关闭本地排序或目标列不可见时保持输入顺序。升降序都稳定；默认按数字、同类型可比较值或字符串比较，升序时 null 在最后。[服务端排序](./table-columns#sort) |
| `currentRowKey`、`currentRow` | 可按键或按行设置，传 null 清除。和复选框不是同一状态 |
| `selectedRowKeys`、`selectedRows` | 可按键集合或行集合整体替换。前者可跨页，后者只返回当前数据中命中的行 |
| `selectedRowCount` | 当前数据中的选中行数，不构建选中行列表。跨页总数用 `selectedRowKeys.length` |
| `isSelectable(row, [column])`、`isSelected(row)` | 传选择列才能运行该列谓词。一个查询资格，一个查询结果 |
| `select(row)`、`unselect(row)`、`toggleSelection(row)` | 增加、移除、翻转单行选择。参数是行对象，不是行号 |
| `hasSelectableRows`、`selectionState` | 可传 `where`。无符合行或没有选中时 `TableSelectionState.none`，部分为 `.partial`，全部为 `.all` |
| `selectAll`、`unselectAll`、`toggleAllSelection`、`clearSelection()` | 前三者接受 `where`。全选追加符合条件的键；无条件取消或清空会移除全部键 |
| `expandedRowKeys`、`expandedRows` | 同样可分别按键或行替换，后者只返回当前数据中命中的行 |
| `isExpanded(row)`、`expand(row)`、`collapse(row)`、`toggleExpansion(row)`、`collapseAll()` | 查询与管理行详情。程序操作先自行检查 `expandable`。[行状态实验](./table-state#rows) |
| `scrollTo(rowKey)` | 返回 `Future<bool>`，将目标滚到数据区顶部；固定行已可见。未挂载、键不存在或定位被取代时返回 false。[长表定位](../../scroll/table) |

## 构建函数与上下文 {#builders}

| 回调类型 | 参数与返回值 |
| --- | --- |
| `TableRowPredicate` | `(TableRow) → bool`，供可选、可展开和批量条件使用 |
| `TableHeaderBuilder` | `(context, TableHeaderCell) → Object?`，只替换标题。上下文有 `controller`、`column`、`columnKey`、`columnIndex`；组头下标为 -1 |
| `TableHeaderCellBuilder` | `(context, TableHeaderCellScope) → Widget`。读 `header`、`content`、`defaultCell`、`isGroup`、`columnSpan`；`sortable`、`sorted`、`ascending` 与 `toggleSort`、`sort`、`clearSort` 描述可用操作，不能执行的回调为 null |
| `TableCellBuilder`、`TableCellFormatter`、`TableCellStyleBuilder` | 分别为 `(context, cell) → Object?`、`(value, cell) → Object?`、`(cell) → Style?`。`TableCell` 包含控制器、列和行、对应的键和下标、原值 `value` |
| `TableRowStyleBuilder` | `(TableRowContext) → Style?`。行上下文有 `controller`、`row`、`rowKey`、`rowIndex`，展示下标从 0 开始，不是排序前的位置 |
| `TableSummaryCellBuilder` | `(context, TableSummaryCell) → Object?`。有 `controller`、`column`、`columnKey`、`columnIndex` 和原数据 `data`，不是已勾选或仅可见的行 |
| `TableEmptyBuilder` | `(context, controller) → Object?`。可读控制器区分状态，返回文字或自定义 Widget |

## TableEvent：只报告用户交互 {#events}

[点按、拖动并查看十二种事件](./table-view#events)。所有回调都可选。

| 分类 | 回调签名 |
| --- | --- |
| 排序 | `onSort(TableSort)`、`onClearSort()` |
| 选择 | `onSelectionChanged(TableSelectionChange)`：含 `controller`、`row`、`selected`、`selectedRowKeys`、`selectedRows`。表头操作的行和单行结果为 null |
| 当前行与详情 | `onCurrentChanged(TableRow?)`、`onExpansionChanged(TableRow, bool)` |
| 点击 | `onRowTap(TableRowContext)`、`onRowDoubleTap(TableRowContext)`、`onRowSecondaryTap(TableRowContext, Offset)`、`onCellTap(TableCell)` |
| 布局提交 | `onColumnOrderChanged(List<Object>)`、`onColumnWidthsChanged(Map<Object, double>)`、`onRowHeightsChanged(Map<Object, double>)` |

## TableStyle：尺寸和结构面 {#style}

[切换显式样式与主题](./table-view#skin)。`TableThemeData.merge` 逐项合并 `rowStyle`、`currentRowStyle`、`headerStyle`；`TableStyle.copyWith` 省略字段保持原值，可空字段传 null 清除。

| 字段 | 默认或作用 |
| --- | --- |
| `height`、`rowHeight`、`headerHeight` | 默认按内容和父级上限布局，行高 40，表头高度跟随行高。大表应给有限高度 |
| `autoRowHeight` | 默认 false。开启后行高作为下限；可见行要挂载所有列参与测量，宽表不再只布局横向可见列 |
| `cellPadding`、`cellHorizontalPadding`、`minColumnWidth` | 默认左右各 12；只读值为左右总和；普通列默认最小宽度 80 |
| `columnResizable`、`resizeHitSize`、`controlHitSize` | 普通列调宽默认关闭；拖动热区 8，行内控件命中尺寸 28 |
| `border`、`frame`、`table` | 外框默认关闭。开启时把 frame 合到根节点 table 上 |
| `gridLines`、`horizontalGridLines`、`verticalGridLines` | 总开关默认 true；分轴开关默认 null，跟随总开关 |
| `rowDivider`、`columnDivider` | 横线默认来自数据行与详情下边框；未配置列分隔样式时，即使启用纵线也不画 |
| `header`、`groupHeader`、`headerCell`、`draggingHeaderCell` | 表头行、分组头、标题格、换序时的背景。分组和拖动默认沿用 header，标题格默认沿用 cell |
| `row`、`cell`、`stripe`、`stripeRow` | 行与单元格基础样式。斑马纹默认关闭，开启后叠加到奇数展示下标的行 |
| `highlightCurrentRow`、`currentRow`、`expanded`、`summary` | 当前行高亮默认开启，另设当前行、展开区和底部合计行外观 |
| `empty`、`emptyHeight`、`loading`、`loadError` | 空态高度默认两倍行高。后两项只声明加载与失败外观，表格不会发请求或自动进入这些状态 |
| `fixedDividerColor`、`fixedDividerWidth`、`fixedColumnShadow` | 固定区边界色、宽度（默认 1）和阴影列表 |
| `selection`、`selectionActive`、`sort`、`sortActive`、`expand` | 复选框及激活态、排序标记及激活态、展开按钮 |
| `resize`、`rowResize` | 列和行拖动热区的样式，可通过 `onHover` 提示可拖动 |

加载中的空表可由业务层直接选用皮肤。下例的 `pending` 和 `failed` 由请求层提供；状态改变后重新设置构建器。数据非空时要保留旧数据并覆盖提示，请在表格外组合自己的加载层。

```dart
const skin = TableStyle(emptyHeight: 96);
table.emptyBuilder = (_, _) => Div(
  style: pending ? skin.loading : failed ? skin.loadError : skin.empty,
  child: pending ? 'Loading…' : failed ? 'Try again' : 'No rows',
);
```
