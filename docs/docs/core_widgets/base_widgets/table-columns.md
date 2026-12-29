# 表头、单元格与排序

[表格入门](./table) · [行列操作](./table-state) · [事件与样式](./table-view) · [完整 API](./table-api)

## 分组表头与定向排序 {#headers}

看 **This week (2)**。点 **Low** 隐藏最低温，括号变成 1；再次显示后，点 **Reverse** 把最高温移到组内第一列。点 **High °C** 循环切换排序，或用 ↑、↓ 直接指定方向，× 清除。窄屏可以横向滚到右侧。

<flutter-preview name="baseTableHeaders" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/table_headers.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_headers.dart#implementation [Implementation]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/base_widgets/table_headers.dart [Full example]

:::

</flutter-preview>

这里有三层不同的定制位置：

1. `TableColumn.children` 形成父子关系。父列只提供组标题，叶子列才读数据。`columnSpan` 是当前组跨过的可见列数，不要写死成子列总数。
2. `headerBuilder` 只替换标题。只想加单位，用它就够了，排序和拖拽仍由表格处理。
3. `headerCellBuilder` 会收到每一格的 `TableHeaderCellScope`。对普通列返回 `defaultCell`，对组头读 `isGroup`，对可排序列重新排列 `content` 和动作。完全替换默认格子也意味着要自己保留需要的语义、键盘和拖拽行为。若只需装饰默认排序头，用 [sortHeaderBuilder](./table-view#skin)。

## 业务标签、原始值和长文字 {#tags}

横向滚动查看 **Time**。Web 用时 93 秒，只有这个单元格的数值变色加粗；整行淡橙色来自重试状态。点 **Inspect time** 显示原始数字 93，不包含单位。点 **Wrap**，在窄列中观察长任务名是否撑高行。

<flutter-preview name="baseTableTags">

::: code-group

<<< @/../lib/examples/base_widgets/table_tags.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_tags.dart#implementation [Implementation]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/base_widgets/table_tags.dart [Full example]

:::

</flutter-preview>

| 目标 | 应选的扩展点 | 示例中的结果 |
| --- | --- | --- |
| 只改显示文本 | `formatter(value, cell)` | 93 显示成 93s，原值仍能参与数值排序 |
| 只改一格样式 | `cellStyleBuilder(cell)` | 超过 60 秒才加粗 |
| 改整行 | `rowStyleBuilder(row)` | 根据 `row.row['state']` 标记失败的构建 |
| 返回一个组件 | `slotBuilder(context, cell)` | 读 `tagOptions` 匹配状态，未识别的 0 回退到 Unknown |
| 在序号上接续上一页 | `type: .index, index: 41` | 三行依次为 41、42、43，不改变行键 |

`TableTagOption` 是应用自己的映射表，并不会自动渲染标签。这里按 `value` 匹配，显示 `label`，用 `style` 和 `color` 着色，把 `type`、`meta` 组合成语义说明。普通列交给 `slotBuilder` 后，不会再对其结果运行 `formatter`。

`showOverflow: true` 让该列正文单行省略。切换到允许换行时同时开 `autoRowHeight`，否则固定行高仍可能裁掉第二行。表头始终单行。

## 本地排序和模拟服务端排序 {#sort}

点 **Priority** 后看前两行，再点 **Server**。两个 High 为什么换了位置？本地按业务等级比较，同等级沿用原始次序；示例的模拟后端另加了按任务名升序的规则。整个例子不发送网络请求。

<flutter-preview name="baseTableSort">

::: code-group

<<< @/../lib/examples/base_widgets/table_sort.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_sort.dart#server [Server response]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/base_widgets/table_sort.dart [Full example]

:::

</flutter-preview>

| 操作 | 预期结果 |
| --- | --- |
| 第一次点 Priority | `initialSortAscending: false`，High 在前，Test 在 Fix 前 |
| 切 Server | `localSort: false`，保留表头方向，采用回传的 Fix、Test 次序 |
| 再点 Priority | Low 排第一，后端按升序返回 |
| 点 Required 再点表头 | 只切换方向，不会回到无排序；Clear 禁用 |
| 点 Optional → Clear | 恢复 Pack、Test、Ship、Fix 的输入顺序 |

`sortField` 只是给查询层读的字段名，`TableSort.columnKey` 仍是列身份。这里用 `priority_id` 表示请求字段；真实请求还应忽略过期响应。用户点表头会触发 `onSort` 或 `onClearSort`；程序调用 `sort`、`clearSort` 要自己调用加载函数。

本地分页要先对完整数据排序，再截取一页。`sortedRows` 不会替你剔除固定行；下例假设无固定行，页码从 0 开始：

```dart
final ordered = table.sortedRows(allRows);
table.data = ordered.skip(page * size).take(size).toList();
```

下一步：[让用户管理列顺序、显隐与固定方向](./table-state#columns)。
