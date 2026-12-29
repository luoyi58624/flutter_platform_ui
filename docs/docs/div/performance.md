# Div 挂载性能

点 Run，比较 100 行内容首次挂载的耗时。重跑几次，对比单个容器和组合按钮的差异。

每次点击会生成 100 条新数据，Flutter 和 Div 使用同一批尺寸、颜色和文案。
计时从逐行创建 Widget 和样式开始，到挂载后的首帧结束，不含准备数据的时间。各行不会共用同一个样式实例。

<flutter-preview name="divPerformance">

::: code-group

<<< @/../lib/examples/div/performance.dart#rows [Usage]

<<< @/../lib/examples/div/performance.dart#buttons [Buttons]

<<< @/../lib/examples/div/performance.dart#measure [Timing]

<<< @/../lib/examples/div/performance.dart [Full example]

:::

</flutter-preview>
