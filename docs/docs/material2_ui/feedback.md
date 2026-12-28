# Material 2 · 提示、对话框与抽屉

## 保存后提示，归档后允许撤销

悬停或长按「保存」先查看说明，点击后会短暂显示「已保存」。再点「归档」，在底部消息里点「撤销」，归档按钮会重新可用。

<flutter-preview name="m2Feedback" expanded>

<<< @/../lib/examples/material2_ui/feedback.dart

</flutter-preview>

`M2Tooltip` 描述目标，`M2Toast.show` 用于不需要操作的结果，`M2Message.show` 接受包含按钮的组件。示例把消息的 `duration` 设为 `.zero`，所以要保存返回的 `NoticeController`，在撤销或页面销毁时显式 `close()`。

## 从抽屉返回结果，确认后再移动

点击「移动到…」，选「工作」，先在确认框里取消，检查当前位置没有变化。再选一次并确认。选当前文件夹或直接关闭抽屉都不会进入确认环节。

<flutter-preview name="m2Overlays">

<<< @/../lib/examples/material2_ui/overlays.dart

</flutter-preview>

`M2Drawer.show<String>` 的类型参数与 `Navigator.pop(context, name)` 传回的值一致。关闭抽屉没有选择时结果为 `null`。`M2DialogConfirm.show` 只在确认成功时返回 `true`。两次等待之后都要检查 `mounted`，再使用页面上下文或更新状态。

需要在确认框中校验表单时，可以让 `onConfirm` 返回 `submit()` 的结果：返回 `false` 保留弹窗。需要完全自定义内容与操作区时，改用 `M2Dialog`。
