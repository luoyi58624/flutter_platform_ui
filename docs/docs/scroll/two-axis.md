# 双轴滚动

一行里有 12 列，屏幕只放得下几列。**向右看 B、C、D 列，向下看第 2、3、4 行**。试试先点“向右 1 列”，再点“向下 1 行”，左上角就会从 A1 变成 B2。

<flutter-preview name="scrollAxes" expanded>

::: code-group

<<< @/../lib/examples/scroll/axes.dart#axes [一个视口，两个方向]

<<< @/../lib/examples/scroll/axes.dart [独立控制两条轴]

<<< @/../lib/examples/scroll/action.dart [示例按钮]

:::

</flutter-preview>

## 先定宽度，再安排行 {#width}

`TwoAxisScroll.virtual` 用 `contentWidth` 返回的宽度给每一行排版。本例每格宽 96，12 格共 1152。视口宽 400 时，横向最多能移动 752 个逻辑像素。窗口足够宽，横向自然就不能再滚了。

纵向用 `VirtualList.builder` 按需创建行。左右移动时，行宽没有变，已经排好的行可以直接平移，不必重新排版文字。

- **内容宽度会变**：给 `widthListenable` 一个监听对象，例如 `ValueNotifier<double>`。它发出通知后会重新读取 `contentWidth`，不用逐行 `setState`。
- **希望从右边开始看**：设 `reverseHorizontal: true`，横向偏移 0 就在内容右边。
- **只需要用户拖动**：可以不传控制器。要用按钮或快捷键分别动两条轴时，给 `horizontalController` 和 `verticalController` 各传一个 `ScrollDriver`。

## 手势怎样选方向？ {#gesture}

给双轴视口一个唯一的 `PageStorageKey`，离开页面再回来会同时恢复横纵位置。只想记住纵向时，给横向控制器设置 `keepOffset: false`。

触屏拖动由 `EventEngin` 判断主方向，一次拖动只驱动一个轴。横向位置不会因为随后上下滑动而归零。鼠标滚轮通常移动纵轴，按住 Shift 再滚可移动横轴；修饰键由当前滚动配置决定。触控板支持直接发送横向增量。

如果内容里还要保留一个固定工具条，把它放在滚动区外。需要贴在视口上的装饰，可以使用 `viewportDecorator`。

## 行和列都很多时怎么办？ {#columns}

这里的 `Row` 会为**已挂载的每一行**创建全部 12 个格子。即使只看见 3 列，它也不会自动把其余 9 列删掉。适合宽文本、时间线、列数不多的清单，不适合直接改成一万列。

- 编辑文字时，让 [Editable](./editor) 管理长行宽度、光标和选区。
- 需要固定列和按列挂载时，用 [Table](./table)。不要在每行外面单独套一个横向列表。
- 自己写视口时，用 `TwoAxisScroll(viewportBuilder: …)`。回调按顺序收到 `context`、纵向位置、横向位置。布局时分别调用 `applyDimensions(viewport: …, max: …)`，用这两个位置的 `pixels` 决定当前显示的范围。位置变化时，要同步绘制、命中和坐标变换，不能只平移画面。

[双轴参数](./axes) · [滚动位置](./driver#scrollhostposition)
