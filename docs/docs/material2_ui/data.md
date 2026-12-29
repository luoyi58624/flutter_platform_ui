# Material 2 · 进度、表格与树

## 线性进度与环形进度

拖动滑块，同时更新两种进度。

<flutter-preview name="m2Progress" expanded>

::: code-group

<<< @/../lib/examples/material2_ui/progress.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/progress.dart [Full example]

:::

</flutter-preview>

## 双端点与缓冲进度

用两个端点分别设置播放和缓冲位置。

<flutter-preview name="m2Range">

::: code-group

<<< @/../lib/examples/material2_ui/range.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/range.dart#progress [Progress]

<<< @/../lib/examples/material2_ui/range.dart [Full example]

:::

</flutter-preview>

## 表格 · 选择与排序 {#table}

勾选文件后按 KB 排序，检查选中项。

<flutter-preview name="m2Table">

::: code-group

<<< @/../lib/examples/material2_ui/table.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/table.dart [Full example]

:::

</flutter-preview>

### 保留 Material 交互，单独调整行密度

勾选 Toast，点击 Item 排序，再切 **Compact**。行高降到 36，已选数量不变。对比基础 [Table](../core_widgets/base_widgets/table) 的[控件插槽](../core_widgets/base_widgets/table-view#skin)，这里不用重写复选框或表头水波纹。

<flutter-preview name="m2TableStyle">

::: code-group

<<< @/../lib/examples/material2_ui/table_style.dart#usage [Usage]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/material2_ui/table_style.dart [Full example]

:::

</flutter-preview>

`M2Table` 复用 `controller`、`event`，`height` 约束整表。`M2Table.styleFor(context, height: ..., themeData: ...)` 先合入 `Tokens.table` 和局部 `themeData`，再由 `styleBuilder` 接收预设。使用 `base.copyWith` 只覆盖需要的字段，保留其他 Material 细节。

## 树 · 展开与收起

展开全部目录，再收起单个分支。

<flutter-preview name="m2Tree">

::: code-group

<<< @/../lib/examples/material2_ui/tree.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/tree.dart#controller [Controller]

<<< @/../lib/examples/material2_ui/tree.dart [Full example]

:::

</flutter-preview>
