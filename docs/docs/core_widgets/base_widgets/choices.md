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

交通方式只能选一个，附加服务最多选两项。在 `RadioGroup<T>` 和 `CheckboxGroup<T>` 中，子项 `Radio` 和 `Checkbox` 的 `value` 标识业务选项，`label` 只负责显示。分组的 `value` 才是受控的选中结果，需要在 `onChanged` 中更新并回传；也可直接绑定分组的 `modelValue`。

没有设置 `max` 的复选组可以加一项 `Checkbox.indeterminate(items, label: '全选')`。`items` 是完整的可选值列表，不是已选值。未选或半选时点击会全选，全部选中时点击会清空；设置了正数 `min` 时不允许清空。

从旧写法迁移时，组内选项的 `onChanged` 移到 `CheckboxGroup`，回调接收完整列表。不再用 `grouped` 手动同步全选。外部数据决定半选状态时仍可用 `Checkbox.toggle(indeterminate: true)`。

自定义标记的尺寸或半选图标用 `builder: (context, checked) => ...`，其中 `checked == null` 表示半选。单独设置文字样式时给 `label` 传组件，整项的外边距或装饰直接包在 `Checkbox` 外面。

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
