# 文本选择与放大镜

在手机示例里长按 **marina**，继续横向拖动查看放大镜，松开后拖动两端手柄调整选区。点 **Caps** 只把选中的部分转成大写。空间不足时，点工具栏末尾的箭头查看更多操作。下方提示也能选中复制，但不能编辑。

<flutter-preview name="iosTextSelection" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/text_selection.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/text_selection.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 不需要另加一层手势

- [输入框和搜索框](./fields)自带编辑器。普通正文需要包一层 `DocsSelection`。安装 `CupertinoComponents` 或 `CupertinoApp` 后，两者都使用当前子树的选区预设。
- **手指**：长按拖选或拖动手柄时，手指移出文字区域，`CupertinoMagnifier` 仍会显示。镜框横向跟手，取景中心停在当前行的可见范围内。松手后切换为 `CupertinoTextSelectionToolbar`，自动避让键盘和屏幕边缘。剪切、粘贴等命令**不**启用跨区域跟随。
- **鼠标**：选中文字后右键显示带快捷键的竖向菜单。Web 使用浏览器和编辑器实际支持的交互，体验触屏工具栏请在移动端运行示例。
- iOS 18 和 26 都使用 iOS 手柄及镜框运动，切换组件预设不会修改真实设备平台。打开“减少动态效果”后镜框直接跟随，不等待进退场动画。

## 追加命令

通过 `CupertinoThemeData.selectionStyle` 或 `CupertinoComponents.selectionStyle` 安装 `CupertinoSelectionStyle`。标准按钮按能力显示，`additionalActions` 仅追加当前场景的命令。

先判断 `selection.canReplace` 和 `selection.selectedText`；选区可能来自只读文档、图片或密码框。调用 `selection.replace` 仅替换本轮有效选区。异步操作返回前，用户可能已切到另一段文字，请用 `selection.isActive` 确认仍是原选区。关闭工具栏用 `close()`，取消选区用 `clearSelection()`。
