# IosColorWell 与取色器

页面里直接调色用 `IosColorPicker`。如果用户还需要比较原色和新色，把 `IosColorWell` 放在导航栏或表单中，等点「完成」再应用。试着先在下方选一种颜色，然后点右上角的色环修改草稿，分别试试取消和确认。

<flutter-preview name="iosColorPicker" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/color_picker.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/color_picker.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 怎么调色

- **网格**：80 个预设色块。按住可滑选，移出色板后松手或取消触摸不会提交。
- **光谱**：横向控制饱和度，纵向控制明度。按住拖出时游标停在最近的边缘，松手应用；下方 H 调整色相。退到灰色或黑色后，依然可以沿原来的色相拖回来。
- **滑块**：分别调节 R、G、B，数值范围为 0–255。三个模式共用不透明度和六位十六进制输入。粘贴时可以带 `#`，不完整的值不会改色，失焦时还原。

焦点在色板上时用方向键微调；读屏可以增减选择。网格与光谱在拖动时只重绘游标，抬手才更新绑定值。模式切换沿用[分段控件](./controls)的越界跟随。

## 绑定和确认

- 内嵌面板支持 `value` 或 `modelValue: ValueNotifier<Color>`，不要同时传。颜色变化时触发 `onChanged`。使用 `initialMode` 设置打开时的入口。
- 色井可以绑定 `ValueNotifier<Color?>`。空值预览色取 `style.iconColor`，色环直径取 `style.iconSize`，不会自动写进模型。它使用[底部面板](./sheet)和独立草稿，取消、下拉关闭，或外部值已被更新时，都不会用旧草稿覆盖外部颜色。
- `supportsOpacity: false` 会隐藏不透明度并输出不透明色。`color.toHex(hasLeading: false).toUpperCase()` 返回六位大写 RGB 字符，不包含井号和透明度。
- 通过 `labels` 替换标题和读屏文字，默认中文；内置英文用 `const .english()`。色井的 `cancelText` 和 `confirmText` 分别指定操作文案。
