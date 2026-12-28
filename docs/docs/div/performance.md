# Div 性能

这个页面用于衡量官方 Widget 组合对比 Div 的性能，虽然 Div 是一个基础组件，但它依然是一个具有 20000 行左右源码的巨型组件，
它的性能肯定无法跟 SizedBox、ColordBox、Padding、Text 这样简单的原子 Widget 相比，
不过如果面对多层嵌套，Div 的性能可能会反超，例如 Button 这样的综合性组件。

<flutter-preview name="divPerformance">

每次点击会生成 100 条新数据，Flutter 和 Div 使用同一批尺寸、颜色和文案。
计时从逐行创建 Widget 和样式开始，到挂载后的首帧结束，不含准备数据的时间。各行不会共用同一个样式实例。

::: code-group

<<< @/../lib/examples/div/performance.dart#measure [计时起止]

<<< @/../lib/examples/div/performance.dart#rows [对照组件]

<<< @/../lib/examples/div/performance.dart#buttons [两种按钮]

<<< @/../lib/examples/div/performance.dart [完整示例]

:::

</flutter-preview>

注意：测试可能受到 cpu 波动影响，所以只能参考，代码所反应的只是一个大致范围。
