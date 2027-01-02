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

交通方式只能选一个，附加服务最多选两项。在 `RadioGroup<T>` 和 `CheckboxGroup<T>` 中，`Radio` 和 `Checkbox` 都必须传业务值 `value`，`label` 只负责显示。通过分组的 `onChanged` 接收结果。

没有设置 `max` 的复选组可以加一项 `Checkbox.indeterminate(items, label: '全选')`。`items` 是完整的可选值列表，不是已选值。未选或半选时点击会全选，全部选中时点击会清空；设置了正数 `min` 时不允许清空。

从旧写法迁移时，组内选项的 `onChanged` 移到 `CheckboxGroup`，回调接收完整列表。不再用 `grouped` 手动同步全选。外部数据决定半选状态时仍可用 `Checkbox.toggle(indeterminate: true)`。

只换标记、保留平台热区和反馈时，给普通构造传 `builder`。下面的多选标签自行绘制整项，因此用 `Checkbox.raw(value: name, builder: ...)`。独立布尔值和分组全选分别用 `Checkbox.rawToggle` 和 `Checkbox.rawIndeterminate`。

三个自绘构造都要求提供 `builder: (context, checked) => ...`，其中 `checked == null` 表示半选。可选的 `label` 紧跟标记，二者共用点击、空格键和读屏入口。组件不预设间距、最小尺寸或波纹，热区和焦点提示可通过 `style` 设置。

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
