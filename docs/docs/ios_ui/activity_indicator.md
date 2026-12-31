# CupertinoActivityIndicator 加载指示器

点 **Start** 开始转动，再点 **Pause** 暂停。指示器停在当前帧，仍然占据相同空间。它适用于无法预测完成时间的任务。

<flutter-preview name="iosActivity" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/activity_indicator.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/activity_indicator.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

- `radius` 是半径，默认 10。示例半径为 12，指示器占用 24 × 24 逻辑像素。
- `color` 默认随明暗外观变化。两套预设都使用八段短线，不把加载状态做成玻璃按钮。
- `animating` 默认为 true。系统开启减少动态效果时，即使设置为 true 也保持静止。
- 用 `semanticLabel` 说明正在执行的任务。如果旁边已有同样的文字，可以省略。
