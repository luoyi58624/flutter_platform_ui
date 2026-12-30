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
| `CupertinoCheckbox` | 布尔值。用 `indeterminate` 表达部分选中，半选时点击请求选中 |
| `CupertinoCheckboxGroup<T>` | 列表值，使用 `min`、`max` 限定数量，逐项禁用不会改变已选值 |
| `CupertinoRadio<T>` | 受控使用时传入 `value`、`groupValue` 和 `onChanged`，也可由 RadioGroup 接管 |
| `CupertinoRadioGroup<T>` | 单选值，与多选组共用 `CupertinoChoice<T>`。允许再次点击清空时设 `allowEmpty: true` |
| `CupertinoStepper` | 数值调节。支持小数步长、`wraps` 首尾循环、`autorepeat` 长按连发和按住滑选 |

表单里不必给每个字段准备 ValueNotifier。把组或步进器放在 [CupertinoFormRow](./form) 里，传入 `prop` 即可连接对应的模型字段。
