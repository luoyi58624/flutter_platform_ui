# Switch 开关

## 默认外观 · 点击切换

`Switch()` 自带轨道和滑块。普通文字直接用 `label`，复杂布局再用 `labelBuilder`。添加标签后，点文字或开关都能切换，聚焦时也可以按空格。

交互区直接使用 `style`。轨道和滑块可在祖先或当前样式的 `vars` 中通过 `Tokens.switchControl` 指定 `SwitchThemeData`。单独传样式不会隐藏内置指示器；完全自绘使用 `builder`。

<flutter-preview name="baseSwitch" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/switch.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/switch.dart [Full example]

:::

</flutter-preview>

## 谁来保存开关状态？

| 写法 | 点击之后 |
| --- | --- |
| `Switch()` | 开关自己切换。在带 `prop` 的表单项中，可由表单接管。 |
| `Switch(value: enabled, onChanged: (v) => setState(() => enabled = v))` | `onChanged` 提出新值，父级回传后才切换。直接传 `value: true` 且不更新它，开关就一直开启。 |
| `Switch(modelValue: enabledNotifier)` | 开关和 `ValueNotifier<bool>` 自动双向同步，不需要手写 `onChanged`。 |

`value` 和 `modelValue` 二选一。父级更新 `value` 不会触发 `onChanged`；绑定 `modelValue` 时，如果额外提供了 `onChanged`，外部修改通知器也会收到一次通知。通知器要跨重建复用，例如上例用 `useState` 创建。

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
