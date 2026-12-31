# CupertinoForm 表单与输入行

先留空点 **Save**，错误会显示在输入框下方。输入名字后错误自动消失，再点 **Save** 提交。切换提醒后点 **Reset**，名字和复选项都会回到初始值。

<flutter-preview name="iosForm" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/form.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/form.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 模型与规则

`CupertinoForm` 接受可写的 `Map<String, dynamic>`，不要在每次 build 时重新创建。给字段行指定 `prop`，让子控件从表单读取初值。控件显式提供的 `value` 或 `modelValue` 优先，此时不再由表单接管。

- `CupertinoFormSection.insetGrouped` 适合分组设置；去掉 `.insetGrouped` 使用整宽行。
- `CupertinoFormRow` 组合 `prefix`、控件、`helper` 和 `error`。窄屏和大字体时把标签移至上方，校验错误会推开下一行。
- `CupertinoTextFormFieldRow` 内置无底色的[单行输入框](./fields)，支持清除、密码、输入法配置与格式化。
- `CupertinoFormState.submit()` 会先提交编辑草稿再检查规则，失败时定位首错；`validate()` 仅校验。用 `setField` 更新指定字段，用 `reset()` 恢复接入这一份模型时的值并清空错误。

可直接使用必填规则 `RequiredFormRule`、长度或数值范围规则 `RangeFormRule`，也可通过 `FormRule` 自定义同步校验。
