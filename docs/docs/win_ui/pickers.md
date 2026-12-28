# Windows · 日历、时间与颜色

## 常驻月历与弹出字段

先点月历中的另一天，观察日期框。然后打开日期框改选并确认，月历也会跟着改变。时间单独选择，每 15 分钟一档。

<flutter-preview name="winAppointment" expanded>

<<< @/../lib/examples/win_ui/appointment.dart

</flutter-preview>

`WinCalendar` 和 `WinDatePicker` 共用一个 `DateTime`，前者适合需要随时查看整月的页面，后者适合紧凑的表单。`WinTimePicker` 用从午夜开始的 `Duration` 表示时间。示例没有把时间写回日期，因此改日期不会清空已选时刻。

## 预设色与自定义颜色

点击色块，查看下方色样和十六进制值。点「自定义颜色…」调整颜色，先取消，再试一次并完成。只有完成时色样才会更新。

<flutter-preview name="winColor">

<<< @/../lib/examples/win_ui/color.dart

</flutter-preview>

离散选项用 `WinColorPalette`；聚焦色板后可以用方向键移动、回车确认。`WinHyperlink` 在这里触发 `WinColorPicker.show`，并不跳转网页。传入 `initial` 初始化草稿，取消或关闭返回 `null`。需要透明度时开启 `alpha`，十六进制格式为 `#AARRGGBB`。
