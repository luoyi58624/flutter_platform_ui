# CupertinoToolbar 工具栏

在 **Warm** 和 **Cool** 间按住滑动，观察圆角高光如何跟随触点。抬手才改变色调。用 **Flip** 翻转插画，用 **Grid** 开关构图线；缩窄窗口后从省略号里找收起的工具。


<flutter-preview name="iosToolbar" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/toolbar.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/toolbar.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 分组与收纳

- `CupertinoToolbarItem` 接受文字、图标和命令。图标模式仍需填写 `label`，用作读屏名称和更多菜单文案。传 `onPressed: null` 禁用此项。
- `.spacer()` 将两侧的操作拆成独立组。每组用 `TouchActionScope` 处理滑选，滑到组外松开不会误触另一组。
- `selected` 由业务状态决定，与当前按下的工具分开。iOS 26 的浮动材质会根据高对比度和减少动态效果设置降级。
- `itemExtent` 决定收纳时机。宽度不足时只保留放得下的项，其余转入[更多菜单](./menu)。工具栏可放在 `CupertinoPageScaffold.bottomBar`，或像示例一样悬浮在内容上。
