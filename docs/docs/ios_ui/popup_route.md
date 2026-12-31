# CupertinoDialogRoute 自定义模态路由

点 **Quality** 调整滑块。点遮罩放弃修改，点 **Apply** 把整数带回编辑器。再点 **Finish**，选择 **Save** 保存、**Discard** 恢复或 **Stay** 留在原地。自定义对话框里的返回值是枚举，不是布尔值。


<flutter-preview name="iosPopupRoute" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/popup_route.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/popup_route.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 如何选择

| 需求 | 入口 | 背景页面 |
| --- | --- | --- |
| 二选一，可异步校验 | [CupertinoAlertDialog.show](./alert_dialog) | 保持原大小 |
| 多项决策或自定义表单 | `CupertinoDialogRoute.show<T>` + `CupertinoDialogAction` | 保持原大小 |
| 从底部临时展开自定义内容 | `CupertinoModalPopupRoute.show<T>` + `CupertinoPopupSurface` | 保持原大小 |
| 仅从底部选择一个命令 | [CupertinoActionSheet.show](./action_sheet) | 保持原大小 |
| 连续拖动高度、承载另一页 | [CupertinoSheet.show](./sheet) | 随拖动退到后方 |

两个路由都能直接通过 `Navigator.push` 使用。`show` 还会捕获入口的主题、阅读方向和减少动态效果偏好。用 `useRootNavigator: true` 盖住整个标签容器。

对话框默认要求明确选择；底部弹层默认允许点击遮罩或系统返回。两者都尊重 `PopScope`。自定义操作由回调决定何时调用 `Navigator.pop`。面板外层已处理键盘和安全区，长内容请像示例一样在面板内部滚动。
