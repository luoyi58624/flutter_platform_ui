# 开关、滑块与分段选择

拖动音量滑块，把音量调到 75%。关闭 **Sound** 后，音量不会归零，但滑块不能再调节。点击 **iOS 18** 和 **iOS 26** 切换外观，再打开开关，观察音量是否仍是 75%。

<flutter-preview name="iosControls" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/controls.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/controls.dart#version [Switch version]

<<< @/../lib/examples/ios_ui/controls.dart [Full example]

:::

</flutter-preview>

独立运行时，先把[入门示例](./#运行第一个按钮)的 **Full example** 保存为 `lib/start.dart`，再把本页的 **Full example** 保存为 `lib/main.dart`。

三个组件都可以用 `value` 设置初值，或用 `modelValue` 双向绑定，不能同时传入。不提供 `onChanged` 仍可操作；要阻止操作请设置 `disabled: true`。

## CupertinoSwitch 开关

- 支持轻点、横拖和空格键。拖动时先预览，松开越过中点才切换。可用 `activeColor` 设置开启时的轨道颜色。
- `onChanged` 可以返回 Future。等待确认时滑钮显示[加载指示器](./activity_indicator)，不会重复提交。成功后写入模型，失败时保留原值。直接修改外部模型不会等待确认。
- 在 iOS 26 下按住滑钮会呈现玻璃质感。开启高对比度时保留实色。

## CupertinoSlider 滑块

- 默认连续调节 0 到 1。示例设置 `max: 100`、`step: 5`，每次键盘步进 5 个单位。
- `onChangeStart`、`onChanged` 和 `onChangeEnd` 分别用于开始调节、数值更新和调节结束。通过 `valueLabelFormat` 让读屏软件读出带单位的值。

## CupertinoSegmentedControl 分段选择器

- 为每个 `ButtonGroupItem` 提供唯一的 `value` 和显示内容 `child`。默认等分可用宽度，使用 `block: false` 按内容排版。
- 方向键移动焦点并跳过禁用项，空格或回车确认。重复激活当前项不会清空选择。需要从外部清空时，向 `ValueNotifier<T?>` 写入 null。
