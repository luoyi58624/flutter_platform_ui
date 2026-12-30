# Input 文本与数字

## 默认用法 · 输入与回显

输入名字，观察下方的回显。

<flutter-preview name="baseInput" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/input.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/input.dart [Full example]

:::

</flutter-preview>

## 自适应高度 · 字数与清空

输入多行，超过四行后在框内滚动。

<flutter-preview name="baseTextarea">

::: code-group

<<< @/../lib/examples/base_widgets/textarea.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/textarea.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/textarea.dart [Full example]

:::

</flutter-preview>

## 数字步进 · 单位、边界与精度

点击加减或使用方向键，每次调整 0.5 kg，范围 0 至 5。

<flutter-preview name="baseNumber">

::: code-group

<<< @/../lib/examples/base_widgets/number.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/number.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/number.dart [Full example]

:::

</flutter-preview>

[只使用 Editable 编辑正文、插入标签或控制撤销](../editable)
