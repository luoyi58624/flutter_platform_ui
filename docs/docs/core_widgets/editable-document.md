# 文档、输入法和撤销历史

[编辑入门](./editable) · [输入与焦点](./editable-input) · [光标与高亮](./editable-rendering) · [完整 API](./editable-api)

这里把排版拿掉，直接操作与编辑器相同的文档或缓冲区。三个预览都由按钮驱动，不必先连接系统输入法。绿色行、候选底色和粗体分别用来观察文档定位、输入事务和附属状态。

## 从行号定位到最小替换区间 {#document}

点 **Next line** 查看 Two 的范围，再点 **Patch**。第一行和末尾的 Three 被保留，中间替换为两行。点 **Export** 检查写出的 UTF-16 长度和行数，最后点 **Restore**。

<flutter-preview name="editDocument" expanded>

::: code-group

<<< @/../lib/examples/cores/edit_document.dart#usage [Usage]

<<< @/../lib/examples/cores/edit_document.dart#lines [Lines and export]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_document.dart [Full example]

:::

</flutter-preview>

| 读数 | 变更前 | 应用补丁后 |
| --- | --- | --- |
| 正文长度、行数 | 13、3 | 15、4 |
| 第 1 行范围（从 0 开始） | `[4, 7)`，正文 Two | `[4, 5)`，正文 2 |
| 第 1 个换行符偏移（从 0 开始） | 7 | 5 |

`editableDiff(from, to)` 去掉公共前后缀，得到一次连续替换的 `start`、`end`、`text`，不是多段补丁算法。这里替换旧文档 `[4, 7)`，删除 3 个码元，插入 5 个，其中包含 1 个换行。

`EditableDocument.replace` 的 `firstLine` 和 `lastLine` 必须用**修改前**的两个偏移计算。返回值是插入的换行符数，不是净增行数。`lineRange` 不含换行；只有 `\n` 是逻辑分隔符，末尾换行会产生一个空行。直接操作独立文档不产生撤销记录；如果文档已有 `EditBuffer` 管理，改用缓冲区命令，避免绕开历史和通知。

## 模拟输入法候选：确认与取消 {#ime}

下面模拟平台给出的文本差量，不会调用真实输入法。初始正文 ID: 7，选中了最后的数字，允许 6 个码元。按表中顺序操作：

<flutter-preview name="editIme">

::: code-group

<<< @/../lib/examples/cores/edit_ime.dart#usage [Usage]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_ime.dart [Full example]

:::

</flutter-preview>

| 操作 | 正文 | 观察点 |
| --- | --- | --- |
| Type abc | `ID: abc` | 候选 `[4, 7)`，总长 7，已确认长度 4；允许暂时超过限制 |
| Change | `ID: xyz` | 同一轮候选覆盖，不是再追加三个字母 |
| Cancel | `ID: 7` | 恢复被覆盖的 7 和原选区 |
| Type abc → Commit | `ID: ab` | 确认后执行输入规则，只剩两个可用码元 |
| Undo → Redo | `ID: 7` → `ID: ab` | 一轮上屏对应一次撤销；组字中撤销则先取消当前候选 |

`applyInput` 的 `composing` 是**新正文的全文范围**。不要把它当作插入片段的局部坐标。`finishImeComposition(commit: false)` 恢复组字前状态，不能简单删除当前候选。`editableImeMaxCodeUnits` 是平台同步窗口预算，不是文档容量或 `maxLength`。

## 选区通知不等于文本修改 {#signals}

依次点 **All → Affinity → End**。上面的范围从整段回到文末；下面 All 计数变化，text 计数不变。再点 **Swap → Undo**，两个计数都增加。

<flutter-preview name="editSignals">

::: code-group

<<< @/../lib/examples/cores/edit_signals.dart#usage [Usage]

<<< @/../lib/examples/cores/edit_signals.dart#commands [Commands]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_signals.dart [Full example]

:::

</flutter-preview>

`EditBuffer` 本身报告文字、选区或组字变化。只想在文字改变时保存草稿，监听 `textChanges`，不要每次移动光标都读全文。两种监听都要成对移除。

**Affinity** 模拟鼠标在软折行交界处切换光标亲和性。只有存在非折叠选区时按钮才启用。`syncMouseCaretAffinity` 保持范围不变，`selectedText` 仍是原来选中的片段。示例只显示数值，不模拟文字排版。

## 同一个撤销栈保存文字和样式 {#history}

先点两次 **Insert**，再点 **Bold → Undo → Undo**。第一次撤销只恢复字重，第二次才一次性移除连续输入的两个 b。点 **Reset** 后试 **Insert → Split → Insert → Undo**，这次会留下 Ab。

<flutter-preview name="editHistory">

::: code-group

<<< @/../lib/examples/cores/edit_history.dart#usage [Usage]

<<< @/../lib/examples/cores/edit_history.dart#commands [Commands]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_history.dart [Full example]

:::

</flutter-preview>

- `captureHistoryState` 在每个历史组开始时捕获不可变快照，返回同步恢复回调。恢复回调只改附属状态，不再次编辑正文。
- `changeHistoryState` 把纯格式变更写入同一撤销栈，并切断前后的连续输入。未注册快照、正在组字或已销毁时不执行。格式变化不等于文字替换，`onReplaced` 日志保留上次文字差量。
- `docRevision` 跟踪文本版本，不是历史深度。预览为了演示分组才显示 `undoDepth` 和 `redoDepth`；业务按钮应当依赖 `canUndo` 和 `canRedo`。
- `reset` 会清空历史、结束组字、把光标移到 0。示例再用 `setSelection` 将光标设到 A 之后，以便复做同一组操作。

实际按选区维护多段格式的例子见 [Windows 富文本](../win_ui/navigation#rich)。
