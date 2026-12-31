# CupertinoToolbar 工具栏

按住 **Warm** 往上拖到插画里，再横向移到 **Cool** 上方。玻璃会跟随，松手时 **Dusk** 才变为 **Dawn**。右侧也可以从 **Flip** 开始拖到 **Grid** 上方，松手切换构图线。缩窄窗口后从省略号里找收起的工具。


<flutter-preview name="iosToolbar" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/toolbar.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/toolbar.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 分组与收纳

- `CupertinoToolbarItem` 接受文字、图标和命令。图标模式仍需填写 `label`，用作读屏名称和更多菜单文案。传 `onPressed: null` 禁用此项。
- 默认 `followFinger: true`，只跟随从可用工具按下的指针。`.spacer()` 将两侧拆成独立的 `TouchActionScope`。从 **Warm** 拖到 **Grid** 上方，玻璃最多跟到左组的 **Cool**，松手只会调色。宽度不足时也不会把两个组拼成一组滑选。
- 如果一整栏的操作都需要移出取消，设置 `followFinger: false`。标记了 `isDestructiveAction` 的工具和“更多”按钮始终要实际命中才能执行，禁用项和系统取消不会触发命令。
- `selected` 由业务状态决定，与当前按下的工具分开。iOS 26 的浮动材质会根据高对比度和减少动态效果设置降级。
- `itemExtent` 决定收纳时机。宽度不足时只保留放得下的项，其余转入[更多菜单](./menu)。工具栏可放在 `CupertinoPageScaffold.bottomBar`，或像示例一样悬浮在内容上。
