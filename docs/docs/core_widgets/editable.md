# Editable 文本编辑

只需要绑定一个字符串时，用 [Input](./base_widgets/input)。需要直接控制光标、选区、撤销历史，或在正文里放组件时，用 `package:core_widgets/cores.dart` 中的 `Editable`。

## 按任务找示例

| 想解决的问题 | 入口 |
| --- | --- |
| 文本编辑入门 | [输入限制与密码](#fields) · [草稿与撤销](#draft) · [监听选区](#checkpoint) · [查找替换](#find) · [行内标签](#inline) |
| 接入业务操作 | [手势、焦点、动作键](./editable-input#actions) · [剪贴板](./editable-input#clipboard) · [插入和直接替换](./editable-input#input) |
| 控制视觉呈现 | [光标和触摸选区](./editable-rendering#caret) · [几何测量](./editable-rendering#geometry) · [语法高亮](./editable-rendering#spans) · [按行定位](../scroll/editor) |
| 扩展编辑器 | [子类换文档](./editable-rendering#extension) · [补丁与逻辑行](./editable-document#document) · [输入法组字](./editable-document#ime) · [选区与文本通知](./editable-document#signals) · [格式与撤销栈](./editable-document#history) |
| 查参数、方法和扩展点 | [Editable API 索引](./editable-api) · [Windows 富文本](../win_ui/navigation#rich) |

## 单行、数字单位与密码 {#fields}

第一行没有预设边框。把第二行清空后粘贴 `1234`，结果是 `123 min`，其中只有 `123` 是正文。第三行点 **Show** 检查明文，再点 **Hide**。

<flutter-preview name="editFields" expanded>

::: code-group

<<< @/../lib/examples/cores/fields.dart#usage [Usage]

<<< @/../lib/examples/cores/fields.dart#digits [Digits only]

<<< @/../lib/examples/cores/fields.dart#mask [Password]

<<< @/../lib/examples/cores/fields.dart [Full example]

:::

</flutter-preview>

`maxLine: 1` 表示单行，长文字横向滚动。用户提交输入时，`inputRules` 先按 `maxLength` 限制长度，再执行格式化器。因此清空后一次粘贴 `a1234`，前三位 `a12` 经过数字过滤后只留下 `12`。`trailingText` 只显示单位，不计入长度，也不会被选中复制。

密码示例用 `obscuringCharacter` 控制显示。`contentBuilder` 把正文和显隐按钮排成一行，必须保留回调传入的正文组件。切换时仍使用同一个编辑器。

## 多行草稿：选中、替换与撤销 {#draft}

拖选 Picnic，再点 **Add**，只有选中的文字被替换。试试 **Undo → Redo → Clear → Undo**。切到 **Read only** 后仍可以全选和复制。

<flutter-preview name="editDraft">

::: code-group

<<< @/../lib/examples/cores/draft.dart#usage [Usage]

<<< @/../lib/examples/cores/draft.dart#implementation [Implementation]

<<< @/../lib/examples/cores/draft.dart [Full example]

:::

</flutter-preview>

`initialText` 只在创建 `EditableState` 时读取。切换只读、样式或换行方式时，保留同一个 `GlobalKey<EditableState>`，就不会用初始文本覆盖草稿。通过 `key.currentState` 访问已挂载的编辑器；挂载前和卸载后它是 `null`。

| 需要的操作 | 调用 | 行为 |
| --- | --- | --- |
| 在光标处写入，或替换选区 | `state.insertText(text)` | 遵守用户输入的格式化和长度规则，也可传 `range` 指定范围 |
| 用已有数据替换一段 | `state.replaceRange(start, end, text)` | 替换左闭右开的范围，不走输入规则，默认将光标放到新文字后 |
| 更新选区 | `state.setSelection(selection)` | 两端相同时只移动光标，会结束当前组字 |
| 清空并回到开头 | `state.clear()` | 可以撤销 |
| 撤销或重做 | `state.undo()`、`state.redo()` | 返回是否执行；工具栏可读取 `canUndo`、`canRedo` |

`readOnly` 限制的是用户输入。程序仍能改写正文，所以示例还禁用了写入按钮。`retainSelectionOnBlur` 使编辑器失焦后仍绘制选区。

## 监听选区，保存和恢复草稿 {#checkpoint}

选中 Meet，状态栏显示 **4 selected**。输入新内容后点 **Save**，再修改一次，点 **Restore**。恢复的是最后一次保存的文字，而不是初始值 `Meet at noon.`。这里只在当前示例内保存，不会写入磁盘。

<flutter-preview name="editCheckpoint">

::: code-group

<<< @/../lib/examples/cores/checkpoint.dart#usage [Usage]

<<< @/../lib/examples/cores/checkpoint.dart#status [Selection and snapshot]

<<< @/../lib/examples/cores/checkpoint.dart [Full example]

:::

</flutter-preview>

`state.editingValue` 的类型是 `ValueListenable<TextEditingValue>`，文字、选区或输入法组字范围变化都会通知。只在状态栏的 `HookBuilder` 里订阅，不用每次移动光标都重建整页。用 `value.selection.textInside(value.text)` 取出选中文本，再用 `characters.length` 统计用户看到的字符。

输入法还在组字时，`state.text` 可能包含未确认的候选文字，所以示例在 `isComposing` 时禁用保存和恢复。恢复用 `replaceRange` 替换全文，仍能撤销。传 `addToHistory: false` 会清空已有历史，不只是跳过本次记录。

## 查找下一个并替换 {#find}

连点三次 **Next**，选区会从第一个 `TODO` 移到第二个，再回到第一个。点 **Replace** 只会把这一次选中的 `TODO` 改成 `DONE`。手动选中 Pack 时，替换按钮不可用。点 **Undo** 可以撤销上一次替换。

<flutter-preview name="editFind">

::: code-group

<<< @/../lib/examples/cores/find.dart#usage [Usage]

<<< @/../lib/examples/cores/find.dart#commands [Find and replace]

<<< @/../lib/examples/cores/find.dart#toolbar [Toolbar]

<<< @/../lib/examples/cores/find.dart [Full example]

:::

</flutter-preview>

1. 从 `selection.end` 开始调用 `indexOf`，到文末找不到就从头查。字符串偏移和选区偏移都使用 UTF-16 码元；不要把上例的可见字符数当成偏移。
2. 用 `setSelection` 选中匹配范围，再调用 `revealCaret()` 让选区的活动端进入视口。工具栏放在编辑器内部，用 `StopPropagation` 防止点击按钮时正文也把光标移到点击处。
3. 替换前重新读取选区和正文，确认选中的还是 `TODO`。用户可能在两次操作之间手动修改内容，不能一直沿用上次找到的偏移。

示例每次都在短文本中查找。大文档读取全文有额外开销；已知行号时，直接[按逻辑行定位](../scroll/editor#drivers)。

## 行内组件：提及标签 {#inline}

输入 `@Alex`，切换 Source 对照原文。复制时保留原始标记。

<flutter-preview name="editInline">

::: code-group

<<< @/../lib/examples/cores/inline.dart#usage [Usage]

<<< @/../lib/examples/cores/inline.dart#implementation [Implementation]

<<< @/../lib/examples/cores/inline.dart [Full example]

:::

</flutter-preview>

`inlineRules` 按逻辑行匹配原文，示例把 `@` 后跟英文字母的片段绘制成标签。切换 Source 只改变呈现，复制和撤销仍以原文为准。

[保留长行与自动换行](../scroll/editor) · [在表格里保存备注](./base_widgets/table#notes) · [输入框和数字步进器](./base_widgets/input)
