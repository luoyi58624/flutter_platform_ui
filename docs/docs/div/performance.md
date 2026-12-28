# Div 性能

这个页面用于衡量官方 Widget 组合对比 Div 的性能，Div 整个模块有 20000 行左右源码，
如果只是跟 SizedBox、ColordBox、Padding 这样的简单 Widget 进行比较，那么毫无疑问性能肯定是不如的，
因为二者的调用链路天差地别，但如果上升到的多层 Widget 组合，那么情况将反过来，官方的组件随着嵌套层级的增加，
成本会不断上升，而 Div 却保持一层 Element + RenderObject 平铺结构，所以你会发现 Button 性能基准会大幅度超过官方。

<flutter-preview name="divPerformance">

::: code-group

<<< @/../lib/examples/div/performance.dart#measure [计时起止]

<<< @/../lib/examples/div/performance.dart#rows [对照组件]

<<< @/../lib/examples/div/performance.dart#buttons [两种按钮]

<<< @/../lib/examples/div/performance.dart [完整示例]

:::

</flutter-preview>

注意：测试可能受到 cpu 波动影响，所以只能参考，代码所反应的只是一个大致范围。
