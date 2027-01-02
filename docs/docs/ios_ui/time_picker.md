# 时钟、日期时间与计时器

**Date** 把日期与时分排列在同一组滚轮中，向上拨动日期列，试着跨过 12 月 31 日。切换到 **Clock** 调整上午、下午；**Timer** 则选择时长，单位固定，只有数值随手势滚动。

<flutter-preview name="iosTimePicker" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/time_picker.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/time_picker.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

| 组件 | 值和适用场景 |
| --- | --- |
| `IosDatePicker` | DateTime。默认 `.date`，也可使用 `.time`、`.dateAndTime` 和 `.monthYear` |
| `IosTimePicker` | 当天零点起算的 Duration，支持 12/24 小时制和上下界。默认显示时分，传 `secondInterval: 1` 显示秒列 |
| `IosTimerPicker` | 不足一天的时长，支持 `.hm`、`.ms`、`.hms`，不负责倒计时 |

分钟与秒步长须为 60 的正因数。时间边界向区间内合法刻度对齐，若没有任何可选刻度，独立滚轮会拒绝无效配置。通过 `Tokens.picker` 设置 `IosPickerThemeData`：`labels` 自定义单位、时段和读屏名称，`use24hFormat` 控制时制，不影响计时器。

日期时间模式按本地日历分量组合日期，先定位日期、再按当天可选时间限制时分。年月模式返回该月第一个可选日期，不会把 31 日带进下月。另见[日期滚轮](./date_picker)和[确认式选择字段](./picker_field)。
