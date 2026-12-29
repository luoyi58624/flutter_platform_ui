# Button 按钮

只改一颗按钮，直接写它的 `style`。一组按钮共用外观，把 `Tokens.button: ButtonThemeData(height: 40, rounded: 8, bgColor: .new(0xffeeeeee), borderWidth: 2, borderColor: .new(0xff006b79))` 放到上层 `Div` 的 `style.vars`。只设边色时默认宽度为 1，设为 0 隐藏描边。没有主题时，按钮按内容布局，不添加品牌外观。

`Button` 保留传入的声明。`ButtonElement` 在原节点上合并布局和主题，并把同一点击动作交给键盘和读屏。调试时，`element.currentStyle` 是当前生效的样式，`element.renderObject.semantics` 是实际提交的语义。

## 无样式 · 点击与键盘

点击文字，或用 Tab 聚焦后按 Enter、空格。

<flutter-preview name="baseButton" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/button.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/button.dart [Full example]

:::

</flutter-preview>

## 实体、描边、禁用与整行按钮

调到 0 或 4 个座位，观察两端按钮的禁用反馈。

<flutter-preview name="baseButtonStates">

::: code-group

<<< @/../lib/examples/base_widgets/button_states.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/button_states.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/button_states.dart [Full example]

:::

</flutter-preview>

## 自定义内容 · 展开与折叠

把一整行作为按钮，`expanded` 同步选中样式与读屏状态。

<flutter-preview name="baseButtonExpand">

::: code-group

<<< @/../lib/examples/base_widgets/button_expand.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/button_expand.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/button_expand.dart [Full example]

:::

</flutter-preview>
