# CupertinoContextMenu 长按上下文菜单

在触屏上长按 **Travel notes**，或用鼠标右击这张卡片。选择 **Pin note** 后再次打开，命令变成 **Unpin**。灰色 **Share** 无法选择。点 **Archive** 后可用 **Restore note** 恢复。

<flutter-preview name="iosContextMenu" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/context_menu.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/context_menu.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

## 触发与关闭

把需要长按的内容传给 `child`，菜单由 `actions` 提供。普通轻点仍留给原组件。菜单从触点位置展开，空间不足时调整方向。触屏菜单打开后，也能按住菜单项滑选，松手执行。与从底部弹出的[操作菜单](./action_sheet)不同，它不需要单独的打开按钮。

- `CupertinoContextMenuAction` 用 `child` 设置标题，支持前后图标、`disabled` 和 `isDestructiveAction`。使用 `.divider()` 分组。
- 普通命令执行 `onPressed` 后自动关闭；有 `children` 的项用于进入子菜单，不执行父项命令。点击菜单外部可以收起，不选择任何操作。
- 用 `onOpenChanged` 监听开关状态，或用 `popupKey` 主动控制。空操作列表不会弹出菜单。
