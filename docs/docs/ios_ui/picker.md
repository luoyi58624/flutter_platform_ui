# IosPicker 滚轮选择器

需要多列联动、先编辑再确认，或想定制滚轮中间的选中带？参见[确认式字段与级联滚轮](./picker_field)。

向上拖动滚轮并松手，使 **10:00 (full)** 靠近中线。这个班次已满，滚轮会跳过它，顶部显示最终选中的出发时间。也可直接点选可用行。

<flutter-preview name="iosPicker" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/picker.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/picker.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

## 值与选项

- 使用非空的 `List<PickerOption<T>>`。每个 `value` 在列内唯一，`label` 可传文字或组件；自定义标签建议另传 `semanticLabel`。这是单列选择器，不展开子选项。
- 用 `value` 控制选择，或用 `modelValue` 双向绑定。拖动中只预览，停稳时报告业务值，不报告数组下标。父级未回传新值时，滚轮会重新对齐原来的 `value`。
- 滚动尚未结束时可以再次按住，继续拖动或反向拖动，无需等待吸附完成。支持鼠标拖动和滚轮；嵌套在长页面中时，鼠标滚轮优先调节当前列，到达边界再滚动页面。
- 禁用项不能点选。停到禁用项时先沿滚动方向寻找可选项，到边界时再回退。所有项均禁用时无法调节。

## 尺寸与辅助操作

在 `Tokens.picker` 中通过 `PickerThemeData.itemStyle.minHeight` 设置最小行高，`visibleItemCount` 使用正奇数，默认五行。聚焦后可按上下方向键逐项调节，按 Home 或 End 选中首个或末个可用项。读屏软件也可以增减。需要点保存后再提交时，参阅[设置列表里的草稿示例](./list_section)。
