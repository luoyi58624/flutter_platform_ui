# 光标、选区与高亮

[编辑入门](./editable) · [输入与焦点](./editable-input) · [文档与历史](./editable-document) · [完整 API](./editable-api)

## 光标、跨行选区与触摸工具 {#caret}

点 **Pulse**，用方向键移动光标。**Steady** 只关闭闪烁，**Hidden** 隐藏光标但不把正文设为只读。再点 **Select all → Fill lines**，看第一行末尾到右边界的背景变化。

<flutter-preview name="editCaret" expanded>

::: code-group

<<< @/../lib/examples/cores/edit_caret.dart#usage [Usage]

<<< @/../lib/examples/cores/edit_caret.dart#selection [Selection]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_caret.dart [Full example]

:::

</flutter-preview>

- `caretStyle` 控制光标几何、运动和闪烁。`motionDuration`、`motionCurve` 管移动，`blink` 管亮暗节奏。两者可以独立关闭。`showInSelection` 决定非折叠选区是否仍画光标。
- **Drag** 切换用户交互选择，程序的 `selectAll()` 仍是独立命令。`selectionRadius` 处理轮廓圆角，`selectionExtendToLineEnd` 只有选中了换行时才有意义。
- **Tools** 一起切换触摸句柄、放大镜、触摸工具条与自定义右键菜单。长按和拖动请在触摸设备上试；桌面可试右键，Web 原生菜单策略优先。`selectionHandleColor` 不传时跟随光标色。
- **IME line** 只开关组字下划线，不改变输入法会话或已确认正文。使用会产生候选的输入法观察。

## 坐标、选区矩形与滚动范围 {#geometry}

初始光标在文末。先点 **Line 12 → Measure**，再点 **Reveal**。如果远处的光标行还没排版，第一次测量不会得到矩形。再点 **All → Measure**，切到 **Long** 后重复，比较矩形数量。

<flutter-preview name="editGeometry">

::: code-group

<<< @/../lib/examples/cores/edit_geometry.dart#usage [Usage]

<<< @/../lib/examples/cores/edit_geometry.dart#viewport [Viewport]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_geometry.dart [Full example]

:::

</flutter-preview>

| 读数 | 坐标系与有效期 |
| --- | --- |
| `rectAtOffset` | 默认相对编辑器；传 `global: true` 得全局矩形。折行交界处要带上 `selection.affinity`。未布局可能返回 null |
| `positionAtGlobal` | 输入全局点，返回 `TextPosition`。示例用光标矩形中心反查偏移；不要传局部坐标 |
| `rectsForRange` | 返回已排版范围内的文字矩形，可以一行多个；并不是全文的逻辑行数。空选区请改查光标 |
| `caretGeometry`、`linePitch` | 两个可监听值。前者是全局光标矩形或 null，后者是布局后的实际行距，首次布局前为 0 |

`revealLine(11)` 只改变滚动位置，`revealCaret()` 定位到选区活动端。等待定位成功后再测量。`cacheExtent` 是视口外预排版距离，不是行数。切换 `scrollbars` 不会禁用滚动；示例使用 `ClampScrollPhysics`。更多横向定位见[长日志编辑器](../scroll/editor)。

## 逐行高亮，保留原文 {#spans}

把 TODO 改成 DONE，再输入 #42。切到 **Plain text**，检查标记、空格和光标位置没有改变。规则只负责着色，不把高亮词替换成其他字符串。

<flutter-preview name="editSpans">

::: code-group

<<< @/../lib/examples/cores/edit_spans.dart#usage [Usage]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_spans.dart [Full example]

:::

</flutter-preview>

`EditableSpanBuilder` 接收从 0 开始的 `line`、本行 `text`、已解析的 `style`、行首在全文中的 `start` 和本行内的 `composing`。匹配的全局偏移是 `start + match.start`。要同时拼回匹配之间和末尾未匹配的文字，返回的 `InlineSpan` 纯文本必须等于整行。

示例在组字期间让该行回退成普通文本。需要把一段原文显示成可交互组件时，改用 [inlineRules 提及标签](./editable#inline)，而不是在高亮函数里删字符。

## 派生自己的编辑器 {#extension}

第一行初始选中。**Accent** 切换标题的字号和颜色，**Focus** 让底部从行数和长度切到输入法同步范围。再输入一段跨行文字，观察变更起点、删除和插入的长度与换行数。**New note** 替换整份文档；此后 **Undo** 不会跳回上一篇。

<flutter-preview name="editExtension">

::: code-group

<<< @/../lib/examples/cores/edit_extension.dart#usage [Usage]

<<< @/../lib/examples/cores/edit_extension.dart#implementation [Implementation]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/cores/edit_extension.dart [Full example]

:::

</flutter-preview>

1. `createDocument` 与 `initialSelection` 只在初次建状态时使用。返回 `FlatDocument` 并选择第一逻辑行，避免硬编码首行长度。
2. `didReplaceText(EditableEdit)` 接收文字差量，此时选区已更新。只改变光标或组字范围也需要通知时覆写 `didChangeEditing`。`replaceDocument` 重置历史和选区，不会伪造文字替换事件。
3. `spanBuilder` 的输出依赖一个非文字开关。切换后调用 `markSpansChanged()` 重新装配高亮，配合 `growLineForSpans` 让大字号标题扩展行距，而不是把原文重新写入历史。
4. `requestEditorFocus`、`replaceDocument` 和 `buffer` 是受保护的扩展点。例子只向外提供 `focusText()` 和 `open()` 等业务命令；普通页面优先使用 `focusNode` 与 [EditableState 的公开方法](./editable-api#state)。
5. `buildContent` 保留传入的正文，用 `editingValue` 更新底部读数。`imeWindow()` 返回准备同步给平台的范围，不代表键盘已经连接。这里只对短文档读取整个编辑值。
