# Material 2 · 下拉选择、日期与时间

## 搜索一个城市，选择多种交通方式

在第一个框里输入「州」，选择城市后再清除。第二个框最多选两种交通方式，取消一项就能换选另一项。

<flutter-preview name="m2Select" expanded>

<<< @/../lib/examples/material2_ui/select.dart

</flutter-preview>

单选 `M2Select<T>` 用 `value` 和 `onChanged`，清空时要能接受 `null`。多选 `M2Select<T>.multi` 用 `values` 和 `onValuesChanged`，即使未选择也传空列表。每个 `SelectOption.value` 在同一组选项中必须唯一。

## 关联的两列：先选省，再选市

滑动第一列到「江苏」，第二列就会换成江苏的城市。再选择「苏州」，下方应显示「江苏 / 苏州」。

<flutter-preview name="m2Picker">

<<< @/../lib/examples/material2_ui/picker.dart

</flutter-preview>

`M2Picker` 通过 `options` 接收带 `children` 的 `PickerOption`。`onChanged` 一次给出整条路径，按列顺序读取即可。列之间互不影响时可以改用 `columns`。

## 限定预约时间

点日期打开日历，再选时间。可预约时段是 09:00 到 18:00，每 15 分钟一档。试着改选后取消，比较下方预约文字。

<flutter-preview name="m2Schedule">

<<< @/../lib/examples/material2_ui/schedule.dart

</flutter-preview>

`M2DatePicker` 使用 `DateTime` 表示日历日期，`M2TimePicker` 使用从午夜起算的 `Duration`，所以 `min`、`max` 也是时长。业务需要完整时间戳时，再把两者按业务时区组合。若日期面板语言不正确，请检查[应用入口](./)的语言和本地化委托。
