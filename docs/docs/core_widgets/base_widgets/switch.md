# Switch 开关

## 无样式 · 只显示开关值

`builder` 只显示 On 和 Off。点击文字或按空格切换。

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
