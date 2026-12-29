# Div 性能测试

## 挂载性能：100 行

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

## 粒子动画压测

拖动滑块设置粒子数量，点 **Play** 开始，点 **Pause** 停下来。切换 **Div**、**SizedBox** 或 **Canvas** 时，圆点会从当前位置继续运动，不会重新开始。

三种模式共用同一个时钟、圆心位置和碰壁反弹逻辑，只换每个圆点的画法：Div 的圆角背景、SizedBox 搭配 DecoratedBox，或单个 CustomPaint。Canvas 模式也是逐粒子绘制，不是把所有粒子合成一次画。用相同数量比较，切换后等读数稳定；运行挂载测试前先暂停粒子。

FPS 是整帧估算值，UI 和 Raster 是平均耗时。网页读数只适合在同一浏览器内对比；测应用里的表现，建议在同一台设备上用 `example` 的 Profile 模式。

<flutter-preview name="divParticles">

::: code-group

<<< @/../lib/examples/div/particles.dart#usage [Usage]

<<< @/../lib/examples/div/particles.dart [Full example]

:::

</flutter-preview>
