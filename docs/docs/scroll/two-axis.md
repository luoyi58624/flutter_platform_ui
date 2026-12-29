# 溢出与二维拖动

先点 Right，再点 Down。左上角从 A1 变成 B2，横向位置不会重置。再斜拖表格，观察右侧和底部的滑块一起移动。

<flutter-preview name="scrollAxes" expanded>

::: code-group

<<< @/../lib/examples/scroll/axes.dart#axes [Usage]

<<< @/../lib/examples/scroll/action.dart [Jump button]

<<< @/../lib/examples/scroll/axes.dart [Full example]

:::

</flutter-preview>

## 内容宽度 {#width}

示例共 100 行，每屏显示 5 行。滑块按滚动进度移动，行数越多，滚动一行时右侧滑块移动的距离就越短。

一行 12 格，每格宽 96，合计 1152。示例用 `scrollAxis: null`，按纵向窗口创建行，横向平移不会重新建行。虚拟列表根据已测行确定宽度，不会为了找最宽行而遍历所有数据。宽度要从首帧就稳定，可以给每行显式指定相同宽度。

网格与瀑布流按可用的有限宽度排轨道，不会因相邻普通项允许溢出而拿到无限列宽。

整组和各段的左右内边距分别计入横向行程。只改变懒段的预取预算不会丢失离窗宽行的测量。换序时给行提供稳定的业务 Key，并用 `findChildIndexCallback` 反查新序号；删除或缩窄最宽行后，范围会按其余已测行收回。

## 手势选轴 {#gesture}

在面板中斜拖，x、y 会一起移动。若只需要宽内容，例如表格或不换行的编辑器，用默认纵向加 `overflowX: true`：手指拖正文只改变 y，横向滚轮、滚动条和程序仍可改变 x。横向列表的对称配置是 `scrollAxis: .horizontal, overflowY: true`。

`Scroll.of(context).scrollTo(x: 96, y: 44)` 按坐标定位，`scrollBy(x: 96)` 相对移动，不打断纵向动作。用 `offset2DListenable` 监听两个方向，用 `dimensionsOf(.horizontal)` 查询横向行程。

嵌套时，`Scroll.maybeOf(context, axis: .horizontal)` 会跳过未启用横轴的祖先。它返回整个视口的 `ScrollState`，不是单独的横轴对象。读横向偏移用 `state.offset2D.dx`，`state.offset` 始终是主轴偏移。

## 单块画布与自定义布局 {#canvas}

如果已有一整块普通内容，用 `Scroll.single` 即可。下例放入 300 × 500 的窗口，正文加上两侧留白后为 620 × 1020，最大偏移是 (320, 520)。留白能随正文滚走，两条滚动条使用完整的窗口。

```dart
SizedBox(
  width: 300,
  height: 500,
  child: Scroll.single(
    scrollAxis: null,
    padding: const .all(10),
    child: SizedBox(width: 600, height: 1000, child: canvas),
  ),
)
```

如果只想画可见的格子，而不建立与整张画布等大的子树，请看[自定义视口](./viewport)。`Scroll.viewport` 不会再替自定义布局平移正文。

## 编辑与固定列 {#columns}

[独立控制编辑器的两条轴](./editor#drivers) · [固定表头与按需挂载列](./table)
