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

用 `TableStyle.height` 设置整张表的高度。表头、固定行和合计行占用实际空间，中间才是数据行的滚动区域。编号列用 `fixed: .left`，操作列可用 `fixed: .right`。固定数据行用 `pinnedRowKeys`。

## 按行键定位 {#row-key}

`controller.scrollTo(500)` 查找 ID 为 500 的记录，不是第 501 行。它只改变纵向位置，尽量让该行对齐数据区顶部。固定行已在视口内，不需要滚动。找不到记录时，`await controller.scrollTo(500)` 的结果是 `false`。

## 大表格 {#cost}

表格通过一个纵向 [Scroll.viewport](./viewport) 配合 `overflowX: true` 管理两条轴。外层 `builder` 摆放表头、固定行和合计行，`viewportBuilder` 里的布局只报告剩余的数据窗口和完整数据尺寸。例如表高 240，三个固定区域各高 40，数据窗口就是 120；19 行数据各高 40，纵向最大偏移为 640。

正文拖动保持纵向，左右查看其他列可用横向滚轮或横向滚动条，不用再嵌套滚动区。固定列由表格自己定位，不参与中间列的横向平移。数据行由表格管理，按业务键跳转仍用 `TableController.scrollTo`，而不是虚拟列表的 `jumpToIndex`。

数据量大时，给表格有限的高度，让它只挂载窗口内的行。定高行只需要固定列和当前可见列；开启 `autoRowHeight` 后需要测量整行，离屏的列也会参与布局。若外层高度无界且没有指定表格高度，所有数据行都会排开。
