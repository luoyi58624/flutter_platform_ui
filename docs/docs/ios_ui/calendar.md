# IosCalendar 月历

这个预约日历只允许选择工作日。点 **29** 选中闰日，再按月份标题打开年份网格，切到 2025 年。浏览年份和滑动翻月不会改写下方日期，只有激活可用日期才会提交。

<flutter-preview name="iosCalendar" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/calendar.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/calendar.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

- `minimumDate` 和 `maximumDate` 包含两端，比较本地日历日期。用 `selectableDayPredicate` 设置额外限制，例如跳过休息日。
- 使用 `Tokens.picker` 的 `IosPickerThemeData` 设置星期与翻月文案。星期标签按周日至周六提供，`weekStart` 决定排版从哪一天开始。月份标题、前后翻月的读屏名称也可以自定义。
- 方向键移动光标，Page Up / Page Down 翻月，Enter 或空格确认。年份网格支持跳转和虚拟滚动。
- 希望确认后再提交？使用 [DatePicker](./picker_field) 的 `calendar: true`。
