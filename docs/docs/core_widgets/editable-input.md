# 输入、焦点与剪贴板

[编辑入门](./editable) · [光标与高亮](./editable-rendering) · [文档与历史](./editable-document) · [完整 API](./editable-api)

## 手势、焦点和动作键 {#actions}

点 **Focus**，用键盘输入，再按 Enter 或软键盘上的搜索。日志中先有 search，再有 blur，最新事件排在左边。点 **Double = all** 后双击单词，对比默认只选一个词的行为。用 Esc 试试自定义按键处理。

<flutter-preview name="editActions" expanded>

::: code-group

<<< @/../lib/examples/cores/edit_actions.dart#usage [Usage]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_actions.dart [Full example]

:::

</flutter-preview>

| 模式 | 实际区别 |
| --- | --- |
| Edit | 允许编辑。无外部控制时用 `initialText` 设置初值；修改它不会重置已挂载正文 |
| Read only | 不接受用户写入，但仍可以选取和复制。宿主焦点与 `EditableState.focused` 不等价：持有焦点的只读编辑器没有编辑焦点 |
| Disabled | 禁用交互，不能当作允许复制的只读文本使用。示例同时改变禁用外观 |

`onTapDown`、`onPressed`、`onDoubleTap`、`onLongPress` 分别对应按下、单击、双击、长按。只在需要替代默认行为的阶段调用 `preventDefault()`，不要让观察日志的代码吃掉手势。

`onKeyEvent` 处理物理按键，未消费的按键返回 `.ignored`，让编辑器继续处理光标和快捷键。`inputConfiguration.inputAction` 决定动作键；`onAction` 在组字确认后、默认切换焦点前执行。`.done`、`.go`、`.search`、`.send` 会失焦，`.next` 和 `.previous` 移动焦点，多行换行不触发提交。

## 选区和异步剪贴板 {#clipboard}

只用下面的示例文字试验。**All → Cut → Paste** 会先把 Sample only 写入系统剪贴板，再读回正文；若不想覆盖剪贴板，只试 **All → Read only → Mask**，观察按钮可用性。

<flutter-preview name="editClipboard">

::: code-group

<<< @/../lib/examples/cores/edit_clipboard.dart#usage [Usage]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_clipboard.dart [Full example]

:::

</flutter-preview>

- 工具栏的 `TapRegion.groupId` 与正文 `tapRegionGroupId` 共用一个稳定对象。`retainSelectionOnBlur` 决定失焦后是否继续绘制选区，不是剪贴板权限。
- `copySelection()` 对空选区、禁用或遮蔽文本不写入；只读仍可复制明文。`cutSelection()` 要写入成功且目标仍然有效才删除。`pasteText()` 作为用户输入走输入规则。
- 三个命令都异步完成。等待期间如果目标已变，命令可能不再适用；更新界面前检查挂载状态。状态条只比较正文，不把“文字没变”解释为操作失败。Web 还受浏览器剪贴板授权影响。
- 示例不自动读取剪贴板，也不把剪贴板内容写入日志。遮蔽只改变呈现，程序仍能读到原文。

如果工具栏在编辑器已经挂载后才创建（例如浮层），不必猜测编辑器最终采用的分组。可以取 `state.tapRegionGroup`，把工具栏放进同一组：

```dart
final state = editor.currentState!;
final panel = TapRegion(groupId: state.tapRegionGroup, child: toolbar);
```

## 同一个字符串，两种写入路径 {#input}

点 **Insert** 和 **Replace**，两次都传入 `a1234`，却分别得到 `12` 和 `a1234`。接着点 **Undo → Redo → Reset**，检查历史是否仍然存在。状态显示的是最近一次按钮操作后的快照。

<flutter-preview name="editInput">

::: code-group

<<< @/../lib/examples/cores/edit_input.dart#usage [Usage]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_input.dart [Full example]

:::

</flutter-preview>

| 命令 | 经过哪些步骤 |
| --- | --- |
| `insertText(text, range: ...)` | 按用户输入处理。单行规整、按剩余容量截断到 `a12`，再执行数字过滤得到 `12`。不传范围时替换当前选区 |
| `replaceRange(start, end, text, selection: ...)` | 程序直接替换半开区间，不经过长度上限和过滤器。这里显式把光标放到偏移 1 |
| `closeHistoryRun()` | 结束连续输入的撤销分组，不会单独写入一条空历史 |
| `replaceRange(..., addToHistory: false)` | 本次不入栈，同时清除已有历史，避免旧偏移指向新正文 |

`maxLength` 和偏移都按 UTF-16 码元计算；截断不会切开代理对。正在组字的候选等确认后再执行长度限制和格式化，参见[输入法实验](./editable-document#ime)。
