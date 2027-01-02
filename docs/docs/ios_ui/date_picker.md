# IosDatePicker 日期选择器

初始日期是 **2024-02-29**。将年份滚到 2025，观察日期自动变为 2 月 28 日。再试试最早和最晚的年份，月份和日期会跟着收窄。

也可以在年份还没对齐中线时再次按住，立刻往回拖。中途经过的年份不会被当成最终选择，日期在松手并停稳后才更新。

<flutter-preview name="iosDatePicker" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/date_picker.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/date_picker.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

## 布局

默认 `mode: .date` 提供年月日三列。`.monthYear` 仅显示年月并返回该月第一个可用日期，`.time` 保留日期并调整时间，`.dateAndTime` 把连续日期和时分放在一起。含时间的模式会按分钟步长收窄可选范围，可在[时间示例](./time_picker)中试用。需要直接点选日历格时使用[月历](./calendar)。

## 日期模式的选择规则

- 用 `value` 控制日期，在 `onChanged` 中更新并回传；或用 `modelValue` 双向绑定 `ValueNotifier<DateTime>`。两者都不传且未绑定表单时，从今天开始。
- `minimumDate`、`maximumDate` 包含两端，只比较日历年月日。下界晚于上界时抛出 `ArgumentError`。传入范围外的值时只修正界面显示，不在构建时改写模型。
- 用户选择后提交本地时间零点。年月变化时先判断月末，再应用日期上下限。例如 1 月 31 日切到 4 月得到 4 月 30 日，不会跳到 5 月。
- 三列按年、月、日排列。示例上方的英文标题是普通布局，`labels` 则是各列的读屏名称。行高与键盘操作见[滚轮选择器](./picker)。
