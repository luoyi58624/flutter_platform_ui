# ButtonGroup 按钮组

`ButtonGroup` 从祖先的 `Tokens.button` 读取 `ButtonThemeData`。圆角作用于整个外框，最小尺寸、内边距、字号、字重、图标尺寸、背景和描边作用于每一项。铺满时优先用 `blockMinHeight`，未指定时用 `minHeight`。

用 `style` 设置外框，用 `itemStyle` 设置各项。单项提供 `ButtonGroupItem.style` 时整份使用它，不再套用组内的选项样式。

## 默认用法 · 命令与单选

第一排改字号，第二排选对齐方向。

<flutter-preview name="baseButtonGroup" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/button_group.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/button_group.dart#selection [Single selection]

<<< @/../lib/examples/base_widgets/button_group.dart [Full example]

:::

</flutter-preview>

## 定制多选 · 数量上下限

保留一到两个筛选项，观察达到上限时的可选状态。

<flutter-preview name="baseButtonMulti">

::: code-group

<<< @/../lib/examples/base_widgets/button_multi.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/button_multi.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/button_multi.dart [Full example]

:::

</flutter-preview>
