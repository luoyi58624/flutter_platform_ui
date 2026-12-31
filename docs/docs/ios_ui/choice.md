# 单选、多选与步进器

选择票种，试试仅勾选 **Bag** 时的半选，再点击 **Select all**。按住乘客数量右边的加号可以连续增加，松手不会多加一次；按下后也可以滑到另一侧再松手。

<flutter-preview name="iosChoice" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/choice.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/choice.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 选择状态

| 组件 | 交互 |
| --- | --- |
| `Checkbox.toggle` | 独立布尔值。用 `indeterminate` 表达部分选中，半选时点击请求选中 |
| `Checkbox.indeterminate(items)` | 传入全部可选值，按组内选择显示未选、半选或全选，点击全选或清空 |
| `CheckboxGroup<T>` | 列表值，子树内的 `Checkbox` 使用业务值，`min`、`max` 限定数量 |
| `Radio<T>` | 组内选项。传入 `value` 和 `label`，标签只用于显示。独立布尔值用 `Radio.toggle` |
| `RadioGroup<T>` | 单选值。允许再次点击清空时设 `required: false` |
| `IosStepper` | 数值调节。支持小数步长、`wraps` 首尾循环、`autorepeat` 长按连发和按住滑选 |

表单里不必给每个字段准备 ValueNotifier。把组或步进器放在 [IosFormRow](./form) 里，传入 `prop` 即可连接对应的模型字段。
