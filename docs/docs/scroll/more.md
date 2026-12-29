# 刷新、接力与分页

## 下拉刷新 {#refresh}

在顶部下拉松手，或者点 Refresh。两种操作共用同一个刷新器。

<flutter-preview name="scrollRefresh" expanded>

::: code-group

<<< @/../lib/examples/scroll/refresh.dart [Refresh]

<<< @/../lib/examples/scroll/action.dart [Button]

:::

</flutter-preview>

## 嵌套滚动 {#nested}

### 先收起标题，再移动正文 {#header}

向上拖动，标题最多收起 52 像素，正文只使用剩余位移。往回拉让标题重新出现。

<flutter-preview name="scrollNested">

::: code-group

<<< @/../lib/examples/scroll/nested.dart#header [Header]

<<< @/../lib/examples/scroll/nested.dart [Full example]

:::

</flutter-preview>

## 一次翻一页 {#pages}

左右滑动，或用 Prev 和 Next 翻页。

<flutter-preview name="scrollPages">

::: code-group

<<< @/../lib/examples/scroll/pages.dart [Pages]

<<< @/../lib/examples/scroll/action.dart [Button]

:::

</flutter-preview>
