# Material 2 · 页面布局与导航

## 顶栏、底栏与更多操作

从 `package:core_widgets/base_widgets.dart` 导入 [Scaffold](../core_widgets/base_widgets/navigation#scaffold)，搭配 `AndroidAppBar` 和 `AndroidBottomTabBar`。页面自动读取 `AndroidComponents` 的明暗底色。

切换 Mail 和 Star，再从顶栏菜单返回收件箱。

<flutter-preview name="m2Navigation" expanded>

::: code-group

<<< @/../lib/examples/android_ui/navigation.dart#usage [Usage]

<<< @/../lib/examples/android_ui/navigation.dart [Full example]

:::

</flutter-preview>

## 编辑与预览同一份草稿

输入几行文字，切换到 Preview，再返回 Draft。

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
