<!-- 由 docs/tool/api.dart 生成。更新 Dart 注释后执行 --write。 -->

# Scroll API

```dart
import 'package:core_widgets/cores.dart';
```

第一次使用？先试[横向和纵向滚动](./)。长度用逻辑像素表示，`key` 用作 Flutter 的组件标识。

## Scroll {#scroll}

通过 EventEngin 驱动的滚动容器。 默认构造对所有 `children` 进行布局，只绘制与可视窗口相交的子项； `Scroll.single` 按单个子节点的尺寸收缩，适合表单和有最大尺寸限制的弹窗； `Scroll.virtual` 可以混排普通组件和按需挂载的虚拟列表。 同轴嵌套时自动接力：一次拖动只属于一层，起手时本层在拖动方向已经贴边， 就交给第一个仍有行程的同轴祖先；本层一旦开始消费，途中撞到边界也不换层， 释放后的惯性同样留在本层。整条链都贴边时由最外层按自身物理处理。 鼠标滚轮连续输入时保留接收者，停顿满 500ms 才重新命中；移出接收区域立即交接。 需要折叠头这类先于正文消费位移的效果时，用 NestedScroll 包住本组件。 三种构造都支持 `scrollbar` 和 `refresher`，未指定时读取 `ComponentProvider`。

