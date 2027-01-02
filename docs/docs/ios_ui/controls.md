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

三个组件都可以用 `value` 控制当前值，在 `onChanged` 中更新并回传；也可以用 `modelValue` 自动双向绑定，无需手写回调。两者不能同时传入。要阻止操作请设置 `disabled: true`。

## Switch 开关

- 支持轻点、横拖和空格键。拖动时先预览，松开越过中点才切换。在 `style.vars` 的 `Tokens.switchControl` 中配置 `SwitchThemeData`，通过 `trackStyle.onSelected.bgColor` 设置开启时的轨道颜色。
- 先横拖，再将手指移到下方提示音一行，仍可左右控制开关，不会选中经过的提示音。系统取消手势时，开关回到原位。
- `onChanged` 可以返回 Future。等待确认时滑钮显示[加载指示器](./activity_indicator)，不会重复提交。使用 `value` 时仍以父级回传为准；其他模式成功后才提交，失败时保留原值。直接修改外部模型不会等待确认。
- 在 iOS 26 下，按住开关或滑块，滑钮会放大并逐渐透出轨道。拖动时亮斑跟着移动，松开后恢复实色。开启高对比度时不做折射，开启减少动态效果时不做放大。

## Slider 滑块

- 默认连续调节 0 到 100。示例设置 `max: 100`、`step: 5`，每次键盘步进 5 个单位。
- 从滑钮开始横拖后，移到上方版本栏也可继续左右调节音量，不会切换版本。需要仅在松手时写回，设置 `commitOnEnd: true`。
- 在 `style.vars` 的 `Tokens.slider` 中配置 `SliderThemeData`。用 `builder` 替换整条轨道，用 `trackHeight` 指定厚度。例如[取色器](./color_picker)在滑钮下方显示渐变色带，不叠加单色填充。
- `onChangeStart`、`onChanged` 和 `onChangeEnd` 分别用于开始调节、数值更新和调节结束。通过 `valueLabelFormat` 让读屏软件读出带单位的值。

## ButtonGroup.single 分段选择器

- iOS 下的横向 `ButtonGroup.single` 使用分段外观。用 `Option` 的 `label` 和 `value` 声明选项，`block: true` 等分可用宽度。
- 按住后分段始终跟随手指，也支持笔和鼠标主键。按住 **Bell**，先向上移到版本栏，再横向拖到 **Echo** 上方松手。只有提示音会改成 **Echo**，版本、音量和开关都不变。停在禁用项上或手势被系统取消都会保留原值。
- 在 **iOS 26** 文字右侧按下，匀速向左拖动，玻璃会保持起手时的偏移连续通过中线。只有轨道两端有阻尼，松手才吸附到选中项。指示器不会改变文字布局或点击区域。
- 方向键移动焦点并跳过禁用项，空格或回车确认。示例设置了 `mandatory: true`，重复激活当前项不会清空选择。需要从外部清空时，向 `ValueNotifier<T?>` 写入 null。
