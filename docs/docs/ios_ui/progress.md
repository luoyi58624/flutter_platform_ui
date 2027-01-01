# Progress 任务进度

点加、减号调整完成量。圆环和进度条使用相同的计数，进度条还显示已缓冲的部分。点 **Estimate** 切换为不确定进度，再点 **Show count** 恢复。


<flutter-preview name="iosProgress" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/progress.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/progress.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 已知与未知进度

- `value`、`buffer`、`max` 使用相同单位，默认总量为 100；使用比例时设 `max: 1`。超出总量的进度按已完成绘制；缓冲不会画到完成量后方。
- 不传 `value` 时显示不确定进度。条形按阅读方向填充，环形可在中心插入按钮或读数。只需要忙碌标志时用[加载指示器](./activity_indicator)。
- 跟随手指实时更新时设置 `duration: .zero`。开启减少动态效果后，不确定进度不持续运行动画。
- 默认报告百分比。在外层 Div 中设置 `semantics: .new(label: '下载', mergeDescendants: true)` 可将任务名与进度合并播报。圆环中央有独立操作按钮时，不合并后代。
