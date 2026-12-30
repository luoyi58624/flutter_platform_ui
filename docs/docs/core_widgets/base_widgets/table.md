# Table 表格

从 `package:core_widgets/base_widgets.dart` 导入 `Table` 和 `TableController`。用控制器声明数据和列，再交给表格展示。下例的 `id` 不需要显示在表里，它用来识别同一条路线。即使用户重新排序，编号 46 仍指向 Park。

## 按任务找示例

| 想解决的问题 | 入口 |
| --- | --- |
| 入门与业务组合 | [两列数据](#basic) · [自定义单元格](#cells) · [筛选与合计](#stock) · [展开后编辑](#notes) |
| 自定义列 | [分组表头](./table-columns#headers) · [状态标签与溢出](./table-columns#tags) · [本地与服务端排序](./table-columns#sort) |
| 用控制器操作表格 | [显隐与冻结](./table-state#columns) · [尺寸与配置恢复](./table-state#layout) · [勾选、当前行与展开](./table-state#rows) |
| 交互和外观 | [全部事件日志](./table-view#events) · [主题、网格与内置控件](./table-view#skin) · [加载、失败与空结果](./table-view#states) · [固定行列和大表定位](../../scroll/table) |
| 查参数、默认值和方法 | [Table API 索引](./table-api) · [Material 2 表格](../../material2_ui/data#table) |

## 从两列数据开始 {#basic}

点 **Distance**。第一次点击后，3 km 的 Park 排在 12 km 的 Lake 前面。再点两次，观察降序和清除排序。

<flutter-preview name="baseTableBasic" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/table_basic.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_basic.dart [Full example]

:::

</flutter-preview>

- `rowKey: 'id'` 指定业务键字段，每行的值都要唯一且非空。不要用排序后的行号作为键。
- `prop: 'route.name'` 从嵌套的 Map 取值。距离列保留数字，`formatter` 只给显示值加上单位，所以本地排序比较的是 3 和 12。
- 组件重建时保留同一个控制器。示例用 `useMemoized` 创建，离开页面时用 `useEffect` 释放。只更新数据时，给 `table.data` 赋一份新集合即可。

## 勾选、排序与单元格样式 {#cells}

勾选 Photo，再点 **KB**，看勾选框跟着哪一行移动。拖动表头分隔线调整列宽，文件名列会分配剩余空间。

<flutter-preview name="baseTable">

::: code-group

<<< @/../lib/examples/base_widgets/table.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/table.dart [Full example]

:::

</flutter-preview>

需要自定义组件时用 `slotBuilder`。这里用 `SizeCell` 区分大于 100 KB 的文件。只改颜色或字重也可以用 `cellStyleBuilder`；只改文字用 `formatter`。同一普通列同时提供 `slotBuilder` 和 `formatter` 时，表格直接使用前者的返回值。

`TableStyle` 控制斑马纹、表头外观、行高和拖动调宽。普通列用 `width` 固定宽度，或用 `flex` 分配剩余空间并用 `minWidth` 设下限。复选框、展开箭头等内置列由表格定宽。

## 筛选库存，保留勾选并重算合计 {#stock}

点表头复选框全选，再依次点 **Low → Over 20 → All**。库存为 0 的 Pad 不可勾选。下方的 **Picked** 分别显示「当前数据中的已选行数 / 全部已选键数」。

<flutter-preview name="baseTableStock">

::: code-group

<<< @/../lib/examples/base_widgets/table_stock.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_stock.dart#filters [Filters and selection]

<<< @/../lib/examples/base_widgets/table_stock.dart [Full example]

:::

</flutter-preview>

| 全选后的操作 | 当前数据 | Picked | 合计 |
| --- | --- | --- | --- |
| All | Pen、Ink、Pad | 2 / 2 | 17 |
| Low（小于 5） | Ink、Pad | 1 / 2 | 3 |
| Over 20（大于 20） | 无匹配 | 0 / 2 | 不显示 |
| 回到 All | 三行全部恢复 | 2 / 2 | 17 |

筛选每次都从完整的 `stock` 取数，再替换 `table.data`。用 `table.selectedRowCount` 读取当前数据中的选中行数，不需要构建整份选中行列表；`table.selectedRowKeys.length` 还包含被筛掉的键。点 **Clear** 调用 `clearSelection()`，连隐藏的勾选也会清掉。

`summaryBuilder` 按列构建合计。`cell.data` 包含当前数据中的所有行，包括固定行，不限于已选行或屏幕内的行。要只合计当前勾选的库存，可以把求和的数据源换成 `cell.controller.selectedRows`。数据为空时由 `emptyBuilder` 展示空态。

如果只关心用户勾选，使用 `Table.event` 的 `onSelectionChanged`。例子还需要响应程序清空和切换数据，因此只让计数区通过 `useListenable(table)` 监听控制器。表头全选会遵守列的 `selectable`；自己调用 `selectAll(where: ...)` 时要传入相同的筛选条件。

## 展开订单，用 Editable 编辑备注 {#notes}

先点 **ID** 升序排列，再点订单 17 左边的箭头。把 Side door 改成两行，点 **Save**。重新展开，检查订单 17 的备注是否保留、订单 42 是否仍是 Ring twice。

<flutter-preview name="baseTableNotes">

::: code-group

<<< @/../lib/examples/base_widgets/table_notes.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_notes.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/table_notes.dart [Full example]

:::

</flutter-preview>

1. `type: .expanded` 保留内置箭头，`slotBuilder` 构建整行下方的详情。`autoRowHeight: true` 让正文行随备注增高，`rowHeight` 此时是最小高度。
2. [Editable](../editable#checkpoint) 用现有备注初始化。输入期间只修改草稿；保存时读取 `EditableState.text`，按 `cell.rowKey` 找回原记录，替换这一个 Map，再收起详情。排序后的 `cell.rowIndex` 不是源数据下标。
3. 未保存就收起会丢弃这份草稿。大表中离屏行也可能卸载；需要跨卸载保留草稿时，在表格外按行键保存。

数据达到上千行时，给表格有限的高度，再看[如何固定行列、按业务键跳转并保留横向位置](../../scroll/table)。
