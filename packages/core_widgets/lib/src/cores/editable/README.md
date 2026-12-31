# 可编辑视图

`Editable` 是无默认外观、可以直接挂载的可编辑视图；公开的 `EditableState`
持有正文、选区、组字和撤销历史，通过 `GlobalKey` 调用编辑操作。
`initialText` 只在首次创建 State 时读取，后续重建不会覆盖正在编辑的内容。

## 公开入口

业务代码导入 `package:core_widgets/cores.dart`，光标样式 [CaretStyle 和 CaretBlink](../../styles/caret.dart) 从 `package:core_widgets/style.dart` 导入。本目录的 [index.dart](index.dart) 只用 `export … show` 列出公开名称：

| 来源 | 公开 API |
| --- | --- |
| [view.dart](view.dart) | `Editable`、`EditableState`、`EditableInputRules` |
| [document/document.dart](document/document.dart) | `EditableDocument` |
| [document/edit_buffer.dart](document/edit_buffer.dart) | `EditableEdit`、`EditBuffer`、`editableDiff` |
| [document/flat_document.dart](document/flat_document.dart) | `FlatDocument` |
| [input/ime_window.dart](input/ime_window.dart) | `editableImeMaxCodeUnits` |
| [rendering/inline.dart](rendering/inline.dart) | `EditableInlineRules` |
| [rendering/line.dart](rendering/line.dart) | `EditableSpanBuilder` |

渲染对象不从入口导出。库内的编辑器可以覆写 `createDocument` 接入分段存储。

## 视图与交互

根视图解析 padding 后固定移交给正文，不提供切换间距归属的覆写开关。`resolveContentPadding` 只调整正文留白。单行不装配滚动条；多行滚动条统一包在整个编辑根外层，正文 padding、附属槽位和清除按钮都不能缩小轨道。根保留主题、状态与过渡解析，布局与 intrinsic 不再在滚动层外内缩。

滚动条按真实 Painter 命中决定普通指针，正文使用文本光标；不放置固定宽度的光标覆盖层。平台输入几何以实际正文视口为基准，前后缀、密码按钮和复合附加内容不进入原生输入节点；光标与组字矩形同步转换到同一坐标系，保持全局位置不变。轨道的宽度、边距和方向从实际 ScrollbarPainter 读取，仅裁掉与正文相交的部分，支持 RTL 与动态主题宽度；监听仅在轨道几何变化时安排同步，颜色和淡入淡出不触发输入几何更新。

Web 保留浏览器原生菜单。当前引擎对密码类型的配置更新不能完整恢复普通文本类型，因此仅在密码显隐切换时于帧后确认组字并重接输入节点，保留焦点、文本、选区及键盘显示状态；普通编辑与几何更新不重接。

单行 editor 的文字、选区和光标统一裁剪在有效左右 contentPadding 以内，横向滚动时留白也不会被覆盖。裁剪只影响绘制，不改变视口尺寸、内容宽度、滚动范围或留白区域的点击定位；多行维持原来的完整视口裁剪。零留白不额外裁剪，留白超过视口宽度时绘制区域为空。

`readOnly`、`disabled`、`autofocus`、`focusNode` 和 `scrollbars`
通过 Widget 参数声明，State 默认读取，宿主按需覆写。内核与外壳使用同一 getter，不另建同义转发；
外部焦点节点由调用方管理，默认焦点节点由编辑器管理。通过 `EditableState.scrollState` 读取正文挂载期间的 `ScrollState`；横纵偏移用 `offset2D` 读取，回到行首用 `scrollTo(x: 0)`，不改变纵向位置。

Web 默认遵循 `BrowserContextMenu.enabled`，使用浏览器原生菜单，不取消右键事件，也不叠加 Flutter 选区菜单。显式调用 `BrowserContextMenu.disableContextMenu()` 后沿用自定义菜单。只读输入在 Web 同样建立只读的原生输入节点，同步选区以支持复制，但拒绝平台正文修改；其他平台的只读内容继续并入文档选区。

占位文字与正文共用字体加载通知。字体表换代时，占位排版器同步丢弃旧段落，避免 Web 回退字体到达后仍显示缺字方框。

交互由内核的受保护方法 `onTapDown`、`onTap`、`onDoubleTap`、`onLongPress`、
`onFocus`、`onBlur`、`onKeyEvent`、`onAction` 分派。单击手势 `onTap` 调用控件的 `onPressed`，其余方法默认连接同名回调。
子类可继续覆写接管，不需要新增事件配置对象。
手势钩子在当前阶段的默认动作之前调用，保留 preventDefault；键盘钩子返回 ignored 时继续默认处理。
自定义编辑器通过相同的钩子处理业务事件。

