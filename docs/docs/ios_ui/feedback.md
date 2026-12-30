# CupertinoBanner 应用内通知与空状态

点 **Archive**。顶部出现一条通知，点 **Undo** 可以撤销；也可向上滑走，再从空状态点 **Restore**。底部的 **Restored** 提示不挡住页面点击。


<flutter-preview name="iosFeedback" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/feedback.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/feedback.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 通知的范围与生命周期

- `CupertinoBanner.show` 是应用内通知，不需要系统推送权限。提供操作时同时传 `actionLabel` 和 `onAction`。超时、上滑或关闭都不会触发操作。
- `CupertinoToast.show` 适合只读状态，自动避开键盘和已登记的底栏。不抢焦点，不拦截指针。
- 两者返回 `NoticeController`。同一个 `group` 的下一条通知会替换上一条。用 `close()` 主动关闭，等待 `closed` 可确认退场完成。时长设为 `Duration.zero` 会一直保留；启用辅助导航时带操作的横幅也不会自动消失。
- 弹层可以比发起页面活得更久，修改页面状态前要检查 `context.mounted`。

## 空状态

`CupertinoContentUnavailableView` 组合插图、标题、说明和一组可换行的操作，短视口可滚到操作区。搜索无结果可改用 `.search(query: ...)`。行内图文用 `CupertinoLabel`；纯图标模式仍保留标题供读屏使用。