继承 `flutter.StatelessWidget` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 Scroll 的完整长签名与默认参数
```dart
const Scroll({
  Key? key,
  required List<Widget> children,
  ScrollDriver? controller,
  Scrollbar? scrollbar,
  Future<void> Function()? onRefresh,
  Refresher? refresher,
  ScrollPhysics? physics,
  OverscrollBuilder? overscrollBuilder,
  double Function(ScrollHostPosition position, double pixels)? adjust,
  bool pinToEnd = false,
  Axis scrollDirection = .vertical,
  bool reverse = false,
  EdgeInsetsGeometry padding = .zero,
  double spacing = 0,
  Clip clipBehavior = .hardEdge,
  bool? primary,
  ScrollBehavior? scrollBehavior,
  DragStartBehavior dragStartBehavior = .start,
  ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior,
  String? restorationId,
  int? semanticChildCount,
  HitTestBehavior hitTestBehavior = .opaque,
  Widget Function(BuildContext context, Widget viewport)? viewportDecorator,
})

const Scroll.single({
  Key? key,
  Widget? child,
  ScrollDriver? controller,
  Scrollbar? scrollbar,
  Future<void> Function()? onRefresh,
  Refresher? refresher,
  ScrollPhysics? physics,
  OverscrollBuilder? overscrollBuilder,
  double Function(ScrollHostPosition position, double pixels)? adjust,
  bool pinToEnd = false,
  Axis scrollDirection = .vertical,
  bool reverse = false,
  EdgeInsetsGeometry? padding,
  Clip clipBehavior = .hardEdge,
  bool? primary,
  ScrollBehavior? scrollBehavior,
  DragStartBehavior dragStartBehavior = .start,
  ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior,
  String? restorationId,
  HitTestBehavior hitTestBehavior = .opaque,
  Widget Function(BuildContext context, Widget viewport)? viewportDecorator,
})

const Scroll.virtual({
  Key? key,
  required List<Widget> segments,
  Key? center,
  ScrollDriver? controller,
  Scrollbar? scrollbar,
  Future<void> Function()? onRefresh,
  Refresher? refresher,
  ScrollPhysics? physics,
  OverscrollBuilder? overscrollBuilder,
  double Function(ScrollHostPosition position, double pixels)? adjust,
  bool pinToEnd = false,
  Axis scrollDirection = .vertical,
  bool reverse = false,
  bool shrinkWrap = false,
  ScrollCacheExtent? scrollCacheExtent = const .pixels(250),
  Clip clipBehavior = .hardEdge,
  bool? primary,
  ScrollBehavior? scrollBehavior,
  DragStartBehavior dragStartBehavior = .start,
  ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior,
  String? restorationId,
  int? semanticChildCount,
  HitTestBehavior hitTestBehavior = .opaque,
  double anchor = 0,
  VirtualPaintOrder paintOrder = .firstIsTop,
  Widget Function(BuildContext context, Widget viewport)? viewportDecorator,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `Scroll(…)` | 对所有子项进行布局，只绘制与可视窗口相交的子项。 各轴有界时撑满，无界时按内容收缩。每个子项都有独立的重绘边界和语义索引。 仅滚动偏移变化时，复用已有布局结果。 |
| `Scroll.single(…)` | 让单个 `child` 沿主轴自由布局，交叉轴保留父级约束。 视口在父约束内按内容（含 `padding`）收缩，超出可用空间时滚动。 正文始终完整挂载，长列表建议使用 `Scroll.virtual`。 |
| `Scroll.virtual(…)` | 创建承载 `segments` 的滚动容器，内边距与间距由各区段自己设置。 |
| `final Widget? child` | `Scroll.single` 的单个正文节点；为空时视口取父约束允许的最小尺寸。 |
| `final List<Widget>? children` | 按顺序排列的普通子项，在交叉轴上撑满视口；状态常驻，适合数量有限的内容。 |
| `final List<Widget>? segments` | 按滚动顺序排列的区段。 |
| `final ScrollDriver? controller` | 观察与驱动滚动位置的控制器。 每个位置由独立控制器驱动；未传入时由宿主自行创建和释放。 |
| `final Scrollbar? scrollbar` | 当前列表的滚动条。默认按平台选择，可通过 `ComponentProvider` 替换或用 `NoScrollbar` 关闭。 |
| `final Future<void> Function()? onRefresh` | 下拉刷新回调。为 null 时不启用刷新，返回的 Future 完成后收起指示器。 |
| `final Refresher? refresher` | 传入 `onRefresh` 后默认使用平台刷新器。要主动刷新，传入独立实例并调用它的 `Refresher.show`。 不传 `onRefresh` 时不绑定刷新器，也不读取刷新器预设。 |
| `final ScrollPhysics? physics` | 覆盖 Components.scrollPhysics。默认 Android、Fuchsia 触边拉伸，其他平台回弹，macOS 减速更快。 |
| `final OverscrollBuilder? overscrollBuilder` | 覆盖 Components.overscrollBuilder 的硬边界效果，默认使用 Flutter 的 StretchEffect。 |
| `final double Function(ScrollHostPosition position, double pixels)? adjust` | 尺寸变化时重新计算定位，例如使选项保持居中。返回目标像素值。 |
| `final bool pinToEnd` | 当前已在尾部时，追加内容后继续跟随尾部。 |
| `final Axis scrollDirection` | 滚动主轴。 |
| `final bool reverse` | 是否反转滚动方向。 |
| `final EdgeInsetsGeometry padding` | `child` 或 `children` 四周的内边距，随内容滚动。 |
| `final double spacing` | 相邻 `children` 之间的主轴间距。 |
| `final bool shrinkWrap` | 仅 `Scroll.virtual` 使用，是否按内容尺寸收缩主轴。 |
| `final ScrollCacheExtent? scrollCacheExtent` | 仅 `Scroll.virtual` 使用，默认前后各预留 250 逻辑像素。 连续滑动中，列表和网格在同一预算内按行移动缓存窗口；设为零则不预取。 |
| `final Clip clipBehavior` | 视口裁剪行为。 |
| `final bool? primary` | 设为 true 时允许用方向键、Page Up/Down、Home/End 滚动。 主滚动区即使不足一屏也接受拖动，仍保留平台的边界行为。禁用用户滚动时除外。 |
| `final ScrollBehavior? scrollBehavior` | 读取拖动设备、滚轮换轴键和目标平台；不安装平台手势识别器。 |
| `final DragStartBehavior dragStartBehavior` | 拖动起点的取值方式。 |
| `final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior` | 设为 onDrag 时在起拖后收起软键盘；默认不主动收起。 |
| `final String? restorationId` | 用于恢复滚动位置的标识。 |
| `final int? semanticChildCount` | 参与滚动语义的业务子项数量。 |
| `final HitTestBehavior hitTestBehavior` | 空白区域的命中行为。 |
| `final double anchor` | 仅 `Scroll.virtual` 使用，零滚动偏移在视口主轴上的相对位置。 |
| `final VirtualPaintOrder paintOrder` | 仅 `Scroll.virtual` 使用，控制区段之间的绘制与命中顺序。 |
| `final Key? center` | 零滚动偏移对应的区段 Key，仅 virtual 构造提供。 |
| `final Widget Function(BuildContext context, Widget viewport)? viewportDecorator` | 在滚动宿主内包装实际视口，供固定装饰或自定义视口尺寸布局使用。 接收到的约束已扣除平台滚动条占位；返回组件应给 viewport 有界约束。 包装内容与正文共用滚轮路由，滚动条仍围绕整个返回组件布局。 |
| `Widget build(BuildContext context)` | 由 Flutter 构建作用域及其子树。 |

## ScrollPhysics {#scrollphysics}

单轴滚动物理。实现可在多个视口间共享，每次松手独立创建运动曲线。 通过 Components.scrollPhysics 设置子树默认值，也可以单独传给 Scroll.physics。 拖动以手指方向为正负，速度、惯性和回弹均以偏移增加为正。

::: details 展开 ScrollPhysics 的完整长签名与默认参数
```dart
const ScrollPhysics({
  bool allowUserScrolling = true,
  bool alwaysScrollable = false,
  double interactionVelocity = 240,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ScrollPhysics(…)` | 短内容是否接受拖动与边界算法无关，禁用用户滚动优先。 |
| `static const ScrollPhysics clamp` | 硬边界滚动，触边时偏移停在边界。 |
| `static const ScrollPhysics bounce` | 标准减速率的 iOS 回弹。 |
| `static const ScrollPhysics locked` | 禁用用户滚动，保留控制器定位。 |
| `final bool allowUserScrolling` | 是否接受用户输入，不限制控制器定位。 |
| `final bool alwaysScrollable` | 内容不足一屏时是否仍允许用户拖动。 |
| `final double interactionVelocity` | 惯性期间允许按下正文的最大速度，默认 240 逻辑像素/秒，必须是有限非负数。 设为 0 时须等惯性、回弹或拉伸完全结束。非零时回弹和拉伸还需接近归位。 不改变减速曲线、停止速度或分页吸附期间的拦截。 |
| `bool get allowOverscroll` | 是否允许真实偏移越过边界。允许时应实现 createRebound。 |
| `double applyDrag(ScrollHostPosition position, double delta)` | 嵌套协作之后，正文实际响应的手指位移。 |
| `double releaseVelocity(ScrollHostPosition position, double velocity, double previous)` | 松手速度。previous 是本次按下打断的惯性速度，不连续时为零。 |
| `Simulation? createFling(ScrollHostPosition position, double velocity)` | 创建惯性曲线，x(0) 为零，x(t) 是累计行程。返回 null 表示直接停下或回弹。 |
| `Simulation? createRebound(ScrollHostPosition position, double start, double edge, double velocity)` | 越界松手或惯性撞边后，返回从 start 回到 edge 的绝对位置曲线。 |

## ClampScrollPhysics {#clampscrollphysics}

硬边界滚动。触边时偏移不变，拖动和惯性产生的余量用于拉伸画面。

继承 `ScrollPhysics` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 ClampScrollPhysics 的完整长签名与默认参数
```dart
const ClampScrollPhysics({
  double stopVelocity = 1,
  double interactionVelocity = 240,
  bool allowUserScrolling = true,
  bool alwaysScrollable = false,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ClampScrollPhysics(…)` | stopVelocity 是停止速度，单位为逻辑像素/秒，必须是有限正数。 |
| `final double stopVelocity` | 惯性衰减至这个速度即停止，默认 1。 |
| `Simulation? createFling(ScrollHostPosition position, double velocity)` | 从松手速度开始，先按安卓曲线滑动，再按 stopVelocity 收尾。 |

## BounceScrollPhysics {#bouncescrollphysics}

越界回弹滚动。连续甩动可叠加动量，已越界时反向甩动可以直接滑回正文。

继承 `ScrollPhysics` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 BounceScrollPhysics 的完整长签名与默认参数
```dart
const BounceScrollPhysics({
  bool fast = false,
  double interactionVelocity = 240,
  bool allowUserScrolling = true,
  bool alwaysScrollable = false,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `BounceScrollPhysics(…)` | macOS 使用 fast，其余回弹平台使用普通减速率。 |
| `final bool fast` | 加快减速，减小向外拖动的幅度，反向收回时不打折。 |
| `bool get allowOverscroll` | 直接移动正文，不叠加硬边界的拉伸组件。 |
| `double applyDrag(ScrollHostPosition position, double delta)` | 越界后向外拖动阻力逐渐增大，回拉穿过边界的剩余位移不再打折。 |
| `double releaseVelocity(ScrollHostPosition position, double velocity, double previous)` | 续接同方向快速甩动的动量，但不给边缘橡皮筋叠加额外速度。 |
| `Simulation? createFling(ScrollHostPosition position, double velocity)` | 反向甩动时先判断摩擦终点，能穿过边界才继续惯性。 |
| `Simulation createRebound(ScrollHostPosition position, double start, double edge, double velocity)` | 慢放时收回橡皮筋，惯性撞边时衔接入弹速度。 |

## OverscrollBuilder {#overscrollbuilder}

构建硬边界效果，签名与 Flutter 的 StretchEffect.new 对应。 stretchStrength 位于 -1 到 1 之间，正值向下或向右，零表示静止。

`typedef OverscrollBuilder = Widget Function({required Axis axis, required Widget child, required double stretchStrength})`

## ScrollMotion {#scrollmotion}

当前活动，任意时刻只有一个写入者。

| 声明 | 说明 |
| --- | --- |
| `static const ScrollMotion idle` | 没有正在进行的滚动。 |
| `static const ScrollMotion drag` | 正在拖动内容。 |
| `static const ScrollMotion fling` | 松手后的惯性、回弹或分页吸附。 |
| `static const ScrollMotion driven` | 控制器主动定位。 |
| `static const ScrollMotion wheel` | 连续滚轮输入正在平滑移动内容。 |
| `static const ScrollMotion thumb` | 正在拖动滚动条滑块。 |
| `static const List<ScrollMotion> values` | 按声明顺序列出全部枚举值。 |

## ScrollObserver {#scrollobserver}

观察下一层滚动宿主。不跨内嵌滚动区，不转发系统的滚动通知。

继承 `flutter.InheritedWidget` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 ScrollObserver 的完整长签名与默认参数
```dart
const ScrollObserver({
  Key? key,
  ValueChanged<ScrollHostPosition>? onDimensions,
  ValueChanged<ScrollHostPosition>? onScroll,
  required Widget child,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ScrollObserver(…)` | 创建 `ScrollObserver`。 |
| `final ValueChanged<ScrollHostPosition>? onDimensions` | 布局完成后读取实际尺寸。双轴视口各报告一次。 |
| `final ValueChanged<ScrollHostPosition>? onScroll` | 用户或程序实际改变偏移时调用，不在布局期间发送。 |
| `bool updateShouldNotify(ScrollObserver oldWidget)` | 仅当观察回调变化时要求下方宿主重新订阅。 |

## ScrollScope {#scrollscope}

提供最近的自有滚动位置；像素变化不重建依赖该作用域的子树。

继承 `flutter.InheritedWidget` 的成员；下列为本类型声明或覆写的接口。

::: details 展开 ScrollScope 的完整长签名与默认参数
```dart
const ScrollScope({
  Key? key,
  required ScrollHostPosition main,
  ScrollHostPosition? cross,
  required Widget child,
})

static Future<void> reveal(
  BuildContext context, {
  double alignment = 0,
  Duration duration = .zero,
  Curve curve = Curves.ease,
})
```
:::

| 声明 | 说明 |
| --- | --- |
| `ScrollScope(…)` | 创建 `ScrollScope`。 |
| `final ScrollHostPosition main` | 主轴位置。双轴视口的主轴为纵向。 |
| `final ScrollHostPosition? cross` | 双轴视口的横向位置，单轴时为 null。 |
| `static ScrollHostPosition? maybeOf(BuildContext context, {Axis? axis})` | 沿祖先查找最近的滚动位置。指定 axis 时跳过不匹配的视口；找不到返回 null，不订阅位置变动。 |
| `reveal(…)` | 按内到外的顺序显露目标，每层重新读取目标坐标。 |
| `bool updateShouldNotify(ScrollScope oldWidget)` | 仅在滚动位置实例更换时通知，单次位移不会触发重建。 |