编辑焦点只由内核保存，宿主通过 `focused` 读取。失焦时通过 `finishEditingOnBlur`
按输入规则确认组字并规整草稿，最后调用 `didChangeFocus`；不依赖外层焦点副本的更新时差。

### 输入法与撤销

- 每轮组字独立于之前的连续输入。确认后形成一步撤销；长度限制包含候选中未被最后一次差量改写的部分，格式化器收到的是组字前的正文和选区。
- 组字期间按键仍交给输入法。程序调用 `undo()` 仅放弃本轮候选，恢复被覆盖的选区，不把拼音加入重做；原有重做记录到确认新输入后才失效。
- 普通失焦和提交会确认组字。切到只读或禁用是宿主收回编辑权限，取消候选，不发起新输入连接。输入框清空或被外部模型更新时同样先取消候选，撤销恢复上次确认的值。
- 同一通知器或同一表单字段内的赋值仍可撤销。更换 `modelValue` 通知器、重置表单或改绑字段时，即使新旧文字相同也换成独立文档；旧选区、候选和撤销历史不能写进另一条记录。

[编辑历史](../../../../test/src/cores/editable/input/ime_history_test.dart) · [输入框与平台连接](../../../../test/src/base_widgets/forms/input_composition_test.dart)

## 无障碍语义

文本框根统一提供名称、占位提示、正文值、UTF-16 长度、实际焦点和编辑动作。
语义焦点直接读取 FocusNode，不复用排除只读状态的编辑激活标志；禁用或节点不可聚焦时不声明焦点资格。
`setText` 走 EditBuffer 的输入事务、规则、撤销及模型通知，`setSelection` 和字符／词导航复用现有选区逻辑。
动作执行时再次检查当前只读、禁用和挂载状态，避免旧回调越过新状态。

`rendering/semantics.dart` 的内部正文适配层将选区与滚动位置、边界动作并入根文本框，
过滤滚动容器、回收行和光标等布局节点，只保留可见行内控件的语义及原有坐标变换。
它不包围输入宿主的附属槽位，清除、密码和前后缀动作继续保持独立语义。
选区和滚动变化直接标记语义失效，不依赖正文值变化或重建；挂卸时同步管理缓冲区与滚动监听。

## 按职责查找

| 目录 | 职责 | 文件 |
| --- | --- | --- |
| 根目录 | 公开入口、组件声明、状态生命周期与视图组装 | `index.dart`、`view.dart`、`state.dart` |
| `document/` | 文档接口、平铺存储、文本修改、选区存储、组字和撤销历史 | `document.dart`、`flat_document.dart`、`edit_buffer.dart` |
| `input/` | 键盘、指针、平台输入法、同步窗口、输入几何及编辑命令 | `keyboard.dart`、`pointer.dart`、`ime.dart`、`ime_window.dart`、`geometry.dart`、`actions.dart` |
| `selection/` | 接入公共选择会话、内容导航及外层文档选择 | `backend.dart`、`navigation.dart`、`participant.dart` |
| `rendering/` | 行排版、视口布局、行内组件、占位文字、连续选区色带与正文语义适配 | `line.dart`、`layout.dart`、`inline.dart`、`inline_line.dart`、`placeholder.dart`、`semantics.dart` |
| `caret/` | 光标闪烁计时、位置动画与叠层绘制 | `blink.dart`、`motion.dart`、`overlay.dart` |

## 库与状态归属

- `view.dart` 是组件实现库。只有需要共享 State 私有成员的实现才归入该库，包括 `state.dart`、
  输入交互、光标动画与绘制、选区后端和语义适配。不要把实现文件挂到 `index.dart`。
- 其余实现按职责独立导入。例如 `input/ime_window.dart` 只需读取 `EditBuffer`，
  `rendering/layout.dart` 通过共享排版状态和回调与视图协作，不反向依赖 State。
  `rendering/inline_line.dart` 归属 `line.dart`，`styles/caret.g.dart` 归属 `styles/caret.dart`。
- 本地编辑选区由 `EditBuffer` 保存；外层文档选择经
  `EditableDocumentParticipant` 投影到 `EditableScope.documentSelection`。
- 选择手势、自动滚动和附属控件复用 `../selection/` 的公共设施。
  编辑器连续色带由 `rendering/layout.dart` 收集可见行并统一绘制，
  圆角轮廓工具保留在 `../selection/core/selection_path.dart`，由内核
  `selectionRadius` getter 控制，缺省为 0；不从 `Style` 读取。绘制不管理选择会话。

`enabledSelectionHandles`、`enabledMagnifier`、`enabledSelectionToolbar` 和 `enabledContextMenu` 分别控制反馈。反馈由`Components.instance.selectionStyle` 提供，见 [共用反馈控件](../selection/README.md#独立使用反馈控件)。

对应测试位于 [编辑器测试](../../../../test/src/cores/editable/) 的 `selection`、`input` 和 `caret` 目录。
