# Tabs 页签与导航

## 无样式 · 内容切换与禁用

切换前两个页签，第三项不可选。

<flutter-preview name="baseTabs" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/tabs.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/tabs.dart [Full example]

:::

</flutter-preview>

## 自定义页面 · 顶栏与底部导航 {#scaffold}

页面背景默认使用 `Tokens.bgColor`，可用 `style.bgColor` 覆盖。背景铺满页面，`Scaffold` 只让 `body` 避开剩余安全区。传入 `appBar` 或 `footer` 时，对应栏自行处理顶部或底部安全区，正文不会重复留白。

要让正文延伸到顶栏或底栏后方，分别设置 `extendBodyBehindAppBar: true` 或 `extendBody: true`。要自行处理所有剩余边，设置 `safeArea: false`。正文可以用 `MediaQuery.paddingOf(context)` 读取未避让的边。键盘避让由 `resizeToAvoidBottomInset` 单独控制。

点击 Mail 和 Saved，观察标题与正文如何联动。

<flutter-preview name="baseNavigation">

::: code-group

<<< @/../lib/examples/base_widgets/navigation.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/navigation.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/navigation.dart [Full example]

:::

</flutter-preview>
