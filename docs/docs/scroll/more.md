# 刷新、接力与分页

## 下拉刷新 {#refresh}

在第一条消息上向下拖，越过触发距离后松手。用鼠标时可以直接点“刷新”。两种方式都调用同一个 `onRefresh`。

<flutter-preview name="scrollRefresh" expanded>

::: code-group

<<< @/../lib/examples/scroll/refresh.dart [下拉和按钮刷新]

<<< @/../lib/examples/scroll/action.dart [示例按钮]

:::

</flutter-preview>

`onRefresh` 返回的 `Future` 代表这次刷新。示例用 600 毫秒模拟请求，真实项目把它替换成读取数据的操作。异步结束后更新界面前，先检查 `mounted`。

只需要下拉刷新时，传入 `onRefresh` 即可，列表会使用平台预设。反向列表不支持下拉刷新。

如果还要用按钮刷新，像示例一样通过 `ComponentProvider.of(context).refresherBuilder(context)` 获取刷新器，或直接创建 `AndroidRefresher()`、`IosRefresher()`。把**同一个实例**传给列表的 `refresher` 和按钮，别在点击时重新创建。

- `refresher.show()` 主动刷新。任务进行中重复调用会返回同一个 Future，包括手势触发的刷新。
- `refresher.close()` 提前收起指示器，不取消已经发出的网络请求。
- 每个列表使用独立的刷新器。卸载时自动解绑，无需手动释放。

## 两个滚动区怎样交接？ {#nested}

假设页面里还有一个能上下滚动的小列表。手指在小列表里向上推时，先看**起手位置**：

- 小列表还能往下看：这次手势由小列表处理。即使滑到末尾，也不会突然把整个页面推走。
- 小列表已经到底：继续向上推时，交给外面仍能移动的同方向滚动区。
- 使用滚轮时，连续滚动优先留在同一块区域。移出该区域，或停顿约半秒后再滚，会重新选择接收者。

这种情况不需要额外组件。如果想让两块内容在**同一次拖动**里先后移动，再使用 `NestedScroll`。

### 先收起标题，再移动正文 {#header}

向上推正文，标题从 88 缩到 36，剩余位移才用来滚动列表。反向拖动时，标题先展开。试着只滑一小段，观察第一行和标题的位置。

<flutter-preview name="scrollNested">

::: code-group

<<< @/../lib/examples/scroll/nested.dart#header [标题拿走多少位移]

<<< @/../lib/examples/scroll/nested.dart [完整示例]

:::

</flutter-preview>

例如一次向上拖动 80 像素，标题最多缩小 52。`onNestedPreScroll` 收到 `-80`，返回已经用掉的 `-52`，正文还可以向上走 28 像素。

| 方法 | 调用时机 | 返回什么 |
| --- | --- | --- |
| `canConsumeNestedPreScroll` | 判断这一方向的滚轮输入能不能交给本层 | 能否消费，只查询，不改变状态 |
| `onNestedPreScroll` | 正文滚动之前 | 本层实际消费的位移 |
| `onNestedPostScroll` | 正文碰到边界，还有剩余位移时 | 本层从余量中实际用掉的位移 |
| `onNestedPreFling` | 松手，惯性即将开始时 | 留给正文的**剩余速度** |

拖动和惯性按手指移动方向计，滚轮按内容偏移计，符号相反。示例用 `ScrollDeltaSource` 区分两者。多层协作时，前置处理从外到内，剩余位移从内到外。若希望回到顶部再展开标题，可以把展开逻辑放到 `onNestedPostScroll`。

## 一次翻一页 {#pages}

在色块上水平滑动后松手，页面会自动对齐。也可以点按钮前后翻页。

<flutter-preview name="scrollPages">

::: code-group

<<< @/../lib/examples/scroll/pages.dart [翻页]

<<< @/../lib/examples/scroll/action.dart [示例按钮]

:::

</flutter-preview>

这里用的是 `package:core_widgets/widgets.dart` 导出的 `PageView`，配合 `PageDriver`，不是 Flutter 同名组件。`initialPage` 从 0 开始。`page` 可以有小数，适合做联动指示器；只关心整页变化则用 `onPageChanged`。

- 页数少时直接传 `children`，页数多时用 `PageView.builder`。
- `viewportFraction: .85` 让一页占视口的 85%，可以露出相邻页；`padEnds` 控制首尾是否居中。
- `pageSnapping: false` 允许停在两页之间；`allowImplicitScrolling` 默认关闭，避免后台页把当前页挤走。

[刷新参数](./refresh) · [嵌套、位移来源和分页参数](./nested)
