# 表格：固定行列与按行键定位

表里有 1,000 条记录和一行目标值。先横向滚到 **M6**，再点 **ID 500**。目标行 **Goal** 仍在表头下方，第 500 条记录出现在它下面，可以直接比较 M6 的 5012 和 5006。点 **ID 1** 回到第一条，月份不会重置。

<flutter-preview name="scrollTable" expanded>

::: code-group

<<< @/../lib/examples/scroll/table.dart#usage [Usage]

<<< @/../lib/examples/scroll/table.dart#data [Rows and columns]

<<< @/../lib/examples/scroll/table.dart#actions [Jump by ID]

<<< @/../lib/examples/scroll/action.dart [Jump button]

<<< @/../lib/examples/scroll/table.dart [Full example]

:::

</flutter-preview>

## 固定区域 {#pin}

| 区域 | 本例配置 | 滚动时的表现 |
| --- | --- | --- |
| 表头 | `headerHeight: 36` | 不随数据上下移动，月份标题与正文同步横移 |
| 固定行 | `pinnedRowKeys: const ['Goal']` | 使用数据中的一条真实记录，不在正文重复出现，也不参与本地排序 |
| 编号列 | `fixed: .left`，宽 80 | 表头、固定行和普通行的编号都留在左侧 |
| 月份列 | 每列宽 104 | 共享横向偏移；需要固定右侧操作列时可以使用 `fixed: .right` |

`TableStyle.height` 是整张表的高度。本例高 216，扣除 36 的表头和 36 的目标行，中间的 144 刚好显示 4 条记录。如果再加一行 36 高的[合计](../core_widgets/base_widgets/table#stock)，就只剩 3 条记录的空间。

## 按行键定位 {#row-key}

`controller.scrollTo(500)` 查找 `rowKey: 'id'` 对应的整数键 500，不是下标 500，也不是字符串 `'500'`。它只改变纵向位置，尽量让该行对齐数据区顶部。接近末尾时不能滚出空白，最后几行可能无法顶对齐。

已固定的行无需滚动。找不到键或表格尚未挂载时，`await controller.scrollTo(500)` 返回 `false`。筛选过数据时，先确认记录仍在 `controller.data` 中。

## 大表格 {#cost}

表格通过一个纵向 [Scroll.viewport](./viewport) 配合 `overflowX: true` 管理两条轴。外层 `builder` 摆放表头、固定行和合计行，`viewportBuilder` 里的布局只报告剩余的数据窗口和完整数据尺寸。本例纵向最大偏移是 `1000 × 36 − 144 = 35856`。

正文拖动保持纵向，左右查看其他列可用横向滚轮或横向滚动条，不用再嵌套滚动区。固定列由表格自己定位，不参与中间列的横向平移。数据行由表格管理，按业务键跳转仍用 `TableController.scrollTo`，而不是虚拟列表的 `jumpToIndex`。

数据量大时，给表格有限的高度，让它只挂载窗口内的行。定高行只需要固定列和当前可见列；开启 `autoRowHeight` 后需要测量整行，离屏的列也会参与布局。若外层高度无界且没有指定表格高度，所有数据行都会排开。

[从两列数据开始](../core_widgets/base_widgets/table) · [展开行编辑备注](../core_widgets/base_widgets/table#notes) · [运行时固定与换序](../core_widgets/base_widgets/table-state#columns) · [表格 API](../core_widgets/base_widgets/table-api)
