# 双轴滚动

先点 Right，再点 Down。左上角从 A1 变成 B2，横向位置不会重置。

<flutter-preview name="scrollAxes" expanded>

::: code-group

<<< @/../lib/examples/scroll/axes.dart#axes [Usage]

<<< @/../lib/examples/scroll/action.dart [Jump button]

<<< @/../lib/examples/scroll/axes.dart [Full example]

:::

</flutter-preview>

## 内容宽度 {#width}

一行 12 格，每格宽 96。`contentWidth` 固定为 1152，纵向按需创建行。

## 手势选轴 {#gesture}

触屏沿主方向拖动，桌面端试试滚轮和 Shift + 滚轮。

## 编辑与固定列 {#columns}

[独立控制编辑器的两条轴](./editor#drivers) · [按列挂载并固定表头](./table)
