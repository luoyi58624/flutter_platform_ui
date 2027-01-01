# Select 与 Picker 选择器

## 默认用法 · 单选

打开选项，试试不可选的 Ely。按 ↑、↓、Home 或 End 移动高亮，按 Enter 确认。键盘导航会跳过禁用项，滚轮或拖动只移动列表，不改变选中值。

`panelStyle.width` 和 `panelStyle.maxHeight` 包含面板留白。`optionStyle.minHeight` 指定候选的最小行高。打开时，选择器按列表的实际可用高度显露高亮行；可用高度不足一行时，行中心对准窗口中心。关闭再打开会按当前值重新定位，不沿用上次浏览的位置。

<flutter-preview name="baseSelect" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/select.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/select.dart [Full example]

:::

</flutter-preview>

## 搜索、清空和限量多选

键入一个字母筛选，最多添加两座城市。搜索焦点留在输入框；打开多选列表时，按候选顺序定位到第一个可用的已选项，而不是最近一次勾选的项。

<flutter-preview name="baseMultiSelect">

::: code-group

<<< @/../lib/examples/base_widgets/multi_select.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/multi_select.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/multi_select.dart [Full example]

:::

</flutter-preview>

## 滚轮联动 · 跳过禁用项

切换左列，右列跟着换一组城市。

<flutter-preview name="basePicker">

::: code-group

<<< @/../lib/examples/base_widgets/picker.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/picker.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/picker.dart [Full example]

:::

</flutter-preview>

## 日期区间与时间步长

日期限定在 2027 年 4 月，预约时间每 15 分钟一档。

<flutter-preview name="baseSchedule">

::: code-group

<<< @/../lib/examples/base_widgets/schedule.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/schedule.dart#time [Time]

<<< @/../lib/examples/base_widgets/schedule.dart [Full example]

:::

</flutter-preview>
