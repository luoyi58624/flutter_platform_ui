# Slider 滑块

## 默认轨道 · 拖动取值

拖动圆形滑块，观察填充进度和数值同步变化。用 `style.vars` 的 `Tokens.slider` 覆盖局部的 `SliderThemeData`。想沿用主题尺寸和定位动效、只替换绘制层时，使用 `SliderThemeData.builder`。

<flutter-preview name="baseSlider" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/slider.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/slider.dart [Full example]

:::

</flutter-preview>

## 自绘双滑块 · 刻度和吸附

拖动任一端点，每 10 分钟吸附一次，松手后提交。`Slider<List<double>>.rawRange` 直接接收 `builder`，不读取平台预设。设置 `disableSwap: true` 可阻止两个端点穿过彼此。

`trackHeight` 决定轨道厚度，`thumbSize` 决定端点占位，`style` 可扩大热区。组件只绘制构建器提供的层，刻度文字需在 `markBuilder` 中通过 `mark.label` 自行排版。由外层负责全部绘制时，传 `builder: (_, _) => const .new()` 即可保留交互和读屏。

<flutter-preview name="baseRange">

::: code-group

<<< @/../lib/examples/base_widgets/range.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/range.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/range.dart [Full example]

:::

</flutter-preview>

## 纵向滑块 · 多通道

每个频段使用一个 `Slider<double>.raw`。设置 `orientation: .vertical` 后，滑块从下向上递增，轨道和填充层仍按水平方向构建。

<flutter-preview name="baseLevels">

::: code-group

<<< @/../lib/examples/base_widgets/levels.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/levels.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/levels.dart [Full example]

:::

</flutter-preview>
