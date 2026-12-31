# Button 按钮

直接写 `Button(child: '保存')` 就有蓝底白字、圆角和内边距。传入 `style` 时整份替换：只指定文字颜色不会保留蓝底，传 `style: const .new()` 则只保留按钮布局和交互。

一组按钮共用外观时，在上层 `Div` 的 `style.vars` 中设置 `Tokens.button: ButtonThemeData(height: 40, rounded: 8, bgColor: .new(0xffeeeeee))`。只有未传 `style` 的按钮才读取这份预设，预设同样不会叠加内置外观。`block: true` 仍让按钮占满可用宽度。

工具栏里的“加粗”按钮可以用 `selected` 表示当前是否启用加粗，用 `style.onSelected` 定义选中外观。点击只触发回调，由调用方更新 `selected`。省略该参数时是普通按钮，显式传入 `false` 才会向读屏软件声明“未选中”。

## 默认外观 · 点击与键盘

点击按钮，或用 Tab 聚焦后按 Enter、空格。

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

示例中的 `DisclosureButton` 根据展开状态切换配色和符号，并在标题上声明 `semantics: .new(expanded: expanded)`。`Button` 将标题的读屏信息和点击动作合并到同一个节点。

<flutter-preview name="baseButtonExpand">

::: code-group

<<< @/../lib/examples/base_widgets/button_expand.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/button_expand.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/button_expand.dart [Full example]

:::

</flutter-preview>
