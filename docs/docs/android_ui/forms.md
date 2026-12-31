# Material 2 / 3 · 表单与选项

## 输入框 · 前缀、清除、密码与字数

在多行输入框里换行，观察高度和字数变化。

<flutter-preview name="m2Fields" expanded>

::: code-group

<<< @/../lib/examples/android_ui/fields.dart#usage [Usage]

<<< @/../lib/examples/android_ui/fields.dart#password [Password]

<<< @/../lib/examples/android_ui/fields.dart#textarea [Textarea]

<<< @/../lib/examples/android_ui/fields.dart [Full example]

:::

</flutter-preview>

## 数字框 · 数量与金额联动

每次调整半公斤，比较单价与总价。

<flutter-preview name="m2Quantity">

::: code-group

<<< @/../lib/examples/android_ui/quantity.dart#usage [Usage]

<<< @/../lib/examples/android_ui/quantity.dart [Full example]

:::

</flutter-preview>

## 表单校验与重置

先留空报名，再输入姓名和人数，最后点 Reset。

<flutter-preview name="m2Form">

::: code-group

<<< @/../lib/examples/android_ui/form.dart#usage [Usage]

<<< @/../lib/examples/android_ui/form.dart#implementation [Implementation]

<<< @/../lib/examples/android_ui/form.dart [Full example]

:::

</flutter-preview>

## 全选、半选与取消

把全部可选值传给 `Checkbox.indeterminate(sources, label: 'Select all')`，它会从 `CheckboxGroup` 读取选中项。部分选中时点它会全选，全部选中时再点会清空。普通选项用 `value` 标识，不用手动计算半选状态。

<flutter-preview name="m2Checks">

::: code-group

<<< @/../lib/examples/android_ui/checks.dart#usage [Usage]

<<< @/../lib/examples/android_ui/checks.dart [Full example]

:::

</flutter-preview>

## 单选、复选与标签筛选

选择参与方式、方向和日期。

<flutter-preview name="m2Choices">

::: code-group

<<< @/../lib/examples/android_ui/choices.dart#usage [Usage]

<<< @/../lib/examples/android_ui/choices.dart#checks [Checkboxes]

<<< @/../lib/examples/android_ui/choices.dart#tags [Tags]

<<< @/../lib/examples/android_ui/choices.dart [Full example]

:::

</flutter-preview>
