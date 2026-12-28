# Div 性能

这个页面用于衡量官方 Widget 与 Div 的性能。

提示：别看 Div 是一个基础 Widget，它实际上是一个具有 10000 多行代码的巨型组件，
拿它跟单个 SizedBox 这样简单的 Widget 比性能其实是不公平的，
它需要解析庞大的 Style 样式、经过漫长的 Render 渲染管线，无论是执行速度、还是内存占用肯定要更高的，
但如果是多层嵌套组合，那么 Div 的性能优势将会展现出来，因为它只有一层 Element + RenderObject，
而官方却需要构建多层进行组合。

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

提示：ColoredBox 官方组件实际上 SizedBox + ColoredBox 组合，如果发现性能落后 Div 可能是正常现象。
注意：测试可能受到 cpu 波动影响，所以只能参考，代码所反应的只是一个大致范围，所以多测几遍了解大致的性能区间就行。
