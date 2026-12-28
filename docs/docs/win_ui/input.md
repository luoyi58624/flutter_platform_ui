# Windows · 输入、搜索与命令行

## 组合文件名、格式和数字

把文件名改为「邀请函」，将格式切成 webp，用数字框的步进按钮调整质量。清空文件名，预览会提示补全选项。

<flutter-preview name="winFields" expanded>

<<< @/../lib/examples/win_ui/fields.dart

</flutter-preview>

`WinInput` 负责文本，`WinComboBox<String>` 从 `SelectOption` 取一个格式，`WinNumberBox` 通过 `min`、`max`、`step` 和 `precision` 限制数值。数字字段可能为空，用 `num?` 保存草稿，提交前再要求完整值。

多行表单字段使用 `WinInput.textarea`。要在整个客户区编辑长文档并切换自动换行，请看[文档编辑器](./navigation#documents)。

## 候选列表与键盘补全

在上方搜索框输入「计划」，选择建议。再在下方「查找 >」后输入「计」，按 Tab 补全，回车提交。上、下方向键可浏览提交历史。

<flutter-preview name="winSearch">

<<< @/../lib/examples/win_ui/search.dart

</flutter-preview>

`WinSearchBox` 的 `suggestions` 根据关键词返回候选，`onSelected` 接收选项值，`onSubmitted` 接收提交的文本。`WinCommandLine.complete` 返回补全候选，真正提交时才调用 `onCommand`。示例只查询内存里的三个文件名，不会执行系统命令。

结果由 `WinTextBlock(selectable: true)` 显示，可以选中复制。
