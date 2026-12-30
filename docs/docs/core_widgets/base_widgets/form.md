# Form 表单

## 默认用法 · 按字段绑定

输入主题再提交，`FormItem.prop` 对应 `model` 的键。

<flutter-preview name="baseForm" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/form.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/form.dart [Full example]

:::

</flutter-preview>

## 定制错误提示、校验和重置

先留空提交，再填写姓名，最后用 Reset 恢复初值。

<flutter-preview name="baseValidation">

::: code-group

<<< @/../lib/examples/base_widgets/validation.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/validation.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/validation.dart [Full example]

:::

</flutter-preview>
