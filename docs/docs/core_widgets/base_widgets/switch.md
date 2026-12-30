# Switch 开关

## 默认外观 · 点击切换

`Switch()` 自带轨道和滑块。用 `labelBuilder` 加上文字后，点文字或开关都能切换，聚焦时也可以按空格。

<flutter-preview name="baseSwitch" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/switch.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/switch.dart [Full example]

:::

</flutter-preview>

## 定制轨道、整行点击与禁用

点 Alerts 标题或滑块，下面两项跟随总开关启用或禁用。

<flutter-preview name="baseSwitchTrack">

::: code-group

<<< @/../lib/examples/base_widgets/switch_track.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/switch_track.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/switch_track.dart [Full example]

:::

</flutter-preview>

## 拖动与异步确认 {#drag}

拖过中点再松手。等待保存时滑块显示省略号，确认后才切换。

<flutter-preview name="baseSwitchDrag">

::: code-group

<<< @/../lib/examples/base_widgets/switch_drag.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/switch_drag.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/switch_drag.dart [Full example]

:::

</flutter-preview>
