# 确认式字段与级联滚轮

点 **Standard**，选 **First** 后点 **Cancel**，原值不变；再次选择并点 **Done** 才生效。点 **09:15** 选择出发时间。下面是直接生效的级联滚轮，切换到 **Italy** 时，城市会跟着切到 **Milan**。

<flutter-preview name="iosPickerField" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/picker_field.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/picker_field.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 草稿与提交

`CupertinoPickerField<T>`、`CupertinoDatePickerField`、`CupertinoTimePickerField` 共用 [Sheet](./sheet) 和基础层 PickerSession。打开后先更新草稿，确认后再写回；取消、下拉关闭、字段被禁用或外部模型改变都会使旧会话失效。也可以放进[表单行](./form)，只传 prop。

日期字段可选 `calendar: true` 改为[月历](./calendar)。日期与时间的确认式字段使用 `min` 和 `max` 限定范围。没有可选值时，触发器不可操作。

## 多列联动

`CupertinoMultiPicker<T>` 提交完整路径。用 `options` 和 PickerOption.children 定义级联选项，或用 `columns` 传互相独立的列，二者不可同时提供。独立列切换时不会改写其他列，级联父项变化时重新选取下游可用项。

用 `selectionOverlay` 替换选中带，或传 null 隐藏。若要拼合多个独立[滚轮](./picker)，可通过 `CupertinoPickerDefaultSelectionOverlay` 的 `capStartEdge`、`capEndEdge` 分别关闭内侧圆角。
