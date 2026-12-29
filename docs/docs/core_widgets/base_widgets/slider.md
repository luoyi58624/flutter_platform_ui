# Slider 滑块

## 无样式 · 拖动取值

外框只标出命中范围，原始滑块不画轨道。

<flutter-preview name="baseSlider" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/slider.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/slider.dart [Full example]

:::

</flutter-preview>

## 自绘双滑块 · 刻度和吸附

拖动任一端点，每 10 分钟吸附一次，松手后提交。

<flutter-preview name="baseRange">

::: code-group

<<< @/../lib/examples/base_widgets/range.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/range.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/range.dart [Full example]

:::

</flutter-preview>

## 纵向滑块 · 多通道

独立调节三个频段，比较填充高度与读数。

<flutter-preview name="baseLevels">

::: code-group

<<< @/../lib/examples/base_widgets/levels.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/levels.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/levels.dart [Full example]

:::

</flutter-preview>
