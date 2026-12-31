# 表格事件与样式

[表格入门](./table) · [表头与排序](./table-columns) · [行列操作](./table-state) · [完整 API](./table-api)

## 十二个回调的实时日志 {#events}

先点 **Sort in code**：排序方向改变，日志不变。再点 Item 表头，观察用户操作产生的记录。一次操作可能发出多个回调，下面按最新在前保留最近三条。

<flutter-preview name="baseTableEvents" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/table_events.dart#usage [Usage]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/base_widgets/table_events.dart [Full example]

:::

</flutter-preview>

| 怎么触发 | `TableEvent` 回调与参数 |
| --- | --- |
| 多次点 Item 表头 | `onSort(TableSort)` 报列键和方向；清除时走 `onClearSort()` |
| 点行复选框，再点表头复选框 | `onSelectionChanged(TableSelectionChange)`。单行有 `row` 和 `selected`；表头操作没有单一目标，按 `selectedRows` 或 `selectedRowKeys` 读结果 |
| 点不同的普通行 | `onCurrentChanged(TableRow?)` 只在当前行改变时触发；`onRowTap(TableRowContext)` 记录行点击 |
| 点展开箭头 | `onExpansionChanged(TableRow, bool)` 报原始行与展开后的状态 |
| 双击或右键点击行 | `onRowDoubleTap(TableRowContext)`、`onRowSecondaryTap(TableRowContext, Offset)`。右键给全局坐标，可用于定位菜单 |
| 点普通单元格 | `onCellTap(TableCell)` 可拿到行键、列键、位置和原值 |
| 横向拖表头、拖列右缘、拖行下缘 | `onColumnOrderChanged` 返回顶层键列表；`onColumnWidthsChanged`、`onRowHeightsChanged` 分别返回键到尺寸的映射 |

默认单击与双击互斥。打开 **Immediate** 后，第一次单击先确认，第二次按下即执行双击。双击和右键回调执行前会先设当前行，但这一步不额外发 `onCurrentChanged`。复选框、行内编辑器和表头不受这个开关控制。

以上回调针对用户操作。若还要响应业务代码赋值、异步数据返回或配置恢复，监听 `TableController`，不要在事件里再次执行已经完成的命令。

## 主题与显式皮肤 {#skin}

先看继承的深蓝表头，点 **Local style** 换成绿色皮肤，再用 **Grid** 对比网格。试试勾选一行、再全选，观察半选与全选标记。展开详情并点 Plan 排序，对照标题旁的方向标记。

<flutter-preview name="baseTableSkin">

::: code-group

<<< @/../lib/examples/base_widgets/table_skin.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_skin.dart#controls [Controls]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/base_widgets/table_skin.dart [Full example]

:::

</flutter-preview>

- 基础 `Table` **没有显式 style** 时，才从 `Tokens.table` 读取 `TableThemeData`。`headerStyle`、`rowStyle`、`currentRowStyle` 各自整份替换对应位置的默认样式。即使只写一个 `height`，传入的 `TableStyle` 也会接管皮肤。若只想限高，可以像示例一样在外层使用 `SizedBox`。
- `gridLines` 是总开关，`horizontalGridLines` 和 `verticalGridLines` 可以分别覆盖它。行分隔线来自行样式或 `rowDivider`，列分隔线需要 `columnDivider`。`border` 与 `frame` 单独负责外框。
- 默认的勾、半选横线、展开和排序箭头都是内置矢量图标。用 `selectionActive.iconColor` 和 `selectionActive.iconSize` 调整勾和横线，不必改表格正文字号。用 `icons` 替换图标，`unsortedIcon` 指定未排序提示。
- `labels` 提供读屏文案。`checkboxBuilder`、`expandButtonBuilder`、`sortHeaderBuilder` 收到的控件已经绑定事件。装饰控件时保留传入的实例；替换成品牌组件时也要转交选中、禁用、语义与事件。
- Material 2 对主题的合成顺序不同，参见 [AndroidTable 的局部密度设置](../../android_ui/data#table)。

## 加载、失败、空结果与重试 {#states}

依次点 **Pick all → Load → Fail → Empty → Data**。加载、失败和空结果都没有数据行，提示却不同。Picked 从 2/2 变成 0/2，再回到 2/2。点 **In stock** 只取消缺货的 Cap，**Flip bag** 单独切换 Bag。下面只模拟请求结果，不发送请求。

<flutter-preview name="baseTableStates">

::: code-group

<<< @/../lib/examples/base_widgets/table_states.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/table_states.dart#commands [Commands]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/base_widgets/table_states.dart [Full example]

:::

</flutter-preview>

`loading` 和 `loadError` 只提供样式，控制器没有自动请求逻辑。每次切换用 `update` 一起交付数据和 `emptyBuilder`，避免先显示上一轮的提示。空区域高度由 `emptyHeight` 指定。如果刷新时还要展示旧数据，就在表外覆盖加载提示；只要有行，`emptyBuilder` 就不会执行。

下方还列出 Qty 的对齐、调宽策略和单元格水平内边距总和。这里的 fixed 表示不允许拖宽，不是冻结到某一侧。

查找所有尺寸、结构面、内置控件和空态字段：[TableStyle 清单](./table-api#style)。
