# CupertinoMenuButton 下拉菜单与气泡

点 **Sort** 改成按名称排列，或按住一个选项滑到另一项再松开。长按 **Filter** 查看提示，轻点后选 **Favorites**。这两个浮层都锚定在按钮旁，不改变页面栈。


<flutter-preview name="iosMenu" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/menu.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/menu.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 命令与自定义内容

- `CupertinoMenuButton` 含可聚焦的触发按钮。自定义触发区域用 `CupertinoMenuAnchor`。空列表不展开。
- `CupertinoMenuItem` 支持分组、分隔线、勾选、快捷键、图标、禁用和危险操作。用 `children` 建立子菜单，父项只展开分支。按 Escape 逐层收起。需要在指针位置展开时用[上下文菜单](./context_menu)。
- `CupertinoPopover` 的 `builder` 接收当前面板的关闭回调。不要用 `Navigator.pop` 关闭锚定面板。默认绘制指向锚点的箭头，设置 `arrow: false` 改用 `CupertinoPopupSurface`。
- 默认轻点触发。已在子按钮的 `onTap` 中调用 `popupKey.currentState?.toggle()` 时，将 `triggers` 设为空，避免重复开关。
- `CupertinoTooltip` 为长按、悬停和读屏提供短提示。带操作的说明应放入气泡，不能只靠提示文字来完成任务。
