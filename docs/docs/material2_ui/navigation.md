# Material 2 · 页面布局与导航

## 用底栏切换一级页面

点底栏「收藏」，观察标题和正文一起变化。打开右上角更多菜单，选择「返回收件箱」。

<flutter-preview name="m2Navigation" expanded>

<<< @/../lib/examples/material2_ui/navigation.dart

</flutter-preview>

`M2Scaffold` 的 `appBar`、`body` 和 `footer` 分别放置 `M2AppBar`、正文和 `M2BottomTabBar`。底栏是受控组件：在 `onChanged` 中更新 `selectedIndex`，标题与正文也从同一个索引读取。`M2MoreButton` 打开的是自定义面板，执行操作后用面板内的 `context` 关闭它。

## 用页签切换同一份内容的视图

在「草稿」里改写邀请语，切到「预览」检查内容，再回到草稿继续编辑。

<flutter-preview name="m2Tabs">

<<< @/../lib/examples/material2_ui/tabs.dart

</flutter-preview>

`M2Tabs<int>` 通过每个 `TabItem.value` 区分页面，默认保留访问过的页签。`M2Input.textarea` 控制行数和字数上限，`onChanged` 把内容提升到两个页签共同的父级。保活只负责保留子树，不会替两个页面同步数据。
