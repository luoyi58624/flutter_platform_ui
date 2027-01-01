# Slider 滑块

## 默认轨道 · 拖动取值

拖动圆形滑块，观察填充进度和数值同步变化。用 `style.vars` 的 `Tokens.slider` 覆盖局部的 `SliderThemeData`。用 `SliderThemeData.builder` 可以替换整套外观；如果由外层负责绘制，返回空的 `SliderStyle` 即可。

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
