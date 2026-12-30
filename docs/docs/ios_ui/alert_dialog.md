# CupertinoAlertDialog 确认对话框

点 **Remove ticket**，先点 **Cancel** 检查车票仍在，再打开对话框并点红色 **Remove**。示例只修改本地状态，点 **Restore** 可以恢复。

<flutter-preview name="iosAlertDialog" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/alert_dialog.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/alert_dialog.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

## 如何判断结果

`CupertinoAlertDialog.show` 返回 `Future<bool>`，只有确认成功才得到 true。取消或通过允许的系统返回、遮罩关闭都会得到 false。等待结束后先检查页面是否还挂载，再更新状态。

- 默认需要点按钮做出选择。设置 `dismissible: true` 后也能点击遮罩或系统返回退出，这两种退出不会调用 `onCancel`。
- `onConfirm` 和 `onCancel` 可同步或异步返回布尔值，表示是否允许关闭。返回 false 保留对话框；等待时显示进度并防止重复操作。
- 在触屏上按住 **Remove** 滑回 **Cancel** 再松手，只执行取消。滑选范围只包括按钮，不接管对话框内的滚轮或输入框。
- `isDestructiveAction` 将确认操作标为红色，不会自动执行删除。需要二次确认时，实际修改应放在拿到确认结果之后。
- `content` 也可以是组件。[设置列表](./list_section)演示了如何嵌入滚轮，仅保存确认后的草稿。

需要三个或更多操作、保留对话框就地修改内容，或返回布尔值以外的结果时，使用 [CupertinoDialogRoute 与 CupertinoDialogAction](./popup_route)。自定义 `actions` 不与内置的确认、取消回调混用。
