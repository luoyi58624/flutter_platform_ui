# Windows · 按钮与设置

## 切换、拆分与下拉按钮

点箭头换格式，再点主按钮导出。Bold 控制回执字重。

<flutter-preview name="winActions">

::: code-group

<<< @/../lib/examples/win_ui/actions.dart#usage [Usage]

<<< @/../lib/examples/win_ui/actions.dart#split [Split button]

<<< @/../lib/examples/win_ui/actions.dart#dropdown [Dropdown]

<<< @/../lib/examples/win_ui/actions.dart [Full example]

:::

</flutter-preview>

## 普通按钮、命令按钮与长按连发 {#buttons}

按住加号，再点 Print 查看结果。

普通 `Button` 读取祖先 `Div.style.vars` 中的 `Tokens.button`。例如 `Tokens.button: ButtonThemeData(minHeight: 36, blockMinHeight: 44, rounded: 6)` 只修改尺寸和圆角。未指定高度时，经典与 Aero 按钮的最小高度为 24，Fluent 为 32。主按钮保留强调色，高对比度模式保留系统配色和描边。

<flutter-preview name="winButtons">

::: code-group

<<< @/../lib/examples/win_ui/buttons.dart#usage [Usage]

<<< @/../lib/examples/win_ui/buttons.dart#implementation [Implementation]

<<< @/../lib/examples/win_ui/buttons.dart [Full example]

:::

</flutter-preview>

## 选择栏与单选网格

切换视图和排序字段，试试方向键。

<flutter-preview name="winModes">

::: code-group

<<< @/../lib/examples/win_ui/modes.dart#usage [Usage]

<<< @/../lib/examples/win_ui/modes.dart#radio [Radio buttons]

<<< @/../lib/examples/win_ui/modes.dart [Full example]

:::

</flutter-preview>

## 半星评分与状态提示

点星星的左半边打半分，再点当前分数清空。

<flutter-preview name="winRating">

::: code-group

<<< @/../lib/examples/win_ui/rating.dart#usage [Usage]

<<< @/../lib/examples/win_ui/rating.dart [Full example]

:::

</flutter-preview>

## 可重排工具带与拆分开关

拖动手柄调整工具顺序。用 Mint 旁的箭头换色，再锁定布局。

<flutter-preview name="winRebar">

::: code-group

<<< @/../lib/examples/win_ui/rebar.dart#usage [Usage]

<<< @/../lib/examples/win_ui/rebar.dart#implementation [Implementation]

<<< @/../lib/examples/win_ui/rebar.dart#preview [Text style]

<<< @/../lib/examples/win_ui/rebar.dart [Full example]

:::

</flutter-preview>

## 分组与折叠区

切换备份位置，再折叠选项。

<flutter-preview name="winOptions">

::: code-group

<<< @/../lib/examples/win_ui/options.dart#usage [Usage]

<<< @/../lib/examples/win_ui/options.dart#checks [Checkbox]

<<< @/../lib/examples/win_ui/options.dart [Full example]

:::

</flutter-preview>
