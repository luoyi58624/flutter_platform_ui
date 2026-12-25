# Web 编辑器多行选区空白调查报告

- 调查日期：2026-12-24
- 代码基线：`05dc79c feat(example): 新增大文本编辑器示例`（调查期间未改仓库代码）
- 环境：Windows、Flutter 3.50.0（FVM default）、Chrome 159 无头模式、DDC debug Web 构建
- 状态：**直接原因已确认，Web 引擎丢弃该路径的底层原因待验证；未实施修复**

## 一、结论摘要

这是**编辑器选区底色的绘制问题**，不是正文丢失，也不是 `SegmentDocument` 的问题。

- 编辑器的选区底色由父布局节点 `RenderEditableLayout` 用一条由大量小矩形拼成的 `Path` 统一 `drawPath`。
- 每行文字由 `RenderEditableLine` 绘制：选区内原字形先用 `clipRect(difference)` 裁掉，再用选中字色（示例为白色）的覆盖层画回来。
- 在 Web 上满足下述触发条件时，`_paintSelection` 生成了非空、合法的路径并调用了 `drawPath`，但画面上**没有任何选区蓝色像素**；选区内的原字已被裁掉，剩下的白色覆盖字落在白底上，看起来就是整段空白。
- 点一下折叠选区后原文字立刻恢复，说明内容、选区范围都还在，只是这一帧的选择区绘制失败。
- 普通文档文本正常：它在同一次 `paintWithSelection` 里同时传 `selectionColor` 和 `selectedTextColor`，底色和覆盖字一起处理；编辑器是「父节点只画底色 + 行自己只画覆盖字」两条路径，所以只有编辑器会露出白底空白。

## 二、复现条件

本次无头 Chrome 复现实例使用大文本示例页；用户反馈默认编辑器同样能复现，且问题位于两者共用的 `RenderEditableLayout` / `RenderEditableLine` 渲染路径，与文档存储实现无关。本次调查未单独用自动化脚本复现默认示例的动态折行场景，这是后续应补齐的一步。

1. 打开大文本编辑器示例（`/#/large-editor`，`SegmentDocument`，10000 行，每行 44 字）。
2. 在第 1 行中间点击，用输入法插入一段 279 字的连续文本（无换行），使第 1 行由 1 行视觉行变成多行折行。
3. 等一帧，再从折行后的**后续视觉行（续行）内**按下起手，向下拖选。
4. 从起点到终点的整片选区变白：没有蓝色底色、选区文字不可见；松手后仍白。
5. 点击编辑区其他地方把选区折叠：文字立刻恢复。

无头 Chrome 环境：视口 1400×900，CDP `Input.insertText` 插入文本，鼠标事件完成拖选与点击。复现脚本为本次诊断临时文件，已清理。

### 实测对照

| 场景 | 结果 |
| --- | --- |
| 未编辑的短行，拖选多行 | 正常：蓝色底色 + 白色选中文字 |
| 默认编辑器窄视口（220px），未编辑、文字本来就折行 | 正常 |
| 编辑长段落使其动态折行后，从该行**第一视觉行**起手拖选 | 正常 |
| 编辑长段落使其动态折行后，从该行**后续视觉行**起手拖选（只选本行或继续选到后面各行） | **复现空白** |
| 段落折行后，只选它下面的短行（不碰折行行） | 正常 |
| 只插入短文本 `abc`（不改变行高）再拖选 | 正常 |
| 再对照：插入 80 字使第 1 行折成 2 个视觉行，但从首行起手拖选 | 正常 |
| 复现空白后，点击折叠选区 | 文字全部恢复 |
| 普通文档文本选区（非编辑器） | 用户确认正常；绘制路径也确实自画底色 |

用户截图中的情形与此吻合：空白从折行段落中间开始，到下一段之前结束；选区范围覆盖的行文字全部不可见且没有蓝色底。

## 三、绘制链路

### 3.1 编辑器

1. `EditableState.buildEditable` 把选区底色和选中字色写入 `EditableTextConfig`：`selectionColor`、`selectionTextColor`（`state.dart` 中 `_resolveConfig`）。
2. `RenderEditableLayout.paint` 在绘制子节点**之前**调用 `_paintSelection`（`rendering/layout.dart`）。`_paintSelection` 取 `_bandState`，调用 `_selectionPath` 遍历 `_scope.lines`，把每个可见行经 `selectionBands(selection, clip: ...)` 算出的矩形逐个 `path.addRect`，最后 `canvas.drawPath(path.shift(offset), Paint()..color = color..isAntiAlias = radius > 0)`。
3. 之后绘制各行。`RenderEditableLine.paint` → `EditableLineLayout.paintText` → `TextPainter.paintWithSelection(canvas, offset, boxes, selectedTextColor: ...)`（`rendering/line.dart`）。这里没有传 `selectionColor`：
   - 先用 `canvas.clipRect(rect, ClipOp.difference)` 把选区部分从正文基础绘制中裁掉；
   - 再创建 `selectionOverlay`（把整段文字前景色换成选中字色，示例为白），用 `clipPath` 限定在选区矩形内绘制。
4. 因此当父节点只把底色丢掉时，就会看到「白底白字」的空白；选区数据仍在。

### 3.2 普通文本（对比）

`div/text/selection.dart` 的 `_TextSelectionAdapter.paintText` 把 `selectionColor` 与 `selectedTextColor` **同时**传给 `TextPainter.paintWithSelection`。`painter.dart` 的 `paintWithSelection` 自身会：

- 先裁掉选区内原字并画选区外原字；
- 用 `drawRect` 逐块画 `selectionColor` 背景；
- 再用 `clipPath` 画选中字色覆盖层。

