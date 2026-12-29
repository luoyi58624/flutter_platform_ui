# CupertinoActionSheet 操作菜单

点 **List actions**，选择 **Pin list** 将清单置顶。再次打开菜单，点 **Cancel** 或遮罩，置顶状态保持不变。红色 **Remove list** 只影响示例状态，可点 **Restore** 恢复。

<flutter-preview name="iosActionSheet" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/action_sheet.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/action_sheet.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

## 处理选择与取消

`CupertinoActionSheet.show<T>` 从底部弹出菜单。每个 `CupertinoActionSheetAction<T>` 用 `value` 保存业务值，用 `child` 显示操作名称。选中后得到该值；取消、点遮罩或系统返回时得到 `null`。等待结果后，先确认页面仍然挂载、结果非空，再修改业务状态。

- `isDefaultAction` 加粗建议操作，`isDestructiveAction` 用红色标出危险操作。它们只影响显示，不会自动执行操作或二次确认。
- `disabled` 禁止选择单项。`dismissible: false` 阻止遮罩和系统返回关闭菜单，独立的取消按钮仍可用。
- 在触屏的短菜单中按住一个操作，滑到另一行松手，只执行最后一行。可以滑回 **Cancel** 取消。长菜单先长按再滑选，靠近边缘会自动滚动；直接上下拖动只滚动列表。
- 弹层默认使用最近的导航器。需要覆盖整个应用时传 `useRootNavigator: true`。在已有浮层中也可以直接构建 `CupertinoActionSheet`，用 `onSelected` 和 `onCancel` 自行处理结果。
- iOS 18 使用分组圆角，iOS 26 使用更大的圆角和半透明背景。面板会避开软键盘与安全区，空间不足时可滚动。开启减少动态效果时不播放滑入动画。
