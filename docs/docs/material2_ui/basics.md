# Material 2 · 按钮、卡片与列表

## 按钮外观与主题色

选一个颜色标签，同时对比默认、填充、描边和文字按钮。

<flutter-preview name="m2Variants">

::: code-group

<<< @/../lib/examples/material2_ui/variants.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/variants.dart#implementation [Implementation]

<<< @/../lib/examples/material2_ui/variants.dart [Full example]

:::

</flutter-preview>

## 局部主题色

切换 Lake、Clay 和 Plum。只有下面的开关和按钮使用新的主色。

<flutter-preview name="m2Theme">

::: code-group

<<< @/../lib/examples/material2_ui/theme.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/theme.dart#implementation [Implementation]

<<< @/../lib/examples/material2_ui/theme.dart [Full example]

:::

</flutter-preview>

## 整行按钮 · 加载与禁用

保存一次草稿，等待结束后再重置。

<flutter-preview name="m2Save">

::: code-group

<<< @/../lib/examples/material2_ui/save.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/save.dart#implementation [Implementation]

<<< @/../lib/examples/material2_ui/save.dart [Full example]

:::

</flutter-preview>

## 按钮波纹 · 进度环为什么变淡了？ {#ripple}

轻点上面的 **Save draft**。进度环出现时，刚才按下的波纹还没消失。下面把暗色主题下同一颗实心按钮停在点击后 400 毫秒，**只看中间的灰色进度环**。

| 波纹盖住环 | 环在波纹上方 |
| --- | --- |
| ![波纹压暗了进度环](./ripple-over.png) | ![进度环不受波纹染色](./ripple-under.png) |
| 环与背景的对比度 2.49:1 | 环与背景的对比度 4.04:1 |

**两张图都用 `Button(...).withRipple()`。** 底色、环色和动画相同，右图只把内容移到波纹上方。区别是绘制顺序，不是波纹的大小或位置。直接以 `loading: true` 启动就没有上一圈波纹，也看不到这个差别。

普通按钮配好样式和事件，调用一次 `.withRipple()` 即可。`M2Button` 已自带波纹，内部的 `M2RippleFace` 负责调整图层和余波颜色，不负责计算圆心、半径或普通按钮的字色。

### 点在按钮外面，也算点中吗？ {#tap-area}

**按住两边灰色的 Tap here，再松手。** 左边没有反应。右边的紫色按钮会亮起波纹，下面的 **Taps** 加一，灰色区域本身不会亮。再点中间的紫色区域，两边都能点中。

<flutter-preview name="m2Ripple">

::: code-group

<<< @/../lib/examples/material2_ui/ripple.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/ripple.dart#implementation [Implementation]

<<< @/../lib/examples/material2_ui/ripple.dart [Full example]

:::

</flutter-preview>

右边模拟[移动邮件确认框](./feedback#抽屉与确认框)的 **Cancel**：手指点偏一点也能取消，不必把按钮画大。确认框用 `minTapHeight: 48`，外观高 36，上下各多 6 可点。示例特意把灰条放大到各 28，方便试点。这里分开的是点击范围和裁剪范围，与进度环的图层无关。

### 哪些定位已经由扩展处理？

- 在[标签筛选](./forms#单选、复选与标签筛选)中按住 **Fri**，等波纹铺满再松手。勾号让标签变宽，扩展按新尺寸调整原来那一圈，避免新增区域留白。
- 按住同一示例的 **Design** 文字，波纹只出现在复选框上（`indicator`）。点[整行开关](#整行开关与行尾开关)的 **Alerts**，波纹跟着滑块移动（`follow`）。这些都不需要在按钮里单独算位置。

## 单选份数与图标按钮 {#buttons}

选份数，点 Add 加入清单，用撤销图标减一份。

<flutter-preview name="m2Buttons">

::: code-group

<<< @/../lib/examples/material2_ui/buttons.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/buttons.dart#implementation [Implementation]

<<< @/../lib/examples/material2_ui/buttons.dart [Full example]

:::

</flutter-preview>

## 多选按钮组 · 实时排版

组合 B、A 和 A+，分别控制粗体、颜色和字号。

<flutter-preview name="m2Filters">

::: code-group

<<< @/../lib/examples/material2_ui/filters.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/filters.dart [Full example]

:::

</flutter-preview>

## 卡片 · 选中与描边

切换套餐再提交，查看提示。

<flutter-preview name="m2Cards">

::: code-group

<<< @/../lib/examples/material2_ui/cards.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/cards.dart#implementation [Implementation]

<<< @/../lib/examples/material2_ui/cards.dart [Full example]

:::

</flutter-preview>

## 整行开关与行尾开关

点 Alerts 标题切换总开关，Sound 只响应行尾开关。

<flutter-preview name="m2Settings">

::: code-group

<<< @/../lib/examples/material2_ui/settings.dart#usage [Usage]

<<< @/../lib/examples/material2_ui/settings.dart#list [List tiles]

<<< @/../lib/examples/material2_ui/settings.dart [Full example]

:::

</flutter-preview>
