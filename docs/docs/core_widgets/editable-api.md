# Editable API 索引

[入门与组合](./editable) · [输入、焦点与剪贴板](./editable-input) · [光标、选区与高亮](./editable-rendering) · [文档、组字与撤销](./editable-document)

编辑组件、文档、缓冲区和构建器从 `package:core_widgets/cores.dart` 导入。`CaretStyle`、`CaretBlink`、`Style` 在 `package:core_widgets/style.dart`。平台输入配置和格式化器可从 `package:flutter/services.dart` 导入。

| 需要什么 | 先看哪一层 |
| --- | --- |
| 直接绑定字符串、表单验证 | [Input](./base_widgets/input)，不要用重复设置初值来做双向绑定 |
| 排版、焦点、输入与选择 | [Editable 构造参数](#widget)和[事件](#events) |
| 查询选区、替换和撤销、定位浮层 | [EditableState](#state) |
| 改默认行为、扩展宿主 | [子类钩子](#hooks) |
| 操作纯数据，自己管理文档与历史 | [EditableDocument](#document) 和 [EditBuffer](#buffer) |

## Editable 构造参数 {#widget}

### 文字和输入

| 属性 | 默认和作用 |
| --- | --- |
| `key`、`initialText` | 初始正文默认空，仅在首次创建 State 时读一次。用稳定的 `GlobalKey<EditableState>` 保留选区和历史，后续更新用编辑命令 |
| `inputRules` | `EditableInputRules` 是命名记录，含 `int? maxLength`（默认 null）和 `List<TextInputFormatter> inputFormatters`（默认空）。限制用户输入，程序替换可绕过。[两种写入路径](./editable-input#input) |
| `style`、`placeholder`、`placeholderStyle` | 编辑根样式、空内容提示及提示样式。提示未声明的样式继承正文。内边距由正文消费，不需要额外包一层来缩小滚动条区域 |
| `trailingText` | 单行末尾的只读附加文字，不属于正文，不计入长度和复制结果。[数字单位](./editable#fields) |
| `obscuringCharacter` | 默认明文；掩码必须是单个 UTF-16 码元。遮蔽时禁用明文复制与剪切，不改变程序读到的正文 |
| `focusNode`、`autofocus` | 外部节点由持有者释放，未传时内部管理。自动请求焦点默认 false |
| `readOnly`、`disabled` | 默认都为 false。只读可选取、复制明文；禁用阻止用户交互。自定义写入按钮也要检查对应模式 |
| `tapRegionGroupId` | 外部按钮与正文共享点击区域，未指定时优先使用最近的 `KeepFocusScope`，否则各自成组。[剪贴板示例](./editable-input#clipboard) |
| `inputConfiguration` | `TextInputConfiguration`，默认单行文本与完成键、多行文本与换行键。实际只读、遮蔽、是否可交互选择由编辑器同步 |
| `semanticValueLimit` | 默认 4096；普通正文超过上限时不向语义树传全文，null 不限。与可输入长度无关，遮蔽文本只提供掩码 |

### 排版、滚动与自定义内容

| 属性 | 默认和作用 |
| --- | --- |
| `minLine`、`maxLine`、`singleLine` | 最少 1 行，默认无上限；均为正数且最大不小于最小。只读属性 `singleLine` 等于 `maxLine == 1`。行数限制自然高度，不截断文字，父级紧约束优先 |
| `softWrap` | 默认 true，单行始终横滚。多行关闭折行后可以沿 X 轴查看长行。[长日志](../scroll/editor) |
| `scrollPhysics`、`scrollbars` | 前者是本库的 `ScrollPhysics`；后者默认 true，使用环境提供的滚动条，单行不装配滚动条 |
| `cacheExtent` | 默认 500，视口外预排版的逻辑像素距离，必须为有限非负数。与是否保留编辑历史无关 |
| `spanBuilder` | `EditableSpanBuilder` 用 `line`、`text`、`style`、`start`、`composing` 构建逐行 `InlineSpan`，保留纯文本。`start` 是全文偏移，`composing` 是行内坐标。[分词着色](./editable-rendering#spans) |
| `inlineRules` | `EditableInlineRules` 是正则到 `(BuildContext, RegExpMatch) → Widget?` 的映射。返回 null 保留原文；较早匹配优先，同起点先取长匹配，再按规则顺序。跳过空匹配和组字交叠部分。[提及标签](./editable#inline) |
| `contentBuilder` | `(context, editable) → Widget`。在根内包装正文和附件，必须保留传入的 editable。按钮需要时用 `StopPropagation`，防止点工具栏时移动光标。[查找替换](./editable#find) |

### 选区与触摸反馈

| 属性 | 默认和作用 |
| --- | --- |
| `enableInteractiveSelection` | 默认 true，管理用户交互选择；不要把它当作只读或禁用开关 |
| `retainSelectionOnBlur` | 默认 false，仅决定失焦后是否继续画选区 |
| `composingUnderline` | 默认 true，绘制输入法组字下划线，不影响候选提交 |
| `selectionRadius`、`selectionExtendToLineEnd` | 圆角默认 0 且须为有限非负数；默认不延伸至行末。后者只影响包含换行符的选区 |
| `selectionHandleColor`、`enabledSelectionHandles` | 句柄颜色默认跟随光标，允许构建句柄默认 true |
| `enabledMagnifier`、`enabledSelectionToolbar`、`enabledContextMenu` | 放大镜、触摸工具条、自定义右键菜单默认都允许。实际是否显示还受平台、输入设备和浏览器原生策略影响 |

### caretStyle：光标和闪烁 {#caret}

[在线切换常亮、闪烁与隐藏](./editable-rendering#caret)。`CaretStyle` 与 `CaretBlink` 字段可空，未指定时沿用组件缺省值。`merge` 可逐项叠加，`copyWith` 可替换整份闪烁配置。

| 字段 | 默认和作用 |
| --- | --- |
| `visible`、`color`、`width` | 默认可见，颜色跟随正文，宽度 1.5。`CaretStyle.hidden` 停止绘制和计时，行尾仍预留宽度 |
| `height`、`radius`、`offset` | 默认等于视觉行基准行距、直角、不偏移。高度不能超过实际行距。这些只影响绘制，不移动输入法和几何查询的逻辑矩形 |
| `showInSelection` | 基础编辑器默认 false。允许桌面范围选择时绘制活动端光标；触摸句柄选区、失焦、只读时不画 |
| `motionDuration`、`motionCurve` | 键盘移动默认 80ms、`Curves.ease`，时长为 0 可立即定位 |
| `blink`、`CaretBlink.enabled` | 默认闪烁。`CaretBlink.none` 保持常亮，与隐藏不同 |
| `onDuration`、`offDuration`、`resumeDelay` | 默认各 500ms。亮、灭时长须大于零，恢复延迟控制输入或移动后先常亮多久 |
| `fadeDuration`、`fadeCurve` | 默认直接切换；渐变时长计入下一阶段，超过阶段时长时会截短 |

## 回调时机 {#events}

[观察事件顺序](./editable-input#actions)。只观察时不要拦截默认动作。

| 回调 | 时机 |
| --- | --- |
| `onTapDown`、`onPressed` | 按下与单击阶段，分别可通过 `EventDetails.preventDefault()` 阻止本阶段默认操作 |
| `onDoubleTap`、`onLongPress` | 双击、长按默认处理之前。自定义选择动作时先阻止对应阶段的默认处理 |
| `onFocus`、`onBlur` | 焦点宿主获得或失去焦点。失焦时组字已确认；宿主持焦不一定意味着可编辑 |
| `onKeyEvent(FocusNode, KeyEvent)` | 默认按键处理前。`.ignored` 继续，`.handled` 已消费，`.skipRemainingHandlers` 留给平台 |
| `onAction(TextInputAction)` | 完成组字后、默认焦点动作之前。多行的普通换行不触发提交 |

## EditableState：页面可直接调用 {#state}

`text`、选区和文档范围一律使用 UTF-16 码元。`[start, end)` 的右端不包含在内；反向选择时 `selection.start` 和 `end` 仍是有序范围，活动端是 `extentOffset`。在组件挂载后读取 `key.currentState`，异步操作结束要检查是否仍然挂载。

| 成员 | 行为 |
| --- | --- |
| `readOnly`、`disabled`、`focused`、`tapRegionGroup` | 查询实际模式、编辑焦点和已解析的点击区域组。只读宿主可以有焦点而 `focused` 为 false |
| `text`、`editingValue` | 全文含候选。`editingValue` 是 `ValueListenable<TextEditingValue>`，同时观察 text、selection、composing。大文档不要为读取一个位置反复拼全文。[草稿快照](./editable#checkpoint) |
| `selection`、`composing`、`isComposing`、`committedTextLength` | 读取当前选区、候选范围、是否正在组字和扣除候选后的长度 |
| `setSelection(TextSelection)`、`selectAll()` | 设置或全选。折叠选区代表光标；设置选区结束当前组字，行内组件边界会做对齐 |
| `copySelection()`、`cutSelection()`、`pasteText()` | 返回 `Future<void>`。空选区不复制；成功写入且目标仍有效才剪切。粘贴按用户输入处理。[异步操作](./editable-input#clipboard) |
| `insertText(text, range: ...)` | 经过输入规则，默认替换当前选区。指定 `TextRange` 时按范围插入 |
| `replaceRange(start, end, text, selection: ..., addToHistory: ...)` | 程序替换，不套用输入规则；默认把光标移到新内容之后。`addToHistory` 默认 true，false 会同时清掉旧历史 |
| `clear()`、`closeHistoryRun()` | 清空正文可撤销；关闭连续输入分组只划分历史边界 |
| `canUndo`、`canRedo`、`undo()`、`redo()` | 两个布尔查询和两个返回是否执行的命令。组字中撤销会先取消候选，暂时不能重做 |
| `scrollState`、`revealLine(line)`、`revealCaret()` | 正文滚动状态可为空。后两个返回 `Future<bool>`；按从 0 开始的逻辑行定位，或显示活动端。[定位示例](../scroll/editor#drivers) |
| `caretGeometry`、`linePitch` | 分别是可监听的全局矩形和实际行距。未布局的矩形可为 null，首次布局前行距为 0 |
| `rectAtOffset(offset, affinity: ..., global: ...)` | 查询光标矩形，默认下游亲和性和局部坐标。未排版的行可能为 null |
| `rectsForRange(range, global: ...)`、`positionAtGlobal(point)` | 查询已排版字框，或由全局点反查 `TextPosition`。未排版时命中回退到当前活动端。[测量示例](./editable-rendering#geometry) |

## 扩展 EditableState 的钩子 {#hooks}

下列受保护接口用于 `EditableState<W extends Editable>` 子类内部，并非通过 GlobalKey 随意调用的页面命令。参见[带标题样式的笔记编辑器](./editable-rendering#extension)。

| 扩展点 | 何时使用 |
| --- | --- |
| `createState`、`createDocument`、`initialSelection` | Widget 创建自定义 State；State 决定存储与首次选区。默认使用 `FlatDocument(initialText)`，光标在文末 |
| `buffer`、`replaceDocument` | 访问内部缓冲区；切换文档时重置历史、选区、组字和旧异步编辑目标。不要从外部直接改内部文档 |
| `didReplaceText(EditableEdit)`、`didChangeEditing()` | 前者在替换完成、对外通知前收到文字差量；后者在正文、选区或组字同步后执行 |
| `requestEditorFocus()`、`finishEditingOnBlur()`、`didChangeFocus(bool)` | 请求已有焦点而不改选区；失焦收尾默认确认组字；之后通知编辑焦点变化，卸载时不发 |
| `defaultCaretStyle`、`defaultInputConfiguration`、`didPerformAction` | 宿主提供默认光标和键盘配置；动作钩子位于 `onAction` 之后、焦点切换之前 |
| `imeWindow()`、`documentAtomic` | 前者返回平台同步的全文范围，要容纳活动端与候选，边界不能切断字素。后者默认 `!readOnly`，决定外层文档选区是否将本组件视作原子位置 |
| `verticalAutoScrollBeltExtent`、`horizontalAutoScrollBeltExtent` | 拖选自动滚动的纵横感应带。桌面端默认 0（越界才滚动），移动端单行输入框默认 20 个逻辑像素，多行沿用文档选区默认值 |
| `growLineForSpans`、`markSpansChanged()` | 默认不随高亮字号增加行距。颜色或格式变化、正文不变时显式使已排版行重新装配 |
| `revealObscuredText` | 子类的临时明文绘制开关，默认 false，不移除输入法、剪贴板和语义遮蔽。松手、失焦、窗口失活应立即恢复 |
| `resolveContentPadding`、`buildEditable`、`buildContent`、`buildDiv` | 依次处理附件占用的内边距、正文、正文和附件组合、承载焦点与语义的根。普通布局优先用 `contentBuilder` |
| 同名配置与事件 | 样式、输入、选区、滚动等受保护 getter 默认读取 Widget。`onTap` 转发到 `onPressed`，其余同名手势、焦点和键盘钩子默认转发对应回调；覆写仍要通知调用方时调用 super |

`debugBuffer`、`debugImeWindow`、`debugBlinkActive`、`debugCaretOpacity`、`debugCaretLayer` 是测试观察点，分别用于模拟平台输入、检查同步范围和光标计时、透明度、绘制层。不作为业务操作入口。

## EditableDocument 与 FlatDocument {#document}

[行号、偏移和补丁实验](./editable-document#document)。`EditableDocument` 只管存储。`FlatDocument(text)` 使用字符串和换行索引，适合短文本；替换会更新字符串并平移后续换行偏移。

| 成员 | 行为 |
| --- | --- |
| `text`、`length`、`breakCount`、`lineCount` | 全文、码元数、换行符个数、逻辑行数。只把 `\n` 当换行，空文档仍有一行 |
| `offsetOfBreak(index)`、`breaksBefore(offset)`、`lineAtOffset(offset)` | 第几个换行符的位置、指定偏移之前的换行数、偏移对应的逻辑行。均从 0 开始 |
| `lineRange(line)`、`lineText(line)`、`slice(start, end)` | 不含行尾换行符的行范围、该行正文、半开区间片段 |
| `replace(start, end, text, firstLine: ..., lastLine: ...)` | 用修改前的行定位信息更新文档，返回插入的换行数。被缓冲区接管的文档应通过缓冲区替换 |
| `writeTo(StringSink)` | 将文档写入接收端，允许分段实现避免先拼接全文 |
| `editableDiff(from, to)` | 顶层函数，返回带 `start`、`end`、`text` 的记录；在旧文本应用一次连续替换可得到新文本 |

## EditBuffer 与 EditableEdit {#buffer}

`EditBuffer(document, selection: ...)` 是独立的 `ValueListenable<TextEditingValue>`，不要求挂载 Widget。初始选区默认折叠在文末。创建者负责 `dispose()`。不要另建一个缓冲区去同步已挂载的 Editable；页面操作用 [EditableState](#state)。

| 成员 | 用法 |
| --- | --- |
| `document`、`value`、`text`、`length`、`selection`、`selectedText`、`getText(start, end)` | 读文档、当前编辑快照、全文、长度和选区。只需片段时避免取全文 |
| `lineCount`、`lineRange`、`lineText`、`lineAtOffset` | 直接转交当前文档的逻辑行查询 |
| `configure(singleLine: ..., maxLength: ..., inputFormatters: ...)` | 原地设置后续输入规则，保留现有正文和选区。可用同名 getter 查询。单行移除换行，多行把 CR 和 CRLF 归一为 LF |
| `insertText`、`applyInput` | 前者接受可选 `range`、`selection`；后者显式给起止偏移、新文字、可选新选区与新全文 `composing`。组字结束时执行长度与过滤规则 |
| `replaceRange` | 程序编辑，支持 `selection`、`composing`、`addToHistory`。不经过输入规则，默认独立记录 |
| `setSelection`、`selectAll`、`syncMouseCaretAffinity` | `keepComposing` 默认 false。最后一项在文字范围不变但鼠标命中的亲和性变化时同步视觉光标，返回是否同步 |
| `composing`、`hasActiveImeComposition`、`committedTextLength`、`finishImeComposition(commit: true)` | 读取组字状态、确认或取消候选；无活动组字时结束命令返回 false。[模拟确认和取消](./editable-document#ime) |
| `editableImeMaxCodeUnits` | 库级常量，平台单次同步窗口预算为 16 × 1024 码元，优先保证组字和字素完整，不限制文档长度 |
| `textChanges`、`docRevision`、`onReplaced` | 只关心文字时监听 textChanges；用修订号判断异步结果是否过期。onReplaced 在监听者前收到替换详情，重置不触发它 |
| `EditableEdit` | `start`、`line` 按修改前文档计算，`removed`、`inserted` 是删除与插入片段，`removedLines`、`insertedLines` 是两边的换行符数 |
| `closeHistoryRun`、`canUndo`、`canRedo`、`undo`、`redo` | 结束输入分组、查询可用性和执行历史命令。`undoDepth`、`redoDepth` 供分组测试断言 |
| `captureHistoryState`、`changeHistoryState(change)` | 前者返回同步恢复函数；后者把纯样式变化插入历史。恢复过程中不要再次编辑正文。[附属格式实验](./editable-document#history) |
| `reset(document)` | 重置文档与历史，光标归零，结束组合并通知监听者。与仅清空可撤销的正文不同 |
