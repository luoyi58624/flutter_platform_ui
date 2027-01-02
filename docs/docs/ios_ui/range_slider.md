# Slider.range 区间滑块

拖动左边的滑钮调整开始时间。**On release** 开启时，轨道先预览，松手后上面的时间才更新。关闭开关再拖，读数实时变化。点 **Reset** 回到 09:00–16:00。

<flutter-preview name="iosRangeSlider" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/range_slider.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/range_slider.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 端点与提交

- 用 `value` 控制两个端点，在 `onChanged` 中回传新列表；或用 `ValueNotifier<List<double>>` 绑定 `modelValue`。外部更新请替换列表。默认选中整个范围。
- `min`、`max`、`step` 与[单值滑块](./controls)的单位一致。默认允许穿越并交换端点身份，设为 `disableSwap: true` 可限制两个端点不能互相穿过。读数始终从小到大。
- 两种滑块都支持 `commitOnEnd`。默认实时写入；设为 `true` 时，指针取消会放弃本次预览，适合耗时的筛选。正常结束后还会调用 `onChangeEnd`。
- 两端可以分别用键盘和读屏调节。`valueLabelFormat` 的第二个参数为端点编号，0 表示下限，1 表示上限。
