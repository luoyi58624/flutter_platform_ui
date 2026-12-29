# Editable 文本编辑

## 单行、数字单位与密码

第二行只收三位数字，单位不写入正文。点 Show 切换遮蔽。

<flutter-preview name="editFields">

::: code-group

<<< @/../lib/examples/cores/fields.dart#usage [Usage]

<<< @/../lib/examples/cores/fields.dart#digits [Digits only]

<<< @/../lib/examples/cores/fields.dart#mask [Password]

<<< @/../lib/examples/cores/fields.dart [Full example]

:::

</flutter-preview>

## 多行草稿 · 替换、清空、撤销和重做

先选一段再点 Add；切成只读后仍能选中和复制。

<flutter-preview name="editDraft">

::: code-group

<<< @/../lib/examples/cores/draft.dart#usage [Usage]

<<< @/../lib/examples/cores/draft.dart#implementation [Implementation]

<<< @/../lib/examples/cores/draft.dart [Full example]

:::

</flutter-preview>

## 行内组件 · 提及标签

输入 `@Alex`，切换 Source 对照原文。复制时保留原始标记。

<flutter-preview name="editInline">

::: code-group

<<< @/../lib/examples/cores/inline.dart#usage [Usage]

<<< @/../lib/examples/cores/inline.dart#implementation [Implementation]

<<< @/../lib/examples/cores/inline.dart [Full example]

:::

</flutter-preview>

[保留长行与自动换行](../scroll/editor) · [输入框和数字步进器](./base_widgets/input)
