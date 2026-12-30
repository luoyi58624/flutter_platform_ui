# 开关、滑块与分段选择

按住 **Bell**，慢慢滑到 **Chime**，再滑到 **Echo** 松手。只有松手时才切换提示音。把音量调到 75%，关掉 **Sound** 再换到 iOS 18，重新开启时音量和提示音都会保留。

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
- 在 iOS 26 下，按住开关或滑块，滑钮会放大并逐渐透出轨道。拖动时亮斑跟着移动，松开后恢复实色。开启高对比度时不做折射，开启减少动态效果时不做放大。

## CupertinoSlider 滑块

- 默认连续调节 0 到 1。示例设置 `max: 100`、`step: 5`，每次键盘步进 5 个单位。
- `onChangeStart`、`onChanged` 和 `onChangeEnd` 分别用于开始调节、数值更新和调节结束。通过 `valueLabelFormat` 让读屏软件读出带单位的值。

## CupertinoSegmentedControl 分段选择器

- 为每个 `ButtonGroupItem` 提供唯一的 `value` 和显示内容 `child`。默认等分可用宽度，使用 `block: false` 按内容排版。
- 手指、笔或鼠标主键都能滑选。普通分段默认移出取消，例如下方的提示音。用作页签的版本切换栏开启了 `followFinger: true`，按住后移出也能左右预览，在栏外松手时提交最后跟随的分段。停在禁用项上或系统取消都保留原值。
- 在 **iOS 26** 文字右侧按下，匀速向左拖动，玻璃会保持起手时的偏移连续通过中线。只有轨道两端有阻尼，松手才吸附到选中项。指示器不会改变文字布局或点击区域。
- 方向键移动焦点并跳过禁用项，空格或回车确认。重复激活当前项不会清空选择。需要从外部清空时，向 `ValueNotifier<T?>` 写入 null。
