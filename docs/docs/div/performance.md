# Div 性能测试

<script setup>
import { useData, withBase } from 'vitepress'
import FlutterPreviewOnly from '../.vitepress/theme/FlutterPreviewOnly.vue'

const { isDark } = useData()
</script>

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

拖动滑块设置 100～1000 颗粒子，点 **Play** 开始。粒子在运动中旋转、缩放，轮廓在圆形、五角星、矩形、四芒星、六边形和三角形之间平滑变化。点 **Pause** 可以定格，切换画法不会重置位置、形状或颜色。

三种模式共用同一个时钟、反弹轨迹和渐变色。**Div** 用轮廓裁剪背景，**SizedBox** 搭配 DecoratedBox 填充形状，**Canvas** 用独立的 CustomPaint 逐颗绘制路径。用相同数量比较，切换后等读数稳定；运行挂载测试前先暂停粒子。

FPS 是整帧估算值，UI 和 Raster 是平均耗时。网页读数只适合在同一浏览器内对比；测应用里的表现，建议在同一台设备上用 `example` 的 Profile 模式。

<FlutterPreviewOnly name="divParticles" />

## HTML 粒子压测

这里使用固定大小的圆点碰壁反弹，默认暂停。**HTML** 每颗粒子用一个原生 HTML 节点，**Canvas** 则在同一张画布上逐颗画圆；两种画法共用同一套圆心和时钟，切换不会重播。

HTML 示例不包含上面的变形和渐变效果，绘制工作量不同。这里的 **每帧 JS** 包含坐标计算和提交绘制，不等同于 Flutter 的 UI 或 Raster 耗时。

<iframe
  title="HTML 粒子动画压测"
  :src="withBase('/examples/div/particles.html')"
  :style="{ colorScheme: isDark ? 'dark' : 'light' }"
  loading="lazy"
  height="500"
  style="display: block; width: 100%; border: 1px solid var(--vp-c-divider); border-radius: 12px"
></iframe>