底色和字形覆盖在同一条绘制里，不会出现「底色整条缺失、覆盖字还在」的状态。所以普通文本正常不矛盾。

## 四、诊断证据

调查用临时打点方式（仅在本次排查期间加入，已还原；未提交）在 `RenderEditableLayout._paintSelection`、`_selectionPath` 打印选区、路径 bounds 和每次 `addRect`，同时用 CDP 截图统计像素颜色。

### 4.1 失败帧

- 选区：`baseOffset = 103, extentOffset = 593`（已编辑的第 1 行内起手，延续到后面短行）。
- 路径 bounds：`Rect.fromLTRB(16.0, 42.0, 1336.0, 276.0)`。
- 视口：`Rect.fromLTRB(0.0, 0.0, 1368.0, 763.0)`。
- `addRect` 数量：**361**，分布在 9 条视觉行带；每个矩形 `isFinite` 且 `left < right, top < bottom`，没有零宽/零高、重复或重叠。
- 控制台：无 `Runtime.exceptionThrown`、无 `console.error`。
- 截图像素：整张失败截图里颜色为选区蓝 `(51, 103, 209)` 的像素数为 **0**；空白区域为纯白。
- 与插入后、未选择前的截图 diff：变化范围 `(32, 168) - (1352, 392)`，恰好就是选区所在区域。底部其他行与页面其他部分不受影响。

### 4.2 正常对照帧

- 同一段落插入后，从首个视觉行起手：选区 `1 → 593`，路径 bounds `(16.0, 16.0, 1348.2, 276.0)`，**437** 个矩形；蓝色像素大量出现，选区文字正常显示。
- 说明不是「矩形数量超限」这么简单：正常帧的 437 个矩形比失败帧的 361 个还多。
- 只选折行下方的短行也正常，说明并非编辑后整个编辑器都坏掉。

### 4.3 Web 与 flutter_tester 的差异

- 在 Web 上，`TextPainter.getBoxesForSelection` 把一条满宽折行行的选区拆成 **58–67 个小矩形/视觉行**（每个约 15px 或 30px 宽），`_selectionPath` 把它们逐个 `addRect`。
- 在 `flutter_tester` 里，同样选区由 `EditableLineLayout.boxes()` 返回的是合并后的少量大矩形（例如探测时第 1 行折行选区为 5 个矩形）。用临时探针穷举该行 `from/to` 选区，`selectionBands` 输出的矩形均为有限合法值，没有零宽/零高或重叠。
- 因此 Web 上这条 `Path` 的子路径数被平台差异显著放大；是否因此触发 Web 渲染引擎对某类路径的处理异常，是下一步要验证的假设。

### 4.4 已经排除/不是原因的部分

- 不是正文内容被修改：点击折叠选区后文字恢复。
- 不是 `SegmentDocument` 分片、快照或文本读取：用户反馈默认 `Editable` 示例也出现；且问题位于共享的渲染层（`RenderEditableLayout` / `RenderEditableLine`），两个文档实现都会走。
- 不是选区范围计算错误：打点显示的 range 与拖选位置一致，变化区域恰好等于选区范围。
- 不是 `selectionBands` 生成了非法/退化矩形导致断言：没有异常、没有非法 Rect。
- 不是单纯矩形数量：正常帧的矩形更多但渲染正常。
- 不是全局所有选区坏掉：普通文本、未折行的编辑器、以及折行的第一视觉行起手都正常。

## 五、根因判断

### 已确认

- 失败时 `_paintSelection` 已执行，`_selectionPath` 返回非空且几何合法的 `Path`，`drawPath` 被调用；但 Web 画面上没有该路径的颜色输出。
- 与此同时行内的 `paintWithSelection` 确实按设计裁掉了选区内原字并画了白色覆盖层，于是整体呈现为空白。
- 触发与「文字被编辑后动态折成多行」以及「拖选起点在折行的续行内」相关。

### 待验证

- 为什么 Web 引擎没有把这条 `Path` 画出来。需要进一步确认是 CanvasKit/SkWasm 的路径填充问题，还是它与 `clipRect`、`save/restore` 组合的交互问题；目前只确认到 `drawPath` 调用无可见输出这一层。
- 用户反馈默认编辑器也复现；本次自动化证据来自大文本示例，默认示例的动态折行场景未单独跑无头复现（共享代码路径相同）。

## 六、建议的修复方向（未实施）

1. 在 `EditableLineLayout.boxes()` 或 `RenderEditableLine.selectionBands()` 中，把**同一视觉行内相邻的选区 box 合并成每行一个 Rect**，再交给 `_selectionPath`；`roundedSelectionPath` 继续按视觉行矩形生成轮廓。这样可同时减少 Web 端的 Path 子路径数，避开逐小框拼大 Path。
2. 或者退一步让 `_paintSelection` 对每行合并后的矩形直接 `drawRect`（或按行绘制底色），而不是先把上百个小矩形拼成一条复合 `Path`；圆角模式仍可用合并后的少量矩形构造路径。
3. 修复前先补可重跑的 **Web 渲染回归**（无头 Chrome / Playwright 类），场景为：插入长段落→折行→从续行起手拖选→检查选区底色像素存在、文字不空白、折叠后恢复。`flutter_tester` 的几何单测无法捕获这个平台差异。

## 七、调查现场清理

- 临时加在 `lib/src/cores/editable/rendering/layout.dart` 的打印已通过 `git restore` 还原。
- `.temp` 下本次创建的脚本、Chrome profile、日志和截图：已清理。
- `example/.temp` 的临时探针测试：已清理。
- 调查报告写入前工作区为干净状态（基线 `05dc79c`）。
