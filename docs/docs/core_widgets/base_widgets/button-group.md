# ButtonGroup 按钮组

`ButtonGroup` 从祖先的 `Tokens.button` 读取 `ButtonThemeData`。圆角作用于整个外框，最小尺寸、内边距、字号、字重、图标尺寸、背景和描边作用于每一项。铺满时优先用 `blockMinHeight`，未指定时用 `minHeight`。

用 `children` 传入一组 `Option`。`label` 是显示内容，`value` 是唯一标识，不传时使用索引。选项会重排时请显式指定稳定的值。

- `ButtonGroup<int>` 不保存选中状态，每次激活都调用 `onChanged`。
- `ButtonGroup<String?>.single` 选择一个值。再次点击可清空，设置 `mandatory: true` 或使用非空类型可保留选择。
- `ButtonGroup<List<String>>.multi` 和 `ButtonGroup<Set<String>>.multi` 使用集合绑定，每次切换都会复制集合，不修改原值。可通过 `min`、`max` 限制数量。

单选和多选都可以用 `value` 控制选中项，在 `onChanged` 中更新并回传新值；也可以用 `modelValue` 自动双向绑定。两者都不传时可由表单接管。用 `style` 设置外框，`itemStyle` 设置各项，`itemStyleBuilder` 按索引定制单项。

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
