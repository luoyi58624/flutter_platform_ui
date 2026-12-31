# 刷新、接力与分页

## 下拉刷新 {#refresh}

在顶部下拉松手，或者点 Refresh。设置 `onRefresh` 即可使用平台默认指示器。示例用稳定的 `GlobalKey<ScrollState>` 找到列表，按钮调用 `state.showRefresh()`。刷新中再次点击会拿到同一个 Future，不会重复请求。

`state.closeRefresh()` 只收起指示器，不会取消业务请求。收起后可以再次刷新，旧请求的结果仍交给原调用方，不影响新指示器。若要自定义外观，将 `const AndroidRefresher()` 或 `const IosRefresher()` 传给 `refresher`。多个列表可以共用这份配置，各自的手势、动画和请求相互独立。

<flutter-preview name="scrollRefresh" expanded>

::: code-group

<<< @/../lib/examples/scroll/refresh.dart#usage [Usage]

<<< @/../lib/examples/scroll/refresh.dart#refresh [Refresh]

<<< @/../lib/examples/scroll/action.dart [Jump button]

<<< @/../lib/examples/scroll/refresh.dart [Full example]

:::

</flutter-preview>

## 嵌套滚动 {#nested}

嵌套滚动用 `ScrollDeltaSource` 区分输入。手指和触控笔是 `.touchDrag`，触控板平移和显式启用的鼠标拖动是 `.pointerDrag`，两者的位移方向相同。滚轮信号是 `.pointerScroll`，惯性是 `.fling`。例如抽屉只接收触摸越界的余量：即使内部列表允许鼠标拖动，拖到顶也不会拉走面板。

### 先收起标题，再移动正文 {#header}

向上拖动，标题最多收起 52 像素，正文只使用剩余位移。往回拉让标题重新出现。

<flutter-preview name="scrollNested">

::: code-group

<<< @/../lib/examples/scroll/nested.dart#usage [Usage]

<<< @/../lib/examples/scroll/nested.dart#header [Implementation]

<<< @/../lib/examples/scroll/nested.dart [Full example]

:::

</flutter-preview>

## 一次翻一页 {#pages}

左右滑动，或用 Prev 和 Next 翻页。

页面小于一屏时，`padEnds` 的居中留白属于页面段，不要再给外层重复设置。`allowImplicitScrolling` 开启时向前后各预取一屏，关闭时不预取。翻页或吸附中改变窗口尺寸，目标仍按页码换算。

<flutter-preview name="scrollPages">

::: code-group

<<< @/../lib/examples/scroll/pages.dart#usage [Usage]

<<< @/../lib/examples/scroll/pages.dart#actions [Previous and next]

<<< @/../lib/examples/scroll/action.dart [Jump button]

<<< @/../lib/examples/scroll/pages.dart [Full example]

:::

</flutter-preview>
