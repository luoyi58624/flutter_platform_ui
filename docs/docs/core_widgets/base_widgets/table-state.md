# 行列操作与布局缓存

[表格入门](./table) · [表头与排序](./table-columns) · [事件与样式](./table-view) · [完整 API](./table-api)

## 列管理：显隐、重排和左右固定 {#columns}

点 **Show zone**，滚到最右查看新列。点 **Time first**，再在 **ID left** 和 **ID right** 之间切换。观察底部声明顺序和屏幕位置的区别。点 **Free ID** 取消固定，**Reset** 恢复初始列定义和列宽。

<flutter-preview name="baseTableColumns" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/table_columns.dart#usage [Usage]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/base_widgets/table_columns.dart [Full example]

:::

</flutter-preview>

- `columns` 是声明树，`visibleColumns` 只列出可见叶子，`columnOrderKeys` 只列顶层，且包含隐藏的 Zone。固定方向决定屏幕分区，不等于修改声明顺序。
- `columnReorderable` 允许拖动表头。程序调用 `setColumnOrder(['time', 'code'])` 时，未列出的列保持相对顺序追加。只移动一列用 `moveColumnTo`。对分组内部可用 `week/high` 这种路径，目标下标相对于父组。
- `setColumnVisible` 明确指定结果；`toggleColumnVisible` 适用于切换。`setColumnFixed` 的第二个参数是 `.left`、`.right` 或 `null`，只能对叶子列使用。身份不存在或没有发生改变时，这些命令返回 false。
- 示例给普通 ID 列单独设了 `resizable: false`。即使全表允许调整宽度，ID 仍不可拖宽。

## 拖动尺寸，销毁后再恢复 {#layout}

先点 **Cache** 启用本示例的本地配置存储。拖动 Box 表头右缘和第 21 行底边，或者点 **Wider → Taller**。排序后点 **Reopen**，用相同的 `id` 创建全新控制器。比较列宽、行高和排序。最后点 **Forget** 清掉配置并关闭缓存。不点 Cache 直接重开时，所有修改都会重置。

<flutter-preview name="baseTableLayout">

::: code-group

<<< @/../lib/examples/base_widgets/table_layout.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_layout.dart#commands [Commands]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/base_widgets/table_layout.dart [Full example]

:::

</flutter-preview>

| 操作 | 正在使用的表格 | 用相同身份重开 |
| --- | --- | --- |
| 改列宽、列显隐、顶层顺序、叶子固定方向或排序 | 立即更新 | 缓存启用且对应列仍存在时恢复 |
| 改行高、当前行、选择、展开、固定行或数据 | 立即更新 | 不从列配置恢复 |
| `resetColumnWidth('id')` / `resetRowHeight(21)` | 删除这一列或这一行的覆盖值 | 回到列声明或默认行高 |
| `clearCachedConfiguration()` | 不改变眼前状态 | 之前的配置被删除；示例随即重开，避免后续修改重新写入 |

`id` 是整张表的持久化身份，不是 `rowKey`。不同业务表、账号和不兼容的列版本要区分身份。建议使用明确的字符串列键，避免用位置识别。缓存默认关闭；启用后首次打开可能异步恢复，存储不可用时只在内存保留最近的修改。设置非空 `id` 启用持久化；切换或移除 `id` 不清理以前的快照。要删除当前存档请先调用 `clearCachedConfiguration()`。

宽高覆盖用业务键，不用显示下标。`columnWidthOf` 是声明或内置列测量宽度，`columnWidths` 才是手工覆盖值；弹性列最终尺寸还取决于父级可用空间。

## 勾选、当前行、固定行和详情互相独立 {#rows}

初始命令以座位 1 为目标。点击座位名称切换当前行，或者点 **Focus** 后用上下键、Home、End、Page Up、Page Down 导航。试试 **Pick → Details → Pin → All / none**，再点 Locked。

<flutter-preview name="baseTableRows">

::: code-group

<<< @/../lib/examples/base_widgets/table_rows.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_rows.dart#commands [Commands]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/base_widgets/table_rows.dart [Full example]

:::

</flutter-preview>

| 状态 | 哪里读 | 怎样改变 |
| --- | --- | --- |
| 当前行 | `currentRowKey`、`currentRow` | 点击普通单元格、键盘导航或给 `currentRowKey` 赋值。高亮样式是 `TableStyle.currentRow`，设为 null 关闭；没有行事件和焦点节点时，表格不会为了高亮而接管点击 |
| 勾选 | `selectedRowKeys`、`selectedRows` | `select`、`unselect`、`toggleSelection`；表头三态用 `selectionState(where: ...)` |
| 详情 | `expandedRowKeys`、`expandedRows` | `expand`、`collapse`、`toggleExpansion`、`collapseAll`。详情渲染见[编辑订单](./table#notes) |
| 固定行 | `pinnedRowKeys` | 传一组行键；固定区保持原数据次序，正文区独立排序。大表可[按键定位](../../scroll/table) |

Locked 可以成为当前行，但不能勾选和展开。`selectable`、`expandable` 约束内置控件；业务按钮必须同样检查规则。批量操作显式传入选择条件，才能与表头结果一致。比如只清除当前可选的勾选，不动其他键：

```dart
final allowed = table.columns.first.selectable;
table.unselectAll(where: allowed);
```

`unselectAll()` 不传条件会清空全部选择，包括被筛掉的键。Open 的两个数分别表示当前数据里展开的行数、保存的全部展开键数。切换数据集时另见[保留选择并重算合计](./table#stock)。

如果页面恢复时要直接打开某行，可按键找回当前数据对象再展开。要限制为只展开这一行，设置 `table.expandedRowKeys = [table.rowKeyOf(row)]`。

```dart
final row = table.rowByKey(2);
if (row != null && (table.columns[1].expandable?.call(row) ?? true)) {
  table.expand(row);
}
```
