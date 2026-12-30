# Radio、Checkbox 与 Tag

## 默认外观 · 独立切换

点圆点、方框或旁边的文字都可以切换，点 Priority 试试标签的选中态。只需传入 `label`，不必自己维护显示状态。要替换标记，使用 `builder`；只传 `style` 不传文字和构建器时，单选框与复选框仍只绘制指定样式。

<flutter-preview name="baseChoices" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/choices.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/choices.dart [Full example]

:::

</flutter-preview>

## 定制分组 · 互斥与多选

交通方式只能选一个，附加服务最多选两项。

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
