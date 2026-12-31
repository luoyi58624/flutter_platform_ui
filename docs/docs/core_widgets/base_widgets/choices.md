# Radio、Checkbox 与 Tag

## 默认外观 · 独立切换

点圆点、方框或旁边的文字都可以切换，点 Priority 试试标签的选中态。独立使用时写 `Radio.toggle(label: '快递')` 和 `Checkbox.toggle(label: '礼品包装')`，不必自己维护显示状态。要替换标记，使用 `builder`。

在祖先的 `style.vars` 中设置 `Tokens.radio: RadioThemeData(size: 18, style: .new(minHeight: 36, fontSize: 14), spacing: 6)`。其中 `size` 是圆点外径，`style` 控制整项热区和文字，`spacing` 是圆点与标签的间距。单个 `Radio.style` 只覆盖指定的样式字段。

<flutter-preview name="baseChoices" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/choices.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/choices.dart [Full example]

:::

</flutter-preview>

## 定制分组 · 互斥与多选

交通方式只能选一个，附加服务最多选两项。在 `RadioGroup<T>` 和 `CheckboxGroup<T>` 的子树里直接写 `Radio` 和 `Checkbox`。单选框用 `value` 指定选项值，`label` 只负责显示。复选框省略 `value` 时使用 `label` 作为值。

<flutter-preview name="baseGroups">

::: code-group

<<< @/../lib/examples/base_widgets/groups.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/groups.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/groups.dart [Full example]

:::

</flutter-preview>

## 可关闭标签与半选

移除一个标签查看半选，再点复选框恢复全部。

<flutter-preview name="baseTags">

::: code-group

<<< @/../lib/examples/base_widgets/tags.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/tags.dart [Full example]

:::

</flutter-preview>
