# Material 2 / 3 · 页面布局与导航

## 顶栏、底栏与更多操作

从 `package:core_widgets/base_widgets.dart` 导入 [Scaffold](../core_widgets/base_widgets/navigation#scaffold)，搭配 `AndroidAppBar` 和 `AndroidBottomTabBar`。页面自动读取 `AndroidComponents` 的明暗底色。

下面的 M2 示例中，切换 Mail 和 Star，再从顶栏菜单返回收件箱。换成 `AndroidComponents(version: .m3)` 后，顶栏由 56 增高到 64，底栏由 56 增高到 80，选中图标背后会出现胶囊形标记。参见[版本对照](./#versions)。

把鼠标停在底部导航项上，再按住。悬停和波纹以同一个圆心、半径绘制，边缘由整条栏裁剪，点击范围仍是完整的一项。普通页签也使用这种反馈。

![底栏从静止到悬停、按住、松开](./tab-hover.gif)

<flutter-preview name="m2Navigation" expanded>

::: code-group

<<< @/../lib/examples/android_ui/navigation.dart#usage [Usage]

<<< @/../lib/examples/android_ui/navigation.dart [Full example]

:::

</flutter-preview>

## 滚动标题与滑动翻页 {#tab-pages}

用手指把色块拖到半页停住：指示条位于两个标题之间，此时两个标题颜色相同。往回拖，颜色就原路恢复。

用鼠标时，点击标题翻页，文字和图标也会跟着指示条渐变。两侧箭头只滚动标题，不切换频道。示例沿用默认滚动行为，不把鼠标左键拖动当作触摸滑动。

<flutter-preview name="m3TabPages" expanded>

::: code-group

<<< @/../lib/examples/android_ui/tab_pages.dart#usage [Usage]

<<< @/../lib/examples/android_ui/tab_pages.dart [Full example]

:::

</flutter-preview>

从 `package:core_widgets/widgets.dart` 导入 `PageDriver` 和 `PageView`。把同一个实例传给两边的 `controller`，标题与页面按顺序一一对应。此时正文由 `PageView` 布局，给它明确的高度，省略 `TabItem.child`。无需在两个回调里互相改下标。

- **标题宽度**：默认能放下时等分，不够时横向滚动。`equalWidth: false` 按内容排布，`tabStyle.minWidth`、`tabStyle.maxWidth` 限制单项宽度。还有余量时可用 `alignment: .center` 或 `.centerEnd`。
- **滚动**：选中靠边的标题时，标题栏会自动滚动，尽量露出相邻项。`centerActive: true` 改为尽量居中，两端不留空白。在 `Tokens.tabs` 中设置 `AndroidTabsThemeData(showArrows: true)`， 只在内容溢出且放得下按钮时显示箭头。
- **指示条**：M2 是与当前页签等宽的 2 像素线，M3 是 3 像素圆角短线。`animationDuration` 控制点击切换的时长，拖动直接使用页面进度。用 `indicator` 自定义绘制，或用 `AndroidTabsThemeData(showIndicator: false)` 隐藏。
- **选中值**：`initialPage` 从 0 起算，显式 `value` 或 `modelValue` 优先。点击直接选中目标；拖动停稳后才通过页签的 `onChanged` 报告业务值。控制器由创建方释放。

画廊的「数据展示 → 标签页」可以开关居中与箭头，切换 M2 / M3 时会保留当前频道。

![拖到半页暂停，再点击标题，观察文字颜色和指示条同步变化](./tabs.gif)

**关掉居中和箭头**，点最右侧的「自然之声」。标题栏会露出「午后咖啡馆」的开头，可以接着点它；向左点回去也一样。

![只点击露出的相邻标题，连续向后、向前换台](./tab-peek.gif)

## 编辑与预览同一份草稿

如果内容需要自然撑高，直接把正文放进各自的 `TabItem.child`，不用控制器。输入几行文字，切换到 Preview，再返回 Draft。

按住「预览」时，圆形波纹可以越过单个标题的左右边缘，但不会盖到正文。裁剪由标题栏处理，不需要在示例外再包一层。

![按住预览，波纹止于标题栏，正文和卡片留白保持原色](./tab-clip.png)

<flutter-preview name="m2Tabs">

::: code-group

<<< @/../lib/examples/android_ui/tabs.dart#usage [Usage]

<<< @/../lib/examples/android_ui/tabs.dart [Full example]

:::

</flutter-preview>

## 切换页签时是否保留状态

关闭 Keep draft，重新输入内容后切走再返回，对比保留效果。

<flutter-preview name="m2TabState">

::: code-group

<<< @/../lib/examples/android_ui/tab_state.dart#usage [Usage]

<<< @/../lib/examples/android_ui/tab_state.dart#toggle [Toggle]

<<< @/../lib/examples/android_ui/tab_state.dart [Full example]

:::

</flutter-preview>
