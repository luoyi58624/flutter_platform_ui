# Windows · 侧栏、页签与编辑器

## 自适应侧栏

从个人资料跳到通知，再通过侧栏返回。

<flutter-preview name="winNavigation" expanded>

::: code-group

<<< @/../lib/examples/win_ui/navigation.dart#usage [Usage]

<<< @/../lib/examples/win_ui/navigation.dart [Full example]

:::

</flutter-preview>

## 翻页视图、页码与圆点

左右翻页或直接点页码，三种导航保持同步。

<flutter-preview name="winPager">

::: code-group

<<< @/../lib/examples/win_ui/pager.dart#usage [Usage]

<<< @/../lib/examples/win_ui/pager.dart#implementation [Implementation]

<<< @/../lib/examples/win_ui/pager.dart [Full example]

:::

</flutter-preview>

## 页签、横向选项与滚动框

切换 Drafts 和 Sent，横向选择月份，拖动右侧滑块浏览记录。

<flutter-preview name="winWorkspace">

::: code-group

<<< @/../lib/examples/win_ui/workspace.dart#usage [Usage]

<<< @/../lib/examples/win_ui/workspace.dart#implementation [Implementation]

<<< @/../lib/examples/win_ui/workspace.dart [Full example]

:::

</flutter-preview>

## 多文档页签 {#documents}

新建、编辑、切换或关闭笔记，状态栏跟随当前页。

<flutter-preview name="winDocuments">

::: code-group

<<< @/../lib/examples/win_ui/documents.dart#usage [Usage]

<<< @/../lib/examples/win_ui/documents.dart#status [Status bar]

<<< @/../lib/examples/win_ui/documents.dart#implementation [Implementation]

<<< @/../lib/examples/win_ui/documents.dart [Full example]

:::

</flutter-preview>

## 富文本编辑 {#rich}

选中一段文字，再用 B、I、U 切换粗体、斜体和下划线。

<flutter-preview name="winRich">

::: code-group

<<< @/../lib/examples/win_ui/rich.dart#usage [Usage]

<<< @/../lib/examples/win_ui/rich.dart#implementation [Implementation]

<<< @/../lib/examples/win_ui/rich.dart [Full example]

:::

</flutter-preview>

### 初始格式、选区样式与历史

**All → Accent → Strike → Clear style → Undo**。初始文档有两段格式；清除后变为 0 段，撤销后恢复。再点一下正文收起选区，点 Accent 后输入几个字，观察旧文字和新文字的区别。

<flutter-preview name="winRichRuns">

::: code-group

<<< @/../lib/examples/win_ui/rich_runs.dart#usage [Usage]

<<< @/../lib/examples/win_ui/rich_runs.dart#commands [Commands]

<<< @/../lib/examples/demo_panel.dart [Demo panel]

<<< @/../lib/examples/win_ui/rich_runs.dart [Full example]

:::

</flutter-preview>

| API | 用法 |
| --- | --- |
| `WinTextEditor` / `WinRichEditBox` | 都使用 [Input](../core_widgets/base_widgets/input) 的绑定、焦点与样式，父级给有限高度。纯文本默认 `style.softWrap: false`、`fixedScrollbars: true`，富文本默认正好相反。 |
| `initialRuns`、`WinTextRun(start, end, format)` | 只读入一次，按起点升序排列，不重叠、越界或切断 UTF-16 代理对。保存时同时取 `state.text` 和不可修改的 `state.runs`；剪贴板只传纯文本。 |
| `WinTextFormat` | `family`、`size`、`color`、`bold`、`light`、`italic`、`underline`、`strikeThrough`。粗、细互斥。用 `style` 或 `resolveStyle(inline: ..., composing: ...)` 读样式。 |
| `WinRichEditBoxState.currentFormat`、`onFormattingChanged` | 帧尾合并通知。返回选区首字格式或下次输入格式；`has` 查询效果。 |
| `toggle(WinTextEffect)`、`formatSelection`、`clearFormat` | 混合选区只要有一处未应用效果，切换就统一开启。按段调用 `withFont`、`withColor`、`withEffect` 保留其他字段。只读、禁用、组字中或无变化返回 false。 |

文字和格式共用[同一个撤销栈](../core_widgets/editable-document#history)。无选区时设置下一次输入格式，不会立刻改写已有文字。
