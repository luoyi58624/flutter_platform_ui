# Button 按钮

`Button` 是一个有状态组件。`createState()` 调用 `Components.instance.createButtonState()`，每次挂载创建独立的状态。基础实现把样式、事件、语义和内容交给内部的 `Div`，没有默认蓝底、圆角或内边距。

在 `main()` 中选择 Android、iOS 或 Windows 实现，页面始终写 `Button(onTap: (_) {}, child: '保存')`。平台状态从 `widget` 读取 `type`、`variant` 和 `loading`，实例 `style` 最后合并。

在祖先 `Div.style.vars` 中设置 `Tokens.button: ButtonThemeData(minHeight: 40, blockMinHeight: 48, rounded: 8)`，按钮与按钮组即可共享主题。局部主题按字段覆盖祖先值。`block: true` 时优先使用 `blockMinHeight`，省略时使用 `minHeight`。

`style` 只覆盖明确指定的字段。只改文字颜色时仍沿用主题的尺寸、内边距和字重。指定 `width` 或 `height` 时，对应方向不再套用主题最小尺寸。基础按钮不会根据主题自动画边框。Android、iOS 和 Windows 的状态都调用 `super.buildDefaultStyle()`，继承内容居中、普通按钮按内容收缩和块级按钮铺满的布局，再补充平台外观。`ButtonState.build` 最后合并实例样式，`buildButton()` 和 `buildChild()` 可直接读取最终的 `style`。

`event.onTap` 优先于 `onTap`，指针、键盘和读屏使用同一个点击回调。`disabled` 或 `loading` 时禁止激活。`block: true` 不加居中包装；普通按钮按内容居中。

工具栏里的“加粗”按钮可以用 `selected` 表示当前是否启用加粗，用 `style.onSelected` 定义选中外观。点击只触发回调，由调用方更新 `selected`。省略该参数时是普通按钮，显式传入 `false` 才会向读屏软件声明“未选中”。

## IconButton 图标按钮

`IconButton` 是独立的有状态组件。它通过 `Components.instance.createIconButtonState()` 选择平台实现，接收 `icon` 而不是 `child`。用 `tooltip` 提供操作提示，或用 `semanticLabel` 单独提供读屏名称。

```dart
IconButton(
  icon: Components.instance.icons.close,
  tooltip: '关闭',
  onTap: (_) => Navigator.of(context).pop(),
)
```

在祖先的 `style.vars` 中使用 `Tokens.iconButton: IconButtonThemeData(size: 40, iconSize: 20, rounded: 8)` 设置点击区域的边长、图标大小和圆角。主题的 `style` 可以单独覆盖宽高或交互样式，实例的 `style` 优先。普通按钮的 `Tokens.button` 不影响图标按钮。

Android 的 `AndroidIconButtonThemeData` 继承了这些字段，另有 `rippleRadius` 和 `hoverRadius`，分别指定波纹展开半径和悬停半径。局部使用公共的 `IconButtonThemeData` 时，未指定的字段从当前 M2 或 M3 预设补齐。要保留祖先自定义的波纹半径，请在两层都使用 `AndroidIconButtonThemeData`。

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
