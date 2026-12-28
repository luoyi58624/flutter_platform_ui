# Material 2 · 表单与选项

## 报名表：先提交编辑内容，再读取模型

先留空姓名点「报名」，再填入姓名、调整座位数并重新提交。成功后下方会显示报名回执。点「重置」恢复初始字段值，并清空示例自己保存的回执。

<flutter-preview name="m2Form" expanded>

<<< @/../lib/examples/material2_ui/form.dart

</flutter-preview>

`M2FormItem.prop`、`model` 和 `rules` 用同一个字段名。这里的 `M2Input` 和 `M2InputNumber` 由表单绑定，不需要再维护一套 `onChanged`。把模型放在 `State` 里，避免重建时丢失草稿。

「座位数」默认宽 144，和普通按钮一样高。需要像「姓名」一样铺满一行时，用 `M2InputNumber(block: true)`。只想调整宽度，可以传 `style: const .new(width: 180)`。

- **保存时**：在表单内部的 `Builder` 中取 `M2Form.of(context)`，调用 `submit()`。它会先处理仍在编辑的内容，再校验。返回 `false` 时停止保存，例如数字框中只有一个负号的情况。
- **只检查模型时**：用 `validate()`。不要先主动失焦再读数值，编辑器可能已按精度处理了输入。
- **按钮在表单外时**：给表单传 `GlobalKey<M2FormState>`，通过 `currentState` 调用同一个提交入口。

## 单选、复选框和标签

在「线上」和「线下」之间切换，勾选两个主题，再试着同时选中三个日期。下方汇总会跟随每次有效选择更新。

<flutter-preview name="m2Choices">

<<< @/../lib/examples/material2_ui/choices.dart

</flutter-preview>

`M2GroupBox` 只负责标题和边界。互斥关系来自 `M2RadioGroup<String>`，多个主题由 `M2CheckboxGroup<String>` 管理。这里的选项文字本身就是值；如果显示名称会变化，请分别指定稳定的 `value` 和面向用户的 `label`。

`M2TagGroup(max: 2)` 限制用户最多选两项。普通模式下列表代表**选中的标签**；换成 `M2TagGroup.closable` 后列表代表**仍可见的标签**，适合移除收件人等操作。
