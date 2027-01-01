# Tabs 页签与导航

## 默认用法 · 内容切换与禁用

切换前两个页签，第三项不可选。

<flutter-preview name="baseTabs" expanded>

::: code-group

<<< @/../lib/examples/base_widgets/tabs.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/tabs.dart [Full example]

:::

</flutter-preview>

## 标题栏与分页视口

标题放不下时可横向滚动。`equalWidth: false` 让每项按内容取宽，`alignment: .center` 将未占满的标题栏居中。选中靠近边缘的标题时，默认会自动滚动，让相邻标题露出一部分；开启 `centerActive` 后则尽量把激活项移到视口中央。

单独使用标题栏时，省略 `TabItem.child`，让 `Tabs` 和 `package:core_widgets/widgets.dart` 的 `PageView` 共享一个 `PageDriver`。标题与页面按下标对应，`value` 和 `onChanged` 仍使用业务值。

拖动时，标题滚动和 `indicator` 的位置跟随小数页码。平台的 `TabsState.buildTabStyle` 用 `tab.progress` 在普通色和选中色之间插值。拖到两页正中间时，两项的进度都是 0.5；`tab.selected` 仍表示实际选择，停稳后才报告新值。参见[可拖动的 Android 示例](../../android_ui/navigation#tab-pages)。

## 自定义页面 · 顶栏与底部导航 {#scaffold}

页面未传 `style` 时使用 `Tokens.bgColor`，传空样式即可透明。背景铺满页面，`Scaffold` 只让 `body` 避开剩余安全区。传入 `appBar` 或 `footer` 时，对应栏自行处理顶部或底部安全区，正文不会重复留白。

要让正文延伸到顶栏或底栏后方，分别设置 `extendBodyBehindAppBar: true` 或 `extendBody: true`。要自行处理所有剩余边，设置 `safeArea: false`。正文可以用 `MediaQuery.paddingOf(context)` 读取未避让的边。键盘避让由 `resizeToAvoidBottomInset` 单独控制。

点击 Mail 和 Saved，观察标题与正文如何联动。

<flutter-preview name="baseNavigation">

::: code-group

<<< @/../lib/examples/base_widgets/navigation.dart#usage [Usage]

<<< @/../lib/examples/base_widgets/navigation.dart#implementation [Implementation]

<<< @/../lib/examples/base_widgets/navigation.dart [Full example]

:::

</flutter-preview>
