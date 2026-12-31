# 编辑器：换行与按行定位

保持 **Long**，点 **Line 80**。用横向滚轮或滚动条查看行尾，再点 **Line start**，第 80 行仍在眼前。修改一段正文，切到 **Wrap**，刚才的修改会保留。

<flutter-preview name="scrollEditor" expanded>

::: code-group

<<< @/../lib/examples/scroll/editor.dart#usage [Usage]

<<< @/../lib/examples/scroll/editor.dart#actions [Line and offset]

<<< @/../lib/examples/picker.dart [Picker]

<<< @/../lib/examples/scroll/action.dart [Jump button]

<<< @/../lib/examples/scroll/editor.dart [Full example]

:::

</flutter-preview>

## 逻辑行与视觉行 {#wrap}

正文用换行符分成 100 个逻辑行。**Long** 关闭 `softWrap`，一条日志占一行，可以横向查看长行。**Wrap** 按可用宽度折行，同一条日志可能占多个视觉行。两种模式都以纵向为主轴，正文拖动不会同时平移两条轴。

示例用 `SizedBox` 给正文 184 像素的窗口。要让短文按内容增高、长文超过上限再滚动，改用松约束并设置 `minLine` 和 `maxLine`。`maxLine: 1` 是单行模式，不会自动换行。

## 该按行号、光标还是像素定位？ {#drivers}

在切换按钮外创建稳定的 `GlobalKey<EditableState>`，把它传给 `Editable.key`。按钮点击时从 `editor.currentState` 读取状态，正文已经有自己的滚动视口，不用在外面再包一层 `Scroll`。

| 目的 | 调用 | 结果 |
| --- | --- | --- |
| 查看第 80 个逻辑行 | `state.revealLine(79)` | 行号从 0 开始，尽量居中，不修改选区 |
| 回到当前行的左边缘 | `state.scrollState?.scrollTo(x: 0)` | 只把横向偏移归零，保留纵向位置和光标 |
| 显示匹配文字的活动端 | `state.revealCaret()` | 先用 `setSelection` 设好选区，再让光标进入可见区域 |

`revealLine` 和 `revealCaret` 都返回 `Future<bool>`。需要等排版完成后再读取位置时，先 `await` 并检查结果。切到 Wrap 后不要用「行号 × 行高」推算位置：视觉行数会随窗口宽度变化。插入或删除换行符也会改变后续逻辑行的编号。

[查找与替换](../core_widgets/editable#find) · [监听选区和保存草稿](../core_widgets/editable#checkpoint) · [测量已排版区域](../core_widgets/editable-rendering#geometry) · [编辑器 API](../core_widgets/editable-api)
