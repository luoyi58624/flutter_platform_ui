<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# 下拉刷新

```dart
import 'package:core_widgets/cores.dart';
```

给 `Scroll` 设置 `onRefresh`，返回的 Future 决定刷新何时完成。[下拉试一试](./more#refresh)。

## RefreshController {#refreshcontroller}

程序化控制一个已挂载的刷新器。

| 声明 | 说明 |
| --- | --- |
| `RefreshController()` | 创建可绑定到一个刷新器的控制器。 |
| `Future<void> show()` | 触发刷新并等待本次任务结束，不等待完成提示和收起动画。 刷新中重复调用返回同一 Future，回调异常原样传递给调用方。 未挂载或当前无法触发时立即完成。`close` 不会取消已发出的请求。 |
| `void close()` | 提前收起指示器，已开始的请求继续由调用方管理。 |

## Refresher {#refresher}

一份不可变的下拉刷新配置：声明距离策略并构建指示器。 默认悬浮显示箭头，达到阈值后翻转，松手刷新时显示旋转圆弧。 配置可以复用，每个启用刷新的 Scroll 持有自己的状态与指示器子树。

| 声明 | 说明 |
| --- | --- |
| `const Refresher({bool movesContent = false})` | 创建刷新配置。需要为指示器让出空间时，设置 `movesContent` 为 true。 |
| `final bool movesContent` | 下拉时内容是否让出刷新间隙。 true 时指示器画在间隙里、位于内容之下，回位由弹簧驱动；false 时指示器悬浮在内容之上，内容不动。 |
| `double get triggerExtent` | 松手触发刷新的拉出阈值，默认 72 逻辑像素，不大于 0 时不响应下拉。 |
| `double get refreshingExtent` | 刷新进行期间保留的拉出距离。 |
| `double? get maxPullExtent` | 内容让位时的拉出上限，null 表示不限制；必须大于 `triggerExtent`，否则拉不到待释放状态。 |
| `bool get hapticOnTrigger` | 松手触发刷新时是否给一次触觉反馈。 刷新只在松手时触发：拉到阈值只代表松手会刷新，回拉后再松手不触发，因此反馈也放在松手这一刻。 |
| `Duration get finishDelay` | 刷新完成后在停靠位停留多久再收起，用来展示完成态的文案或图标。 |
| `Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot)` | 构建指示器。箭头方向跟随当前状态，回拉到阈值以内时恢复原方向。 返回的节点铺满视口且不参与命中，需要自行对齐到滚动起点一侧。 |

## RefresherBuilder {#refresherbuilder}

在当前列表的视口内选择刷新器，可通过 ScrollScope.of(context) 读取本层滚动位置。

`typedef RefresherBuilder = Refresher Function(BuildContext context)`

## RefreshSnapshot {#refreshsnapshot}

提供给指示器的不可变刷新状态。

::: details 展开 RefreshSnapshot 的完整长签名与默认参数
```dart
const RefreshSnapshot({
  required RefreshIndicatorStatus? status,
  required double pulledExtent,
  required double triggerExtent,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `RefreshSnapshot(…)` | 创建一份刷新状态。 |
| `final RefreshIndicatorStatus? status` | 当前刷新状态，null 表示未激活。 drag / armed / canceled / refresh / done 分别对应拉出、待释放、取消、刷新中和收起。 |
| `final double pulledExtent` | 当前拉出距离：内容让位时为真实间隙，悬浮时为指示器接收的手指行程。 |
| `final double triggerExtent` | 松手触发刷新的拉出阈值。 |
| `double get progress` | 0..1 的触发进度。 |
| `int get hashCode` | 与等值规则一致的哈希值。 |
| `bool ==(Object other)` | 比较是否相等。 |

## RefreshIndicatorStatus {#refreshindicatorstatus}

下拉刷新状态；未激活时使用 null。

| 声明 | 说明 |
| --- | --- |
| `static const RefreshIndicatorStatus drag` | 正在下拉，尚未达到触发距离。 |
| `static const RefreshIndicatorStatus armed` | 已达到触发距离，松手后刷新。 |
| `static const RefreshIndicatorStatus refresh` | 正在刷新，停靠动画与请求并行。 |
| `static const RefreshIndicatorStatus done` | 请求已结束，不区分成功与失败，等待指示器收起。 |
| `static const RefreshIndicatorStatus canceled` | 下拉已取消，正在收起。 |
| `static const List<RefreshIndicatorStatus> values` | 按声明顺序列出全部枚举值。 |

## AndroidRefresher {#androidrefresher}

Android 风格下拉刷新，对齐官方 androidx SwipeRefreshLayout。 内容不动，圆形卡片从视口外滑入：手指行程经 0.5 阻尼，到达触发距离前线性推进， 之后进入弹弓张力段；松手达标后停靠并播放不定进度动画，完成后原地缩小消失，未达标滑回视口外。

继承 `Refresher` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `const AndroidRefresher({double distanceToTrigger = 64.0, Color? color, Color? bgColor})` | 创建 `AndroidRefresher`。 |
| `final double distanceToTrigger` | 阻尼后的触发行程，官方默认 64；同时是弹弓张力段的基准距离。 |
| `final Color? color` | 箭头与圆环的颜色，默认使用主题色。 |
| `final Color? bgColor` | 卡片背景色，null 使用官方浅色背景。 |
| `double get triggerExtent` | 换算回手指的原始拉距；停靠位与它相同，位移公式在该点正好是官方停靠位置。 |
| `Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot)` | 根据刷新快照绘制圆形进度指示器，不重建列表正文。 |

## IosRefresher {#iosrefresher}

iOS 风格下拉刷新，视觉对齐官方 CupertinoSliverRefreshControl。 内容跟手让出间隙，指示器钉在间隙顶部 16 像素处：拉出期 8 根刻度逐根点亮并淡入， 到达触发距离开始旋转，刷新中内容停靠在 60 像素间隙下方，完成后弹簧送回，指示器随间隙塌缩连续缩小。 触发时机不跟随官方：官方拉到距离即刷新并震动，这里只在松手时触发，回拉到阈值内再松手不触发。

继承 `Refresher` 的成员；下列为本类型声明或覆写的接口。

| 声明 | 说明 |
| --- | --- |
| `const IosRefresher({double? triggerExtent, Color? color})` | 创建 `IosRefresher`。 |
| `final Color? color` | 刷新指示器的刻度颜色。 |
| `double get triggerExtent` | 允许松手刷新的拖动距离，默认 60 逻辑像素。 |
| `double get refreshingExtent` | 刷新过程中为指示器留出的高度，默认 60 逻辑像素。 |
| `double get maxPullExtent` | 默认保留 250 像素的拉伸空间，不随默认触发距离收紧；显式指定触发距离时按 2.5 倍计算。 |
| `bool get hapticOnTrigger` | 越过触发距离时提供一次触感反馈。 |
| `Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot)` | 根据刷新快照绘制跟随下拉距离变化的指示器。 |
