# 表格：固定表头和列

上下滚动看表头，左右滚动看编号列。点 ID 500，刚才查看的月份保持不动。

<flutter-preview name="scrollTable" expanded>

::: code-group

<<< @/../lib/examples/scroll/table.dart#usage [Usage]

<<< @/../lib/examples/scroll/table.dart#data [Columns]

<<< @/../lib/examples/scroll/action.dart [Jump button]

<<< @/../lib/examples/scroll/table.dart [Full example]

:::

</flutter-preview>

## 固定区域 {#pin}

给表体设置高度，编号列用 `fixed: .left`，操作列可用 `fixed: .right`。固定数据行用 `pinnedRowKeys`。

## 按行键定位 {#row-key}

`controller.scrollTo(500)` 查找 ID 为 500 的记录，不是第 501 行。

## 大表格 {#cost}

固定 `rowHeight` 后由表格管理两条轴，不用再包裹横向 [Scroll](./)。
