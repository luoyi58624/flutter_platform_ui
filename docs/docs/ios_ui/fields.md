# 输入框与搜索框

在第一行重命名旅行清单，下方的清单标题会同步更新。再在 **Search places** 输入 `tea`，只会留下 **Tea garden**。点右侧清除按钮，三个地点重新显示，光标仍停留在搜索框。

<flutter-preview name="iosFields" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/fields.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/fields.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

## Input 输入框

- 用 `value` 控制正文，在 `onChanged` 中更新并回传；或用 `modelValue` 双向绑定 `ValueNotifier<String>`，不必手动监听。两者不能同时传入。
- 默认单行；密码用 `obscureText` 遮蔽。多行笔记用 `Input.textarea`，通过 `minLine` 和 `maxLine` 控制高度。
- 使用 `themeData: IosInputThemeData(...)` 配置附件。`prefix`、`suffix` 在正文两侧显示内容。开启 `clearable` 后，编辑非空文本时显示清除按钮。清除会同步模型并调用 `onClear`，只读或禁用时不显示该按钮。
- `focusNode` 由调用方管理和释放。需要主动选中或清除文本时，可以用 `GlobalKey<InputState>` 访问编辑器。
- 长按可拖选文字。自定义选区工具栏、追加文字替换命令见[文本选择与放大镜](./text_selection)。

## Input 搜索框

设置 `inputConfiguration: const .new(inputAction: .search, autocorrect: false)` 后，普通单行输入框显示放大镜、清除按钮和搜索键。示例用模型变化实时筛选；如果只在用户确认后发起查询，请在 `onSubmitted` 中处理。

iOS 18 使用短圆角搜索框，iOS 26 使用半透明胶囊。高对比度下改为实色。切换预设不会替换正在编辑的输入框。
