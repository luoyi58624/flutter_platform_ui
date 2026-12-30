# 大标题与下拉刷新

上推收件箱，大标题移出时，顶部出现小标题。回到顶部继续下拉，刷新一次，**Updates** 和第一张票的编号会一起增加。切到 **Sliver** 可在 Flutter 滚动视口上试相同的效果。

<flutter-preview name="iosScrollView" expanded>

::: code-group

<<< @/../lib/examples/ios_ui/scroll_view.dart#usage [Usage]

<<< @/../lib/examples/ios_ui/scroll_view.dart [Full example]

:::

</flutter-preview>

独立运行时，把 **Full example** 保存为 `lib/main.dart`。

## 选择滚动实现

- **Scroll**：`CupertinoScrollView` 使用 core_widgets 的 Scroll，能直接和 [Sheet](./sheet) 连续交接位移，也可以混用普通子项和虚拟列表。提供 `largeTitle` 才会显示顶部导航，不用再叠一层顶栏。默认安装可长按拖动的 iOS 滚动条，`showScrollbar: false` 可隐藏。
- **Sliver**：`CupertinoSliverScrollView` 使用 Flutter 的竖直滚动视口。把 `CupertinoSliverRefreshControl` 交给 `refreshControl`，把 `CupertinoSliverNavigationBar` 交给 `navigationBar`。视口会依次放置刷新控件、导航栏和 `slivers` 中的正文，短列表也支持回弹刷新。普通组件先用 `SliverToBoxAdapter` 包裹。
- 两种实现的触发点不同。Scroll 在超过阈值后**松手**刷新，Sliver 在实际越界距离达到阈值时开始刷新。请求完成前不会重复触发。Sliver 下拉阶段使用 `CupertinoActivityIndicator.partiallyRevealed` 逐段点亮刻度。

在 Scroll 实现中，传 `GlobalKey<ScrollState>` 给 `scrollKey` 后，可用 `key.currentState?.showRefresh()` 主动刷新或 `key.currentState?.scrollToStart()` 返回顶部。

Sliver 实现可传入 `ScrollController` 或设置 `primary: true` 继承主控制器，二者不要同时使用。内置的 `CupertinoScrollbar` 会自动使用同一个控制器，长按滑块可加宽拖动。需要在外层自定义滚动条时，先设置 `showScrollbar: false`。
